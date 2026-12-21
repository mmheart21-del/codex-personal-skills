# 机械联动 / Mechanical rigs

以下示例沿用 SKILL.md 初始化。先确认对象名、单位、局部轴、正方向、父级及机械零位。建图会立即安装驱动，采样会临时改动场景。只在授权的场景或测试副本执行。

## 一控多与反向支腿

假定空物体“控制”的浮点属性“行程”初值为 0.5，左右物体局部 Y 分别为 1 和 -1。输入变为 1 时，预期位置为 2 和 -2。先检查目标没有被其他图、驱动或关键帧控制。

```python
create = tool("build_linkage", "create")
g = create("支腿", "控制", "行程", [
    dict(object="左", channel="Location", axis="Y", factor=2),
    dict(object="右", channel="Location", axis="Y", factor=-2),
])
```

脚本仅新建独立映射图并自动排版，不覆盖同名图。源限已有物体数值自定义属性。目标支持 Location、Rotation（欧拉弧度）、Scale 和 Custom Property（将 axis 换为 property 键，指定已有属性名）。骨骼与修改器改用 [对象与端口](ports.md)。

- 默认 keep=True，输出为初始目标 + (输入 − 初始输入) × factor + offset。keep=False 时为输入 × factor + offset。非零偏移或限幅可能立刻移动物体。
- limits=[下限, 上限] 按目标单位裁剪。delay 是从场景起始帧开始等待的非负整数帧数，等待期间保持初值，达到门槛后使用当下输入。它不会回放过去的输入。多目标可按行号交替正负号和递增 delay。
- 物体方向受父级旋转影响。若两侧轴本就相反，先用小行程确认是否还需负号。控制器只提供属性，不应被写入变换。

## 其他结构

| 机构 | 连线与计算 | 验收 |
| --- | --- | --- |
| 液压缸 | 行程 → Range Map，将 0～100 映射到 0～有效行程 → Clamp → 杆件局部伸出轴。若原点非零再加零位 | 缩回、中点、全伸、越界。缸体朝向另核对约束 |
| 外啮合齿轮 | 主轴 Rotation → Math 乘以负的主动齿数 / 从动齿数 → 加安装相位 → 从轴 Rotation | 20 齿带 40 齿，主动 +90° 对应从动变化 −45° |
| 双轴或三轴搅拌 | 恒定 RPM × 2π / 60 得到角速度，乘 Time 秒数，分支乘方向并加相位后接各轴 Rotation | 60 RPM 半秒转 π。双轴可用 90°，三轴可用 0°、120°、240°，以实际装配避让为准 |

变速时须积分角速度，直接乘当前秒数会跳角。位置使用 Blender 场景长度，角度常量转换一次为弧度。局部欧拉连续角与折返的世界角分开验收。

## 数值验收

```python
verify = tool("verify_animation", "verify")
targets = [("左", "location", 1), ("右", "location", 1)]
report = verify(targets, [(0, [0, 0]), (1, [2, -2])], source=("控制", "行程"))
print(report)
```

source 只接受可写且未受控的浮点自定义属性。省略 source 时每个样本的首项为整数帧，例如 `verify([("延迟", "location", 1)], [(1, [0]), (4, [1])])`。标量索引用 -1。按顺序读取求值后的目标，默认绝对容差 1e-5。逐条查看 expected、actual 和 passed。脚本尝试恢复输入或原帧，无法撤销模拟缓存、其他回调副作用或工程已修改标记。

1.6.0 支持 [机械节点和分段控制](workshop.md)。变速使用 RPM Integral 或 Mixer。分段输出为绝对位置，使用 build_sequence 前核对用户希望保持的初值。
