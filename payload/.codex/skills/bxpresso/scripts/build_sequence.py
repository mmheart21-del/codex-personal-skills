"""Create a new, editable, single-controller BXPresso sequence after explicit user approval."""

import math
import runpy
from pathlib import Path

import bpy


def create(name, controller, source, rows):
    """rows are dicts with object, channel, axis, start, end, low, high and optional ease/title/reverse."""
    bx = runpy.run_path(str(Path(__file__).with_name("inspect_graphs.py")))["addon"]()
    if not hasattr(bx, "motion") or "Sequence" not in bx.motion.SPECS:
        raise RuntimeError("BXPresso 1.5.0 required")
    bx.require_license()
    scene = bpy.context.scene
    obj = scene.objects[controller]
    if not rows or not name.strip() or name in bpy.data.node_groups or bx.all_drivers_paused():
        raise ValueError("Check name, stages and global pause")
    if type(obj.get(source)) not in (float, int):
        raise ValueError("Expected a numeric custom property")
    dest = []
    seen = set()
    for r in rows:
        target = scene.objects[r["object"]]
        channel, axis = r["channel"], "XYZ".index(r["axis"]) if r["axis"] in ("X", "Y", "Z") else -1
        if axis < 0 or target == obj or channel not in bx.TRANSFORMS:
            raise ValueError("Choose a different object and a local transform axis")
        if not all(math.isfinite(r[k]) for k in ("start", "end", "low", "high")) or r["start"] >= r["end"]:
            raise ValueError("Expected finite values and start < end")
        path = bx.TRANSFORMS[channel]
        addr = target, path, axis
        if addr in seen or any(
            bx._graph_has_linked_write(g, addr, fallback=(target,))
            for g in bpy.data.node_groups
            if g.bl_idname == bx.TREE
        ):
            raise ValueError("Target is already linked")
        bx._check_write_channel_protection(target, path, axis, channel, "EVALUATE")
        seen.add(addr)
        dest.append((target, channel, axis))
    g = bpy.data.node_groups.new(name, bx.TREE)
    g.drivers_paused = True
    try:
        g.start_frame = scene.frame_start
        g.use_fake_user = True
        control = bx.add_node(g, "Object")
        control.entity = obj
        seq = bx.add_node(g, "Sequence")
        g.links.new(bx.add_property_port(control, bx.id_path(source), -1, is_input=False), seq.inputs[0])
        while len(seq.stages) < len(rows):
            bx.studio.add_stage(seq)
        if len(rows) == 1:
            seq.outputs.remove(seq.outputs[-1])
            seq.stages.remove(1)
        for i, (row, (target, channel, axis)) in enumerate(zip(rows, dest)):
            stage = seq.stages[i]
            stage.title = row.get("title", target.name)
            for key in ("start", "end", "low", "high", "ease", "reverse"):
                if key in row:
                    setattr(stage, key, row[key])
            n = bx.add_node(g, "Object")
            n.entity = target
            g.links.new(seq.outputs[i], bx.add_object_output(n, channel, axis, is_input=True))
        bx.arrange_nodes(g)
        bx.preflight(g, "EVALUATE")
        g.drivers_paused = False
        bx.studio.route(g, scene)
        if bx.is_live_eval_feedback_blocked(g, scene):
            raise ValueError("Feedback cycle")
        if bx.run_live_evaluate(g, scene) != len(rows):
            raise ValueError(bx.studio.ISSUES.get(g.session_uid, "Scene write failed"))
        return g
    except Exception:
        bx._PENDING_LIVE_SYNC.discard(g.name)
        if g.get("driver_owner"):
            bx.remove_graph_drivers(g)
        bpy.data.node_groups.remove(g)
        raise
