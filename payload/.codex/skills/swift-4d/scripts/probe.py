"""Read-only Swift 4D discovery inside Blender. No automatic operator execution."""
import bpy
import sys
import inspect
from pathlib import Path
import tomllib


def extension():
    for name in bpy.context.preferences.addons.keys():
        mod = sys.modules.get(name)
        if mod and name.split(".")[-1] == "swift_4d" and hasattr(mod, "classes"):
            return mod
    raise RuntimeError("Swift 4D is not enabled in this Blender profile")


def status():
    mod = extension()
    manifest = Path(mod.__file__).with_name("blender_manifest.toml")
    ctx = bpy.context
    gate = getattr(mod, "license_ui", None)
    u = ctx.scene.unit_settings
    units = {k: getattr(u, k) for k in ("system", "length_unit", "scale_length",
                                         "system_rotation", "time_unit", "use_separate")}
    return dict(background=bpy.app.background, license_status=gate.status() if gate else "UNKNOWN",
                package=mod.__name__, version=tomllib.loads(manifest.read_text("utf8"))["version"],
                blender=bpy.app.version_string, scene=ctx.scene.name, mode=ctx.mode, units=units,
                active=ctx.object.name if ctx.object else None,
                selected=[o.name for o in ctx.selected_objects], frame=ctx.scene.frame_current,
                language=ctx.scene.s4d_suite_global.language,
                tabs=[i.identifier for i in ctx.scene.s4d_suite_global.bl_rna.properties["active_tab"].enum_items])


def commands():
    return {cls.bl_idname:cls for cls in extension().classes
            if inspect.isclass(cls) and issubclass(cls,bpy.types.Operator)
            and not cls.bl_idname.startswith("s4d_license.")}


def fields(cls, rna, owner=None):
    result={}
    for prop in rna.properties:
        key=prop.identifier
        if key=="rna_type":
            continue
        if key in {"filter_glob","check_existing"} or (prop.is_hidden and key.startswith("filter_")):
            continue
        kind=prop.type
        if kind=="ENUM":
            ids=[v.identifier for v in prop.enum_items]
            if not ids:
                fn=getattr(cls.__annotations__.get(key),"keywords",{}).get("items")
                if callable(fn):
                    try:
                        ids=[row[0] for row in fn(owner,bpy.context) if row]
                    except (TypeError,AttributeError,RuntimeError,ReferenceError):
                        pass
            kind="|".join(ids) or "ENUM(context)"
        elif kind in {"POINTER","COLLECTION"}:
            kind+=f"({prop.fixed_type.identifier})"
        elif getattr(prop,"array_length",0):
            kind+=f"[{prop.array_length}]"
        result[key]=kind
    return result


def describe(identifier):
    cls=commands()[identifier]
    namespace, op=identifier.split(".")
    fn=getattr(getattr(bpy.ops,namespace),op)
    return dict(label=cls.bl_label, poll=fn.poll(), parameters=fields(cls,fn.get_rna_type()))


def properties(group):
    return fields(type(group),group.bl_rna,group)


if __name__=="__main__":
    print(status())

