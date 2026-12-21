# 跨软件交换

## AE 导出 AEC_EXPORT

先确认目标 .aec 文件路径、帧范围、摄像机、需要图层的对象、是否引用渲染文件。入口为 Swift 4D → AE 导出，或文件 → 导出 → After Effects (.aec)。侧栏快捷导出会覆盖上次路径。脚本用显式 filepath。

以下示例将选中的普通对象标为外部图层，保留已有标记，按场景帧范围导出活动摄像机、可见灯光和所有标记对象。调用前检查其他已标记项是否属于本次合成。替换输出路径，确认文件夹存在。

```python
from pathlib import Path
import bpy
ctx = bpy.context
sc = ctx.scene
path = Path(r"<绝对输出路径>/composition.aec")
if not path.is_absolute() or not path.parent.is_dir() or path.exists():
    raise ValueError('请选择可用的新文件路径')
op = bpy.ops.s4d
if not op.aec_add_selected.poll() or 'FINISHED' not in op.aec_add_selected():
    raise RuntimeError('请选择要标记的普通对象')
s = sc.s4d_aec_settings
s.camera_mode = 'ACTIVE'
s.selected_only = False
s.export_lights = s.export_external = True
s.frame_mode = 'SCENE'
s.include_markers = True
s.include_footage = False
s.scale_factor = 100
if 'FINISHED' not in op.export_aec(filepath=str(path)):
    raise RuntimeError('导出失败')
data = path.read_text(encoding='ascii')
assert 'VERSION 7' in data and 'NULL2 "' in data
print(path, {k:data.count('\n'+k+' "') for k in ('CAMERA','LIGHT','NULL2')})
```

- 仅导出选区可设 selected_only=True，未标记的普通选中对象也会导出。此模式下相机依选区而定，不自动带入未选子级。camera_mode 可设 ALL 或 NONE。无灯光时检查隐藏和渲染开关。
- `obj.s4d_aec` 保存图层设置。export_type 取 NULL 或 SOLID，后者设置 size_x、size_y、color。匹配尺寸前先 `s.active=obj`，再 `op.aec_match_plane_size()`。anchor 可选 CENTER、TOP_LEFT、TOP_RIGHT、BOTTOM_LEFT、BOTTOM_RIGHT。
- include_children 包含子级，expand_instances 展开实际求值实例。已实现为一体网格的几何没有单独实例矩阵。确认 NULL2 数量。2.5.1 的 aec_focus_object 只选中对象和显示参数，2.5.0 会重定位视图。
- frame_mode='CUSTOM' 配 frame_start、frame_end。每 Blender 单位默认 100 像素。静态图层压缩首尾关键帧。中文名称会写成 Unicode 转义。include_footage 引用渲染路径，不渲染或复制素材；relative_paths 尝试相对路径。
- 检查输出头、范围、相机、标记和素材是否真实存在。区域光近似点光。正交、全景、镜头偏移和光照不能保证等效。标明是否在有 C4DImporter 的 After Effects 内打开过。

2.6.0 起用 obj.s4d_aec.export_name 设置独立导出名。时间线切镜需在活动相机模式下打开 scene.s4d_aec_settings.camera_cuts，检查标记绑定的摄像机和对应帧。需要进度和取消操作时使用窗口交互导出。

## Cinema 4D

1. 先确认当前系统和插件包能运行 Cineware 桥接程序，并检查文件菜单开关及与 NeXus 的共存情况。使用 Swift 4D 专属命令，避免误调其他扩展。2.6.10 起在受支持的 Windows x64 环境直接读原件，使用包内的 swift4d_cineware_win_x64.exe。不需要本机 Cinema 4D、MCP、网络补全或 NeXus。
2. 导入用 `bpy.ops.s4d.c4d_import(filepath=绝对路径, pack_textures=False)`。操作前后对比对象集合，按层级、局部矩阵、求值面数、材质槽、UV、动画和贴图路径核验。读取 scene.s4d_c4d_report；有缺图时在用户指定目录用 s4d.c4d_relink_textures(directory=目录)。
3. 核对真实子对象和生成器缓存有没有遗漏、重复。上层材质继承不应覆盖子对象自己的材质。导入不自动添加按角度平滑。Arnold 等专用着色、程序材质或未缓存生成器可能需要在源软件烘焙。
4. 导出用 `bpy.ops.s4d.c4d_export(filepath=新文件绝对路径, selected_only=True)`。确认所需父级和子级都包含在内。重要交付在独立场景回读核对，区分导出成功与跨软件还原验证。


### 2.6.11 静态模型核验

- 在新场景或工程副本里重新导入原始文件。更新插件不会修复已有 .blend。不要把历史导入文件或外部参考网格当作当前版本的导入结果。
- 对无缓存的生成器，分别检查层级实例、圆角放样、加厚内外壁、布尔接缝、开口料面和圆角方块的 FFD。部分圆角或加厚已写入网格，检查求值结果。三角面、隐藏切割体、辅助空对象需要单列，不要按总对象数直接判断丢件。
- 读取导入报告并列出未转换对象，区分第三方渲染节点、外部资源和实际缺失的几何。保留源件的隐藏状态与辅助切割体。切勿自动删除所有不可见对象。没有原生参考时说明只能验证当前导入结果。
- 有原生参考时逐项比对世界矩阵、包围盒和可见性。对重点零件双向采样实际三角面，覆盖顶点、边和内部。非平面四边形的顶点均值可能离开表面，狭长面宜用双精度计算最近点。注明单位、采样密度和最大采样偏差。不能把抽样当作连续曲面误差上限。
