"""Non-mutating BXPresso diagnostics. Cross-graph findings are scoped to the current scene."""

import json
from collections import defaultdict
from pathlib import Path
import runpy

import bpy

helpers = runpy.run_path(str(Path(__file__).with_name("inspect_graphs.py")))


def diagnose(name=None):
    bx = helpers["addon"]()
    scene = bpy.context.scene
    selected = helpers["graphs"](bx, name)
    result = dict(scene=scene.name, global_pause=bx.all_drivers_paused(), graphs=[], shared_targets=[])
    writers = defaultdict(set)
    for graph in helpers["graphs"](bx):
        record = dict(name=graph.name, nodes=len(graph.nodes), links=len(graph.links),
                      editable=graph.is_editable, paused=graph.drivers_paused,
                      live=graph.live_evaluate, issues=[], paused_ports=[], dynamic_targets=[],
                      auto=getattr(graph,"auto_route",False), baked_ports=[])
        if graph in selected:
            result["graphs"].append(record)
        try:
            owned = bx.owned_driver_channels(graph)
            record["owned_curves"] = len(owned)
            if graph.get("bxp_bake") and not graph.live_evaluate and not record["auto"]:
                record["mode"] = "baked"
                status = bx.driver_diagnostics(graph, scene)
                record.update(status=status["status"], detail=status["detail"], can_restore=status["can_restore"])
                if status["is_error"]:
                    record["issues"].append(status["detail"] or status["status"])
            elif record["auto"] or (graph.live_evaluate and owned):
                record["mode"] = "hybrid" if graph.live_evaluate and owned else ("live" if graph.live_evaluate else "native")
                if graph.session_uid in bx.studio.ISSUES:
                    record["issues"].append(bx.studio.ISSUES[graph.session_uid])
                if graph.live_evaluate and owned and not record["auto"] and not hasattr(bx.studio, "mixed"):
                    bx.preflight(graph,"EVALUATE")
                record["live_nodes"]=sorted(n.name for n in bx.studio.auto_exclude(graph,scene))
                if graph.live_evaluate and bx.is_live_eval_feedback_blocked(graph,scene):
                    record["issues"].append("Live feedback cycle")
                diagnostic=bx.driver_diagnostics(graph,scene)
                record.update(status=diagnostic["status"],detail=diagnostic["detail"],can_restore=diagnostic["can_restore"])
                if diagnostic["is_error"]:
                    record["issues"].append(diagnostic["status"])
            elif graph.live_evaluate and not owned:
                record["mode"] = "live"
                bx.preflight(graph, "EVALUATE")
                if bx.is_live_eval_feedback_blocked(graph, scene):
                    record["issues"].append("Live feedback cycle")
            else:
                record["mode"] = "native" if owned else "unapplied or evaluation only"
                diagnostic = bx.driver_diagnostics(graph, scene)
                record.update(status=diagnostic["status"], detail=diagnostic["detail"],
                              can_restore=diagnostic["can_restore"])
                if diagnostic["is_error"]:
                    record["issues"].append(diagnostic["status"])
        except (ValueError, RuntimeError, TypeError, ReferenceError) as error:
            record["issues"].append(str(error))

        for node in graph.nodes:
            if getattr(node, "kind", "") not in {"Object", "Read Property", "Write Rotation"}:
                continue
            inputs = bx.logical_sockets(node.inputs)
            if any(s.channel == "OBJECT" and s.is_linked for s in inputs):
                record["dynamic_targets"].append(node.name)
                continue
            obj = node.entity
            if not obj:
                if any(s.is_linked for s in (*inputs, *node.outputs)):
                    record["issues"].append(f"{node.name}: missing object")
                continue
            if scene.objects.get(obj.name) != obj:
                record["issues"].append(f"{obj.name}: outside current scene")
                continue
            for pos, path, axis, label in bx.write_ports(node):
                if inputs[pos].bxp_channel_pause:
                    record["paused_ports"].append([obj.name, path, axis])
                try:
                    owner, native = bx.animation_channel(obj, path)
                    for component in (range(3) if axis == -2 else [max(0, axis)]):
                        if (record.get("mode") == "baked" and hasattr(bx.studio, "is_baked")
                                and bx.studio.is_baked(graph, obj, path, component)):
                            record["baked_ports"].append([obj.name, path, component])
                            continue
                        writers[owner, native, component].add((graph, node.name))
                        curve = bx.channel_driver(obj, path, component)
                        problem = None
                        if curve and bx.graph_for_driver(curve) != graph:
                            problem = "other driver"
                        elif owner.animation_data:
                            problem, _ = bx.channel_animation_source(owner.animation_data, native, component)
                        if problem:
                            record["issues"].append(f"{obj.name} {label}[{component}]: {problem}")
                except (ValueError, RuntimeError, ReferenceError) as error:
                    record["issues"].append(str(error))
        record["issues"] = list(dict.fromkeys(record["issues"]))
    for (owner, path, index), refs in writers.items():
        if len(refs) > 1 and any(graph in selected for graph, _ in refs):
            result["shared_targets"].append(dict(owner=owner.name, path=path, index=index,
                                                 writers=sorted((g.name, n) for g, n in refs)))
    return result


if __name__ == "__main__":
    print(json.dumps(diagnose(), ensure_ascii=False, indent=2))
