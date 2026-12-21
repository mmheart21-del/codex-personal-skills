# 故障排查 / Diagnostics

沿用 SKILL.md 初始化。只读时执行以下检查，按需把 diagnose() 改为 diagnose("图名")。

```python
diagnose = tool("diagnose_drivers", "diagnose")
print(json.dumps(diagnose(), ensure_ascii=False, indent=2))
```

先看 global_pause、paused、paused_ports，再看 mode、issues、detail、can_restore。shared_targets 是多处声明写入的静态通道，包含可能暂停的图。dynamic_targets 要沿物体输入追踪实际目标。其他场景的对象提示仅说明当前上下文。没有报错不代表运动数值通过。

| 现象 | 检查顺序 |
| --- | --- |
| 接线后不动 | 查看目标输入是否真正相连、是否为正确骨骼和轴。查三层暂停、是否存在原生曲线、实时开关、动画保护、非法缩放和表达式长度 |
| 控制器跳位或拖动后回弹 | 查 details 中控制器是否成为写入目标，检查约束、父级、增量变换。区分大纲排序变化与局部或世界位置改变 |
| prop 不同步 | 区分物体与姿态骨骼。核对路径、读写权限与控制来源。数据变了但界面未更新时单独记录重绘问题 |
| 滞后一帧 | 按上游到下游核对局部与世界值、场景归属和反馈。经授权在副本改一次源值，记录一次更新后的值，再比较第二次更新 |
| Driver inactive | 对照主动暂停标记与实际 mute、valid、保护条件。Channels paused 单独列出。先解除错误原因，再决定是否恢复 |
| 卡顿 | 在副本以相同节点数、视口、帧段分别比较改源值、改无关对象、打开管理器、显示端口数值。记录中位数和慢帧，区分界面与计算耗时 |

明确列出图 → 物体 → RNA 路径及分量、证据、影响和最小修复。大图只展开目标图的 details。诊断不会穷举动态目标、嵌套组运行时绑定、每个帧的反馈或任意外部脚本。

1.6.0 检查 hybrid 模式的 live_nodes、原生曲线数和 evaluation_issue。输入依赖复杂、跳帧缺历史时先查是否计算过缓存，征得工程编辑授权后再重算。

- `mode=hybrid, auto=false` 表示手动混合。检查 `live`、`owned_curves` 及具体通道，不要只看原生编译提示。
- `mode=baked` 表示有烘焙记录。`bake_records` 是摘要中的记录数，`baked_ports` 是诊断时仍与本图记录相符的静态端口。曲线、动作名称或通道变化后需重新核对，外部驱动和 NLA 受保护。
- 检查帧率、历史关键帧变化及跳帧时的复现顺序，参见 [压装机复核](workshop.md#压装机复核)。只读时不要点计算状态缓存或修改任何属性。
