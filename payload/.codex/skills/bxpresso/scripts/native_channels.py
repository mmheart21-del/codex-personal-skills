"""Read numeric native endpoints without changing selection, graph, frame, or authorization."""

from pathlib import Path
import runpy
import bpy


def channels(name, scope, *, match="", for_write=False):
    """Enumerate the actual endpoints; a listed destination may still have a protected animation."""
    bx = runpy.run_path(str(Path(__file__).with_name("inspect_graphs.py")))["addon"]()
    if not hasattr(bx, "native"):
        raise RuntimeError("BXPresso 1.6.0 required")
    obj = bpy.context.scene.objects[name]
    if scope not in {"DATA", "MATERIAL", "MODIFIER", "SHAPE", "POSE", "CONSTRAINT", "OBJECT"}:
        raise ValueError(scope)
    for ch in bx.list_channels(obj, scope, for_write):
        if match.casefold() not in (ch.path + " " + ch.label).casefold():
            continue
        owner, native = bx.animation_channel(obj, ch.path)
        source, _ = bx.channel_animation_source(owner.animation_data, native, ch.index)
        if bx.channel_driver(obj, ch.path, ch.index):
            source = "Driver"
        if scope == "MATERIAL":
            data = obj.path_resolve(ch.path.removesuffix(".node_tree." + native))
        elif scope == "SHAPE":
            data = obj.data
        else:
            data = owner
        yield dict(
            object=obj.name,
            scope=scope,
            label=ch.label,
            path=ch.path,
            index=ch.index,
            datablock=data.name,
            id_type=data.id_type,
            native_path=native,
            users=data.users,
            animation=source or "",
            editable=bool(obj.is_editable and data.is_editable),
        )
