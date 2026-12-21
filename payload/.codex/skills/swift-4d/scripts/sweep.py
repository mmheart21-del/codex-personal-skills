"""Run inside Blender. No selection changes, saving, activation or modal UI."""
import bpy
import sys


def sweep(path, profile=None, size=None):
    """Apply to a named path in the current view layer, or update an existing sweep."""
    ctx = bpy.context
    mod = next((sys.modules.get(k) for k in ctx.preferences.addons.keys()
                if k.split('.')[-1] == 'swift_4d'), None)
    if not mod:
        raise RuntimeError("当前 Blender 进程没有启用 Swift 4D")
    gate = getattr(mod, 'license_ui', None)
    if gate and not gate.authorized():
        raise RuntimeError(f"Swift 4D 授权状态 {gate.status()}，请核对运行账户与配置。旧版后台请改用已授权的交互窗口或升级至 2.6.2")
    if ctx.mode != 'OBJECT':
        raise RuntimeError("请先确认能否退出当前模式，再在对象模式执行扫描")
    ctx.view_layer.update()
    obj = ctx.view_layer.objects.get(path)
    if not obj or obj.type != 'CURVE':
        raise ValueError("路径必须是当前视图层中的 CURVE 对象")
    if obj.library or obj.data.library or obj.data.users > 1:
        raise ValueError("路径为外部链接或共享数据，请先确认是否允许创建独立副本")
    if obj.get('s4d_pause_SWEEP'):
        raise ValueError("路径的扫描已暂时关闭")
    if not any(len(s.bezier_points) + len(s.points) >= 2 for s in obj.data.splines):
        raise ValueError("路径至少需要两个点")
    cfg = obj.s4d_style_sweep_settings
    if profile is not None and profile not in {'CIRCLE','TRIANGLE','RECTANGLE','STAR'}:
        raise ValueError("内置截面可选 CIRCLE、TRIANGLE、RECTANGLE、STAR")
    if size is not None and not .001 <= size <= 100:
        raise ValueError("截面尺寸必须在 0.001 到 100 之间")
    op = bpy.ops.curve.s4d_style_sweep
    with ctx.temp_override(active_object=obj, object=obj):
        if not op.poll():
            raise RuntimeError("扫描不可执行，请记录模式、活动对象类型和授权状态")
        if profile is not None and profile != cfg.profile_mode:
            cfg.profile_mode = profile
        if size is not None:
            cfg.profile_size = size
        if not cfg.is_sweep_active and 'FINISHED' not in op('EXEC_DEFAULT'):
            raise RuntimeError("扫描被取消，请检查路径及自定义截面")
        ctx.view_layer.update()
        evaluated = obj.evaluated_get(ctx.evaluated_depsgraph_get())
        mesh = evaluated.to_mesh()
        try:
            count = len(mesh.polygons) if mesh else 0
        finally:
            evaluated.to_mesh_clear()
    if not count or not cfg.is_sweep_active or obj.get('s4d_update_error'):
        raise RuntimeError(f"扫描未生成有效几何，请先检查路径和截面，避免重复创建。{obj.get('s4d_update_error','')}")
    return dict(path=obj.name, profile=cfg.profile_mode, size=cfg.profile_size, faces=count)
