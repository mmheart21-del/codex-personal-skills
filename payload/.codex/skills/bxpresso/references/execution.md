# 执行与驱动 / Execution

## 选择路径

- 线性联动、时间或简单数学优先原生驱动。编辑时插件可能自动同步，先查已有归属。新图可先设 `g.drivers_paused = True`，构建完检查 `bx.compile_driver_plan(g, scene)`。确认允许应用后用 `bx.install_drivers(g, scene, preserve_mutes=True)`，成功后再解除本次设置的暂停。已有图保留原暂停状态和用户静音。
- Noise、Memory、Freeze、Iteration、Collision 等需要图求值的节点，先用 `bx.preflight(g, "EVALUATE")` 检查。授权后在图的顶栏或侧栏开启实时求值 Live Evaluate。检查是否已有原生曲线写入同一目标。一个通道只留一个写入者。实时端口数值 auto_preview 只控制显示。
- 预览用于看快照。求值会写场景。烘焙会写关键帧，先确认帧段、起始状态与已有动画，使用工程副本顺播验收。跳帧会重置部分状态，不能替代逐帧测试。
- 表达式接近 240 字符时精简计算，必要时换实时求值。矢量原生驱动逐轴核对。不要绕过驱动、只读、关键帧和 NLA 保护。

## 暂停与恢复

BXPresso 编辑器 → N 面板 → 驱动器。依次检查全局暂停 `bx.all_drivers_paused()`、图暂停 `g.drivers_paused`、驱动关系管理器里输入端口的 `bxp_channel_pause`。主动暂停和保护性静音分别报告。恢复单个通道前明确用户希望恢复的范围。

管理器操作使用 `bpy.ops.bxp.manage_channel(graph_name=g.name, node_name=n.name, port=s.identifier, action="PAUSE")`，n 为目标节点，s 为输入。恢复用 RESUME。REMOVE 会改变图连线，不能用作暂停。修正非法缩放等保护条件后检查 `bx.driver_diagnostics(g, scene)["can_restore"]`，再按授权使用恢复驱动器。

## 跨图

先画出源到目标的依赖顺序，排除同帧自环。实时图分别比较一次更新后的中间对象局部值、世界矩阵和末端值。1.4.2 对普通物体跨图世界变换有修复，父级、约束和骨骼仍应单独采样。World Scale 读幅度，镜像或零缩放可能触发世界旋转保护。共享物体要在各相关场景复查。

## 1.6.0 自动模式

新建按钮的图默认 auto_route。用 bx.studio.auto_exclude(g,scene) 只读检查实时分支，用 bx.studio.route(g,scene) 明确执行安装。自动模式写入会跳过本图原生驱动，保留外部驱动、动画和暂停保护。详情见 [动画工作台](workshop.md)。

Manual 切换的是自动分配。已有混合图保留本图原生通道，实时分支在求值和烘焙时跳过它们。验证 1.6.0 的实际实时路径用 `bx.preflight(g, "AUTO" if bx.studio.mixed(g) else "EVALUATE")`。独立 EVALUATE 检查仍拒绝带驱动的目标。

烘焙成功写入后会停止自动分配和实时求值，已有原生驱动保留。重开后 check = diagnose(g.name) 应能区分已烘焙通道与外部动画。旧版已烘焙的文件没有来源记录，按受保护的动画处理。不要自动删除或重烘焙。
