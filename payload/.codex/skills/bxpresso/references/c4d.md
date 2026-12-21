# C4D XPresso → BXPresso

使用配套导出器生成的 XPresso JSON。原始 .c4d 文件需先在 Cinema 4D 导出。只读核查时读取 JSON 并与场景候选对照，禁止因名称相近就写入。保留原图与原始参考帧。

## 授权导入

在 BXPresso 侧栏选择导入 C4D XPresso，或在测试副本沿用 SKILL.md 的初始化执行以下准备步骤。

```python
data = json.loads(Path("替换为导出的.json").read_text(encoding="utf-8-sig"))
g = bx.import_graph(data)
g.start_frame = scene.frame_start
bx.prepare_import_bindings(g, scene)
print(json.loads(g["c4d_import_report"]))
for row in g.bxp_import_bindings:
    print(row.source_index, row.source_name, row.target, row.axis, row.reverse)
```

1. 对照 mapped_nodes、total_nodes、unsupported 和 warnings，逐项标明未映射的端口、脚本及替代办法。节点数量相等仍需验算。
2. 按源索引、名称、层级、轴向和对象用途确认目标。重绑 `bx.rebind_missing_objects(g, scene, include_ambiguous=True)` 会实际修改唯一匹配项，返回已绑定、缺失、歧义。多候选保持待定。
3. 核对 g.use_source_fps，保护原工程帧率和动画。`bx.apply_import_bindings(g, scene, install=False)` 仍会写入绑定，可能新增属性或更改帧率。确认允许后才应用。按 [执行与驱动](execution.md) 选择执行路径。
4. 核对实际长度单位、起始帧、帧率、秒、度与弧度、HPB 顺序、局部和世界轴。用一个已知正转角确定符号。至少比较首帧、非整圈中间帧、末帧的各轴与相位。报告参考值、Blender 实测、误差和未验证项。

1.6.0 的机械、时间与曲线新节点在 Blender 内使用。没有新增相应 C4D 操作符的自动迁移保证。处理占位节点时核对源数据、单位与参考帧。
