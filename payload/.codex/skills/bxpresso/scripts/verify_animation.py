"""Explicit sampling for an authorized test scene. Loading this module never runs a test."""

import math
from pathlib import Path
import runpy

import bpy


def verify(targets, cases, *, source=None, tolerance=1e-5):
    """targets: (object name, RNA path, index) tuples. cases: (frame or value, expected vector)."""
    bx = runpy.run_path(str(Path(__file__).with_name("inspect_graphs.py")))["addon"]()
    ctx = bpy.context
    scene = ctx.scene
    cases = list(cases)
    targets = [(scene.objects[name], path, index) for name, path, index in targets]
    if not cases or not targets or not math.isfinite(tolerance) or tolerance < 0:
        raise ValueError("Expected targets, samples and a non-negative tolerance")
    for position, expected in cases:
        if len(expected) != len(targets) or not all(math.isfinite(v) for v in [position, *expected]):
            raise ValueError("Expected one finite value per target and a finite input")
        if source is None and type(position) is not int:
            raise ValueError("Frame samples must be integer frames")
    if any(type(index) is not int or index < -1 for _, _, index in targets):
        raise ValueError("Use -1 for scalar targets or a component index")
    original_frame = scene.frame_current, scene.frame_subframe
    if source is not None:
        controller = scene.objects[source[0]]
        prop = source[1]
        initial = controller[prop]
        if not controller.is_editable or type(initial) is not float:
            raise ValueError("Input sweep requires an editable float object property")
        path = bx.id_path(prop)
        if any(bx._graph_has_linked_write(g, (controller, path, 0), fallback=(controller,))
               for g in bx_graphs(bx)):
            raise ValueError("Input is controlled or read-only")
        if controller.animation_data:
            kind, _ = bx.channel_animation_source(controller.animation_data, path, -1)
            if kind or bx.channel_driver(controller, path, -1):
                raise ValueError("Input is animated or driven")
    samples = []
    try:
        for position, expected in cases:
            if source is None:
                scene.frame_set(position)
                if scene.frame_current != position:
                    raise ValueError("Frame outside supported range")
            else:
                controller[prop] = float(position)
                controller.update_tag()
                ctx.view_layer.update()
                if controller[prop] != float(position):
                    raise RuntimeError("Controller value was overridden")
            dg = ctx.evaluated_depsgraph_get()
            actual = []
            for obj, path, index in targets:
                value = obj.evaluated_get(dg).path_resolve(path)
                actual.append(float(value if index == -1 else value[index]))
            passed = all(math.isclose(a, b, abs_tol=tolerance, rel_tol=0)
                         for a, b in zip(actual, expected, strict=True))
            samples.append(dict(input=position, expected=list(expected), actual=actual, passed=passed))
    finally:
        try:
            if source is not None:
                controller[prop] = initial
                controller.update_tag()
                ctx.view_layer.update()
        finally:
            if (scene.frame_current, scene.frame_subframe) != original_frame:
                scene.frame_set(original_frame[0], subframe=original_frame[1])
    return dict(passed=all(row["passed"] for row in samples), samples=samples)


def bx_graphs(bx):
    return (g for g in bpy.data.node_groups if g.bl_idname == bx.TREE)
