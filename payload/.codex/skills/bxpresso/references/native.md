# Blender 原生联动 · 1.6.0

沿用 SKILL.md 的初始化。只读任务仅查通道和诊断，切勿建图、移动时间、激活或保存。插件版本和 bx.native 必须同时可用。

## 发现端口

```python
channels = tool("native_channels", "channels")
rows = list(channels("设备", "MATERIAL", match="Emission", for_write=True))
print(json.dumps(rows, ensure_ascii=False))
```

scope 可取 DATA、MATERIAL、MODIFIER、SHAPE、POSE、CONSTRAINT、OBJECT。中文工程先不筛选，读取真实标签。向 bx.add_property_port 传入 **path 和 index**，native_path 仅用于查动画数据。不要从翻译文字猜端口。查 users、animation、editable 后再执行 diagnose。列表不保证没有外部链接、实时图占用或同帧反馈。

- DATA 读取灯光功率、RGB、阴影开关及相机焦距、景深和光圈。焦点对象会影响对焦距离的实际效果。灯光明灭可通过功率映射到 0 或控制可见性。
- MATERIAL 枚举当前物体材质槽中未连接的数值输入及 Value、RGB 输出，支持发光、颜色分量和 Alpha。先检查材质共用关系及渲染设置。已连线插口应沿连线回到上游控制。材质或着色节点改名后需复核路径。右键操作时选中使用该材质的物体。
- POSE 有旋转模式对应的变换、数值自定义属性和可动画 IK 参数。CONSTRAINT 可查 IK、样条 IK 及其他约束影响力。不要同时驱动受 IK 控制的解算结果。
- GN 批量建端口使用下方的 GN 模式。仅支持修改器中可编辑的数值接口。接口被删除或重命名后用修改器节点重绑并复查连线。

## 建图

授权编辑后，3D 视图 → N → BXPresso → Blender 原生联动。选择目标或勾选集合及子集合，指定控制物体、源自定义属性和范围。集合只在建图时枚举。共享对象和数据要先核对影响，避免误改其他实例。

```python
src = scene.objects["控制器"]
objs = bx.native.targets(scene, [], bpy.data.collections["机械臂"], src, "")
g = bx.native.batch(scene, objs, "MOVE", source=src, prop="进度", start=0, end=100,
                    axis=2, low=0, high=1.5, offset=True)
```

- MOVE、TURN、SCALE 为局部单轴控制，轴 0/1/2。TURN 的 **批量参数** low 和 high 输入度，内部存弧度。offset=True 以建图时现值为底，在该值上加输出，非自动保持非零输入下的姿态。
- GN 创建独立图，每个修改器一个物体节点，先检查再接线。SHAPE 的 blend 取 ALL、SEQUENCE 或 CROSS，按相对形态键顺序同步、依次或交叉。pattern 为形态键名称包含的文字。
- POWER、LENS、FOCUS、FSTOP 使用 low 和 high 指定输出范围。VISIBILITY 的 threshold 使用源属性本身的数值，高于阈值时显示，viewport 和 render 分别控制视图和渲染。隐藏视图前确保控制器不在目标里。
- 新图独立创建。操作后用 inspect 与 diagnose 核对，授权后用 verify_animation 在副本采样。已占用通道应中止，不能直接删除关键帧或驱动。

## 曲线与资产

曲线编辑器 → 通道 → F 曲线转为 BXPresso 曲线映射。在 BXPresso 中指定目标图，导入单一活动 F 曲线。横向为原始帧区间，纵向为采样值范围。导出时选中曲线映射，节点编辑器 N → BXPresso → Blender 原生联动 → 曲线映射转为独立 F 曲线。在场景帧段上生成独立空对象的 value 自定义属性，检查是否需要换帧段。导入为 129 点采样，导出按整数帧采样，原有手柄和修改器不会逐个复制。尖峰和阶跃须单独抽查。

节点编辑器同一面板可将整图保存到资产库中的新 .blend。资产浏览器选中 BXPresso 模板，右键使用或按 Alt 拖到 BXPresso 区域。载入的是暂停的独立节点图。按原名匹配或手动指定，确认端口路径、父级、空间和共享数据后再启动。复杂外部数据应另行核对，不要用名称相似度猜测。脚本入口 bx.native.load_template(path=文件路径,name=资产名)，再 bx.native.bind_template(图,scene,原名到物体字典,activate=False) 检查缺项。用户允许后才可用 activate=True 启动。
