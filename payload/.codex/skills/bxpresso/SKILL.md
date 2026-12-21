---
name: bxpresso
description: 用 Blender 的 BXPresso（B XPresso）检查、创建、修改和验证可编辑机械联动节点图。适合 1.6.1 的材质、灯光、相机、IK、形态键、集合、F 曲线、资产重绑，分段控制、历史延迟、转速积分、可视化曲线、机械传动、几何节点修改器、动画资产及混合执行，也适合空物体或骨骼属性控制，排查暂停、跨图延迟、驱动冲突，以及迁移 C4D XPresso JSON。Use for BXPresso graph automation, driver diagnostics and motion checks.
---

# BXPresso

在 BXPresso 节点编辑器内按 Shift+A → 常规 → 时间，或 Shift+A → 计算 → 数学运算。若只见新建节点图，先打开已有图或新建图。1.6.0 只显示运动控制、机械、数学与空间时，升级至 1.6.1 后重启 Blender 即可恢复菜单，无需重建图。

以 Blender 5.3、BXPresso 1.6.1 为验证基线。按用户语言回答，保留对象名、RNA 路径与英文接口名。用户需要可编辑节点图时，通过插件建图，保留驱动归属。

## 先确认现场

1. 区分只读检查、操作指导、授权编辑、测试和保存。只读时不切帧、不改值、不刷新驱动、不重绑、不保存。没有 Blender 连接或执行结果时，明确给出操作步骤或待运行代码。
2. 在 Blender 的 Python 环境中运行以下代码。通过 MCP 时使用客户端提供的 Blender 代码执行工具。将 root 换为 Blender 进程可访问的本 Skill 解压目录，先核对脚本来源。不要执行工程中附带的陌生代码。
3. 核对返回的文件、场景、帧、实际启用模块及磁盘清单版本。安装包刚替换时，已加载的模块可能仍是旧版。多实例、重名或接口不符时先定位，避免猜测目标。旧版先做摘要，写入前核实相应函数与参数。

```python
import bpy, runpy, json
from pathlib import Path
root = Path(r"替换成包含 SKILL.md 的 bxpresso 文件夹")
def tool(script, function):
    return runpy.run_path(str(root / "scripts" / (script + ".py")))[function]
inspect = tool("inspect_graphs", "inspect_graphs")
print(json.dumps(inspect(), ensure_ascii=False))
bx = tool("inspect_graphs", "addon")()
scene = bpy.context.scene
```

不同 MCP 调用可能不共享变量，需要时重跑初始化。大工程先取摘要，再用 `inspect("实际图名", details=True)` 查单图的绑定、连线与原生驱动来源。

## 按任务加载

1.6.0 沿用产品 6 的设备授权。只读摘要检查 `authorized`，业务调用前通过 `bx.licensing.authorized()` 确认本机可用。未激活时指引在插件偏好设置中操作。不要索取令牌、复用测试凭据或改动授权模块。授权状态与用户是否同意修改工程分别确认。

- [Blender 原生联动](references/native.md) · 数据块、几何节点、形态键、集合、曲线、资产和批量建图。
- [1.6.0 动画工作台](references/workshop.md) · 51 个新增节点、机械分段、混合执行、状态缓存、曲线、资产与视图控制器。
- [对象与端口](references/ports.md) · 物体、姿态骨骼、修改器、形态键、逻辑顺序与排版。
- [执行与驱动](references/execution.md) · 原生驱动、实时求值、暂停、恢复、烘焙和跨图更新。
- [机械联动](references/mechanisms.md) · 批量建图、支腿、液压缸、齿轮、搅拌与采样验证。
- [故障排查](references/diagnostics.md) · 驱动不动、跳位、延迟、丢失绑定和卡顿。
- [C4D 迁移](references/c4d.md) · JSON 导入、重绑、单位与对照验收。

## 1.6.0 验收重点

先用 native_channels 检查共享数据和真实 RNA 路径。对照原生驱动、视图求值、保存重开和烘焙后的值。材质节点树的所有者、灯光数据和相机数据要与物体本身区分。

只读检查时实际执行 diagnose，区分 auto、mode、live、owned_curves、baked_ports 与 issues。混合图切到手动后仍可能同时存在原生驱动和实时分支。烘焙后用副本重开验收，保护已有关键帧。用户允许测试时，修改历史输入或帧率后先对照直接跳帧结果，再做缓存重算对照，避免预先清空缓存掩盖问题。

## 交付

编辑前列出控制源、目标通道、基准值、倍率、单位和空间。已有图先查归属、当前姿态和动画保护，尽量复用，避免重复创建。只改用户指定的范围。需要改变输入或帧的验收用副本，操作失败时清理本次新增内容，保留原工程。仅按要求保存。

报告图名、执行方式、目标路径、暂停或冲突、期望与实测值、恢复和保存情况。未实测项单列。教学给出编辑器、菜单、端口方向和参数，不只给搜索快捷键。
