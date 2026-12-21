"""Create one new editable BXPresso mapping graph only on explicit create() calls."""

import math
from pathlib import Path
import runpy

import bpy


def create(name, controller, source, targets):
    """source is a numeric object property name. targets is an ordered list of row dictionaries."""
    bx = runpy.run_path(str(Path(__file__).with_name("inspect_graphs.py")))["addon"]()
    ctx = bpy.context
    scene = ctx.scene
    if not name.strip() or bpy.data.node_groups.get(name) or bx.all_drivers_paused():
        raise ValueError("Provide a new graph name and check global pause")
    obj = scene.objects[controller]
    if not source or source != source.strip() or type(obj.get(source)) not in (int, float, bool):
        raise ValueError("Expected an existing numeric custom property on the controller")
    if not targets:
        raise ValueError("Missing targets")
    allowed = {"object", "channel", "axis", "property", "factor", "offset", "keep", "delay", "limits"}
    seen = set()
    graph = bpy.data.node_groups.new(name, bx.TREE)
    graph.drivers_paused = True
    try:
        graph.use_fake_user = True
        graph.start_frame = scene.frame_start
        graph.mapping_managed = True
        graph.bxp_controller = obj
        for item in targets:
            if set(item) - allowed:
                raise ValueError(f"Unknown fields: {set(item) - allowed}")
            target = scene.objects[item["object"]]
            channel = item["channel"]
            if channel not in {"Location", "Rotation", "Scale", "Custom Property"}:
                raise ValueError(channel)
            is_property = channel == "Custom Property"
            component = item["property"] if is_property else item["axis"]
            if is_property:
                if not component or component != component.strip() or "axis" in item:
                    raise ValueError("Specify one target property name")
            elif component not in ("X", "Y", "Z") or "property" in item:
                raise ValueError("Specify one local target axis")
            key = target, channel, component
            if target == obj or key in seen or not target.is_editable:
                raise ValueError(f"Conflicting or read-only target: {key}")
            if is_property and type(target.get(component)) not in (int, float, bool):
                raise ValueError("Expected existing numeric target property")
            if channel == "Rotation" and target.rotation_mode in {"QUATERNION", "AXIS_ANGLE"}:
                raise ValueError("Rotation mapping requires Euler mode")
            path = bx.id_path(component) if is_property else {
                "Location": "location", "Scale": "scale", "Rotation": "rotation_euler"}[channel]
            index = 0 if is_property else "XYZ".index(component)
            if any(bx._graph_has_linked_write(g, (target, path, index), fallback=(target,))
                   for g in bpy.data.node_groups if g.bl_idname == bx.TREE and g != graph):
                raise ValueError("Target already linked in another graph")
            seen.add(key)
            row = graph.bxp_mappings.add()
            row.source_channel = "Custom Property"
            row.source_property = source
            row.target = target
            row.target_channel = channel
            if is_property:
                row.target_property = component
            else:
                row.target_axis = component
            row.multiplier = item["factor"]
            row.keep_offset = item.get("keep", True)
            row.offset = item.get("offset", 0.0)
            delay = item.get("delay", 0)
            if type(delay) is not int or delay < 0:
                raise ValueError("Expected a non-negative frame delay")
            row.delay = delay
            if row.delay != delay:
                raise ValueError("Delay exceeds supported range")
            if "limits" in item:
                row.minimum, row.maximum = item["limits"]
                if row.minimum > row.maximum:
                    raise ValueError("Reversed limits")
                row.limit_output = True
            if not all(math.isfinite(v) for v in (row.multiplier, row.offset, row.minimum, row.maximum)):
                raise ValueError("Expected finite mapping values")
        ctx.view_layer.update()
        bx.mappings.apply_rows(ctx, obj, graph.bxp_mappings, graph)
        bx.arrange_nodes(graph)
        graph.drivers_paused = False
        ctx.view_layer.update()
        return graph
    except Exception:
        try:
            if graph.get("driver_owner"):
                bx.remove_graph_drivers(graph)
        finally:
            bpy.data.node_groups.remove(graph)
        raise
