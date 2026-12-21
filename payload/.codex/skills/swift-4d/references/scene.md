# 建模、克隆和动画

下面代码块在 Blender 内运行，除注明续接外各自独立。选择哪几个对象由用户任务决定。列表中删除、应用、清空的后果不同，先确定目标和意图。

## 单位换算

- 2.6.7 起，布尔绘制时用逗号、x 或星号分隔 1 至 3 个数。固定单位按该单位输入。自适应公制按米、英制按英尺解释裸数字。无单位按原始数值。示例 `20,30,40` 在厘米场景中表示宽 20 cm、高 30 cm、深 40 cm。
- 脚本给长度属性赋值时，用物理米数除以 `scene.unit_settings.scale_length`。例如 20 mm 在比例 1 时写 0.02，比例 0.01 时写 2。若输入来自 Blender 求值网格或已有长度属性，直接使用内部值。无单位场景没有物理标定，用户要求实际毫米时先核对项目约定。不要为换算修改用户的单位设置。
- 参数化切割体用 `cut.s4d_cut.dimensions` 读写单个原型尺寸。旧字段 `mm` 仅用于兼容。阵列、父级缩放和修改器可能改变最终范围，用求值网格的世界坐标复验。倒角 PERCENT 模式传百分数，其他宽度模式传长度。
- 旋转属性通常写弧度。螺旋用 `scene.s4d_path_presets.helix_start_rotation` 和 `helix_end_rotation`，旧 angle 字段为度。声音偏移 `sound_offset` 以秒保存，路径播放 `s4d_plus.speed` 以圈每秒保存。界面可显示其他时间单位。帧号、AE 像素和比例值不做长度换算。

## 克隆 CLONE

对选中的独立源对象创建克隆。若当前对象是克隆器或其效果器，创建命令可能嵌套现有克隆器。只调整布局时直接复用已有控制器。选中父子同时创建时，插件优先使用最上层的选中对象。

```python
import bpy, math
ctx = bpy.context
create = bpy.ops.object.s4d_clone_create
if not (ctx.mode == 'OBJECT' and ctx.selected_objects and create.poll()):
    raise RuntimeError('请在对象模式选择源对象')
if 'FINISHED' not in create():
    raise RuntimeError('创建克隆失败')
cl = ctx.object
cfg = cl.s4d_clone
assert cfg.is_cloner and len(cfg.sources)
cfg.mode = 'RADIAL'
cfg.radial_plane = 'XY'
cfg.radial_count = 12
cfg.radial_radius = 3.0
cfg.radial_end = math.tau
cfg.radial_align = 'OUTWARD'
ctx.view_layer.update()
dg = ctx.evaluated_depsgraph_get()
coords = [i.matrix_world.translation.copy() for i in dg.object_instances
          if i.is_instance and i.parent and i.parent.original == cl]
print(cl.name, len(coords), coords[:2])
```

简单单网格源应看到 12 个实例。嵌套、剔除、灯光、已实现为网格时数量可能不同。不能用场景对象总数推断克隆数。源对象隐藏是正常行为。

| 目标 | 操作要点 |
| --- | --- |
| 网格 GRID | `cfg.grid_count=(5,3,1)`，`cfg.grid_spacing_mode='STEP'`，`cfg.grid_spacing=(2,2,0)`。数量是三轴乘积 |
| 线性 LINEAR | `linear_count`、`linear_spacing_mode`、`linear_position`。STEP 为相邻增量，ENDPOINT 为整体跨度 |
| 样条 SPLINE、对象 OBJECT、蜂窝 HONEYCOMB | 通过 properties(cfg) 找到实际目标指针。对象分布用 object_distribution，支持 VERTICES、FACES、SURFACE、EDGES、VOLUME、POISSON |
| 已有克隆 | `cfg.sources` 和 `cfg.effectors` 中各元素的 object 指向实际对象。批量修改完成后更新视图层，必要时调用 object.s4d_clone_refresh |

### 为上面的克隆添加随机效果器和球形域

```python
add = bpy.ops.object.s4d_clone_effector
if not add.poll() or 'FINISHED' not in add(action='NEW', kind='RANDOM'):
    raise RuntimeError('检查当前活动克隆器')
eff = cfg.effectors[-1].object
e = eff.s4d_clone_effector
e.position = (0, 0, 0.6)
e.strength = 0.75
field = bpy.ops.object.s4d_clone_fields
if not field.poll() or 'FINISHED' not in field(action='NEW', owner_name=eff.name, kind='SPHERE'):
    raise RuntimeError('检查当前效果器及其归属')
sphere = e.fields[-1].object
sphere.scale = (5,5,5)
ctx.view_layer.update()
print(e.kind, sphere.name, e.fields[-1].blend)
```

- 支持简易 PLAIN、随机 RANDOM、步进 STEP、噪波 NOISE、时间 TIME、声音 SOUND、着色 COLOR、目标 TARGET、公式 FORMULA、推散 PUSH_APART、实时延迟 LIVE_DELAY。2.6.1 起用 ui_kind='COLOR'，color_mode 可选 TINT（颜色）、TEXTURE（纹理变换）、BOTH（两者）。SHADER 仅供旧数据兼容。新建效果器默认有 Z 位移，纯旋转、缩放时核对并清零无关位移。
- 共享域时 `e.field_pick=已有域对象` 后调用 `field(action='LINK', owner_name=eff.name)`。操作前核对 e.field_index。解除关联用 UNLINK；REMOVE 可能删除共享控制体。REVERSE 反向只影响其下方的综合结果，行可能没有 object。
- 动画可对 `e.keyframe_insert(data_path='strength', frame=...)` 写关键帧，先设置对应帧的值。实时延迟等有历史状态，按帧顺序验证。

### 解绑与删除效果器

激活目标克隆器，按对象引用在 `cl.s4d_clone.effectors` 中定位目标，核对并设置 `effector_index`。只解除当前关联用 `bpy.ops.object.s4d_clone_effector(action='UNLINK')`。确认用户要从整个工程删除时才用 `REMOVE`，它会影响其他克隆器。先记录共享者名称和源对象，优先走插件命令。删除后丢弃旧对象引用，更新视图层，再从场景重新查询各组的效果器、源对象和求值实例。组合工程还要检查关联样条布尔是否继续更新。

### 克隆与其他模块叠加

- 同一原型反复排列且倒角要求相同，先在源模型添加或修改 Swift 4D 倒角，再选中该模型创建克隆。调整倒角后检查求值原型的面数、实例数量和几处代表性边缘。验证时不要为计数而将整组应用为网格。
- 已有单一网格源的克隆器，2.6.4 起可选中克隆器 → 倒角 → 源对象倒角。确认它会影响全部引用此源的副本。它保留已有整体倒角和变形器。不要自动删除原组或把整体倒角再叠加到源上。多个源先核对每个 `s4d_clone.sources[i].object`，仅处理用户指定的原型。
- 若要求整组布尔后的交界边倒角、不同缩放下的统一绝对宽度，或用户明确指定修改器顺序，检查最终几何后决定，必要时保留整体倒角。高面数或多层倒角可以用“批量调整倒角”，在弹窗改好各组参数后一次确认。涉及布尔交界边时使用精确求解器。依赖旧边序的模型保留逐刀求解。
- 自动化时先核对版本、单位、组编号和已有倒角。仅在 2.6.4 及以上、活动克隆器只有一个网格源且源没有倒角组、确实要新增时，使用 `bpy.ops.mesh.s4d_bevel_adjust(source=True, changes=[dict(name="", group_id=-1, width=0.03, segments=2, profile=0.5)])`。已有组使用实际 `group_index`，保留未要求修改的值。窗口弹窗用 `'INVOKE_DEFAULT'`。更早版本优先在创建克隆前处理源模型。


- 克隆挤出结果时退出编辑模式，保留挤出组，明确选中模型。创建后先确认 cfg.sources 中的 object 指向目标，再对活动克隆器添加简易。用相对于原位置的增量检查实例移动，避免假定所有实例从 Z=0 出发。
- 从 2.6.2 起在克隆器上添加 Swift 4D 倒角、变形器时会在求值过程中展开实例。整体形变用求值顶点检查，保留此效果时输出整组网格。独立或关联输出需要将这些修改放在源对象上。早期版本直接加在克隆器上可能无效果。
- 删除克隆器使用 object.s4d_clone_delete(object_name=cl.name)。该操作会清理专属控制对象，之后重新查找源对象，核对其父级、视口和渲染状态。
- 2.6.2 支持样条约束与普通或运动挤出双向叠加，优先调整原组的细分、距离或步数。对手动改过的约束网格，不要自动确认 base_is_ready。确认基础形态后再重新绑定。普通和运动挤出仍互斥。
- 自定义扫描先将路径的 s4d_style_sweep_settings.custom_profile 设为独立截面曲线，再设 profile_mode='CUSTOM'。用 sweep(路径名) 时省略 profile，以保留自定义截面。检查截面方向和起止封盖。

## 布尔 BOOLEAN 与样条布尔 SPLINE_BOOLEAN

只选中基础网格和切割网格，让基础网格为活动对象。以下为两个网格做可编辑差集。

```python
import bpy
ctx = bpy.context
assert ctx.mode == 'OBJECT' and len(ctx.selected_objects) == 2
assert ctx.object in ctx.selected_objects and all(o.type=='MESH' for o in ctx.selected_objects)
op = bpy.ops.s4d.bool_manager
if not op.poll() or 'FINISHED' not in op(action='NEW'):
    raise RuntimeError('布尔创建失败')
result = ctx.scene.s4d_boolean_owner or ctx.object
assert result.get('s4d_boolean_result')
print(result.name, [(i.object.name, i.operation) for i in result.s4d_boolean.inputs if i.object])
```

- 下标 0 是基础体。切换切割体运算用 `op(action='MODE',index=1,operation='DIFFERENCE')`，可换 UNION 或 INTERSECT。确认当前控制器归属。用求值网格检查非空、体积变化、破面；失败时检查尺度、共面、自交和非流形。保留可回退的原始输入。绘制体移出可能直接删除。
- 样条布尔使用闭合、共面的二维轮廓，活动轮廓为基础。调用 `bpy.ops.s4d.spline_bool_manager(action='NEW')`。检查 `s4d_spline_bool.inputs` 与填充方向。可用 MODE、REFRESH、TO_EXTRUDE；APPLY_CURVE 和 APPLY_MESH 结束程序化编辑。

### 替换切割体形状

2.6.8 起，在布尔对象列表选中已绘制的参数化切割体，在当前形状右边点「替换为」。菜单列出其他内置形状及「自定义」。上方绘制按钮用于新建。使用前确认用户允许重建网格，手工点线面编辑会丢失。带形态键的目标不能替换。

- 保留当前孔位、方向、参数尺寸、运算及阵列时，选择 BOX、CYLINDER、SPHERE 或 TORUS。默认名称可能跟着改变，保留对象引用并重新读取名称。已有自定义名称会保留。
- 要借用另一物体的造型，选「自定义」后用列表或吸管指定独立闭合实体，确认替换。复制当前求值网格，按局部各轴适配现有尺寸。原物体保留，后续修改互不联动。开放平面、无厚度几何或超百万顶点的阵列会被拒绝。先检查源形状，仍需排查自交。
- 只有用户要直接把原物体纳入布尔时，才在对象列表下方选取它并点「改用所选原物体」。对应 `settings.pick = source` 和 `bpy.ops.s4d.bool_manager(action='REPLACE')`。先确认当前控制器、活动输入和删除旧绘制体的授权。

以下函数只处理已核实的现有切割体。传入控制器、目标对象、形状标识。CUSTOM 另传来源对象。按任务选择一次调用。

```python
import bpy

def replace_shape(result, cut, kind, source=None):
    ctx = bpy.context
    cfg = result.s4d_boolean
    i = cfg.index
    if not (ctx.mode == 'OBJECT' and result.get('s4d_boolean_result')
            and 0 < i < len(cfg.inputs) and cfg.inputs[i].object == cut
            and cut.type == 'MESH' and cut.get('s4d_bool_owned')
            and cut.s4d_cut.is_property_set('shape')):
        raise ValueError('请先在正确的布尔组中选择参数化切割体')
    s = cut.s4d_cut
    if kind not in {'BOX','CYLINDER','SPHERE','TORUS','CUSTOM'}:
        raise ValueError(kind)
    if kind != 'CUSTOM' and s.shape == kind:
        return cut
    op = bpy.ops.s4d.workbench
    def change(key):
        if not op.poll() or 'FINISHED' not in op(action='CUT_SHAPE', target=cut.name, key=key):
            raise RuntimeError('切割体替换未完成，检查来源与目标')
    operation = cfg.inputs[i].operation
    if kind == 'CUSTOM':
        if not source or source in (result, cut) or source.name not in ctx.scene.objects:
            raise ValueError('请指定场景中的独立闭合实体')
        change('PICK')
        try:
            s.source = source
            change('CUSTOM')
        finally:
            if s.picking:
                change('CANCEL')
    else:
        change(kind)
    ctx.view_layer.update()
    assert cfg.inputs[i].object == cut and cfg.inputs[i].operation == operation
    assert s.shape == kind
    return cut
```

调用后检查实际孔位、切面和运算结果。目标已是 CUSTOM 时再次调用会重新取形。不要仅凭同名或同类型判断为同一物体。

### 布尔绘制排查

- 选中布尔控制器或其输入，确认当前布尔组。矩形对应 `bpy.ops.s4d.boolean_draw('INVOKE_DEFAULT', shape='BOX')`，在真实 3D 视图窗口执行。另有 CYLINDER、SPHERE、TORUS、PEN。后台自动建模可用已有网格作为输入。
- 从侧栏点形状后看视图顶部。提示已出现就移到该组模型表面按住左键拖动，滚轮调深度。起点落空时在模型上重试，无需再点按钮。若无提示，核对插件版本、活动对象、视图区和返回状态。连续绘制时按 Esc 或右键结束，按对象列表核实新增数量。
- 钢笔单击硬点、按住拖动贝塞尔点，闭合后调高度。编辑样条时选点，自由手柄用 `bpy.ops.s4d.pen_handle_mode(mode='FREE')`，另有 ALIGNED、VECTOR。检查左右手柄类型。

## 体积生成 VOLUME

先确认当前体积控制器及 `s4d_volume_data.input_items` 的顺序、目标名称和启用状态。差集有方向，先放基础体。添加、移除或重排后重新读列表。检查源对象的 `s4d_volume_input.enabled`，仅在需要改变状态时调用 `bpy.ops.s4d.vol_toggle_input(obj_name=名称)`。修改运算后检查实时结果，必要时执行 `bpy.ops.s4d.vol_update()` 并更新视图层。旧模式切回 SDF 后检查旧修改器是否仍参与求值。

验证时可用独立场景中边长 2、中心 X 为 0 和 1、同 Y/Z 的两个立方体。第一项为基础，第二项 ADD、SUBTRACT、INTERSECT 的世界 X 范围依次约为 [-1,2]、[-1,0]、[0,1]，停用第二项约为 [-1,1]。按体素精度留公差。用求值对象的 matrix_world 变换网格顶点后取范围。仅在用户要求烘焙时执行 `bpy.ops.s4d.vol_bake()`，对照烘焙前后的坐标和形状。

## 暂停与交互工具

- 对象模式下 `bpy.ops.s4d.module_pause(module='SWEEP')` 是切换操作。先核对控制器及其 `s4d_pause_模块标识` 标记，恢复时选原控制器。SWEEP 要活动扫描曲线，SPLINE_WRAP 要已应用约束的网格，VOLUME 可由输入反查所属体积，共享输入时直接选目标体积。检查无关对象的视口与渲染可见性未变。
- 运动挤出在网格编辑模式选面，从「面」菜单创建。对象模式选中已有运动挤出的网格，从「对象」菜单更新、应用或清除。插件专用 F9 默认关闭，用户需要时可在快捷键设置的对象模式或网格中分别启用。脚本直接用更新命令，保留可编辑组时不要应用。
- 循环预览在网格编辑模式用 Alt+U。圆点大小取自插件偏好 `vertex_dot_size`，在相同视角比较端点显示。Ctrl+B 接管后按原生倒角流程处理，确认或取消后重新获取编辑网格和选区。不要跨操作保存旧 BMesh 元素。

## 其余模块速查

下表命令均省略 bpy.ops.。属性路径相对操作对象。先用 probe 检查模式和参数。

| 页签 | 输入和命令 | 检查 |
| --- | --- | --- |
| 挤出 EXTRUDE | 网格编辑模式选择面，mesh.s4d_extrude_new_group(op_type='EXTRUDE')，内插用 INSET | s4d_extrude_data，确认轮廓、端面和法向 |
| 运动挤出 MOTION_EXTRUDE | 编辑模式选面，mesh.s4d_motion_extrude_create()，再调 s4d_motion_extrude_settings | 先小步数确认方向，次级挤出注意面数增长 |
| 倒角 BEVEL | mesh.s4d_bevel_new_group()；局部倒角先明确选择，空选区可能按角度处理全局边 | s4d_bevel_data，mesh.s4d_bevel_check_health() |
| 扫描 SWEEP | 激活路径曲线，curve.s4d_style_sweep() | s4d_style_sweep_settings 的 profile_mode、twist_mode、cap_mode，检查闭合接缝 |
| 样条约束 SPLINE_WRAP | 激活网格，给 s4d_spline_wrap_settings.sw_target_curve 赋曲线对象，mesh.s4d_spline_wrap_apply() | 检查轴向、sw_fit_mode、sw_frame_mode。重新绑定用 rebind，最终固化用 finalize |
| 变形器 DEFORMER | mesh.s4d_deformer_add(deform_type='BEND')，还有 TWIST、TAPER、BULGE | s4d_deformer_data，保留原生顶点组；独立权重绘制模块已移除 |
| 体积生成 VOLUME | s4d.vol_new()，已有控制器添加输入用 s4d.vol_add_selected()，s4d.vol_set_mode(obj_name=名称,mode='SUBTRACT') | s4d_volume_data，其他模式 ADD、INTERSECT。注意与网格布尔枚举不同 |
| 循环预览 LOOP_PREVIEW | 编辑网格，mesh.s4d_loop_memory(action='SAVE') 或 RESTORE；交互预览 mesh.s4d_loop_select_preview | 检查点、边、面选择模式及数量，不覆盖用户已有记忆 |
| 爆炸视图 EXPLODED_VIEW | 选装配件，s4d.explode_manager(action='NEW')，控制器 s4d_explode.progress 范围 0 到 100 | KEYFRAME_ANIM 配 anim_mode='EXPLODE'、'ASSEMBLE' 或 'ROUNDTRIP'。先检查原动画及父子层次，避免重复位移 |

轴心居中、落地、轴对齐分别为 s4d.center_origin、s4d.drop_to_ground、s4d.align_axis。区分改变轴心和移动整个物体。落地后核对整个层级的最低世界坐标。

