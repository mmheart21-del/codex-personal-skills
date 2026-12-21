"""Read the enabled extension, graph structure and owned native channels in Blender."""

from pathlib import Path
import json
import sys
import tomllib

import bpy


def addon():
    keys = [k for k in bpy.context.preferences.addons.keys()
            if k.split(".")[-1] in {"b_xpresso", "bxpresso"} and k in sys.modules]
    if len(keys) != 1:
        raise RuntimeError(f"Expected one enabled BXPresso module, found {keys}")
    return sys.modules[keys[0]]


def graphs(bx, name=None):
    found = [g for g in bpy.data.node_groups if g.bl_idname == bx.TREE
             and (name is None or g.name == name)]
    if name is not None and len(found) != 1:
        raise ValueError(f"Expected one graph named {name!r}, found {len(found)}")
    return found


def channel_rows(bx, graph):
    for owner, path, index in sorted(bx.owned_driver_channels(graph),
                                     key=lambda row: (row[0].name, row[1], row[2])):
        curve = owner.animation_data.drivers.find(path, index=index)
        sources = []
        for var in curve.driver.variables:
            if var.name == graph.get("driver_owner"):
                continue
            for target in var.targets:
                item = dict(owner=target.id.name if target.id else None, kind=var.type)
                if var.type == "TRANSFORMS":
                    item.update(bone=target.bone_target, transform=target.transform_type,
                                space=target.transform_space)
                else:
                    item["path"] = target.data_path
                sources.append(item)
        yield dict(owner=owner.name, path=path, index=index, muted=curve.mute,
                   valid=curve.is_valid and curve.driver.is_valid, sources=sources)


def inspect_graphs(name=None, *, details=False):
    bx = addon()
    manifest = Path(bx.__file__).with_name("blender_manifest.toml")
    version = tomllib.loads(manifest.read_text(encoding="utf-8-sig"))["version"] if manifest.exists() else None
    scene = bpy.context.scene
    report = dict(blender=bpy.app.version_string, file=bpy.data.filepath, scene=scene.name,
                  frame=scene.frame_current_final, fps=scene.render.fps / scene.render.fps_base,
                  module=bx.__name__, manifest_version=version,
                  authorized=bx.licensing.authorized() if hasattr(bx,"licensing") else None,
                  global_pause=bx.all_drivers_paused() if hasattr(bx, "all_drivers_paused") else None,
                  graphs=[])
    for graph in graphs(bx, name):
        item = dict(name=graph.name, editable=graph.is_editable, nodes=len(graph.nodes),
                    auto=getattr(graph,"auto_route",False), links=len(graph.links), live=getattr(graph, "live_evaluate", None),
                    paused=getattr(graph, "drivers_paused", None))
        item["bake_records"] = len(graph.get("bxp_bake", {}))
        report["graphs"].append(item)
        if not details:
            continue
        if hasattr(bx,"motion"):
            item["motion"] = [dict(name=n.name, kind=n.kind, outputs=len(n.outputs),
                stages=[dict(name=s.title,start=s.start,end=s.end,low=s.low,high=s.high,
                             reverse=s.reverse,ease=s.ease) for s in n.stages])
                for n in graph.nodes if getattr(n,"kind","") in bx.motion.SPECS]
            key=(scene.session_uid,graph.session_uid,graph.start_frame)
            item["cached_frames"]=len(bx.studio.CACHE.get(key,{}))
            item["evaluation_issue"]=bx.studio.ISSUES.get(graph.session_uid)
        item["bindings"] = {n.name: n.entity.name if n.entity else None for n in graph.nodes
                            if getattr(n, "kind", "") in {"Object", "Read Property", "Write Rotation"}}
        item["ports"] = [
            dict(node=n.name, direction=direction, identifier=s.identifier, label=s.name,
                 channel=s.channel, path=getattr(s, "source_property", ""), index=s.channel_index)
            for n in graph.nodes if getattr(n, "kind", "") == "Object"
            for direction, sockets in (("input", n.inputs), ("output", n.outputs))
            for s in bx.logical_sockets(sockets)]
        item["wires"] = [(link.from_node.name, link.from_socket.identifier,
                          link.to_node.name, link.to_socket.identifier) for link in graph.links]
        try:
            item["drivers"] = list(channel_rows(bx, graph))
        except (ValueError, RuntimeError) as error:
            item["ownership_error"] = str(error)
    return report


if __name__ == "__main__":
    print(json.dumps(inspect_graphs(), ensure_ascii=False, indent=2))
