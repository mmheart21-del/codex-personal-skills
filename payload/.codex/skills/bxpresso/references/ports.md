# 对象与端口 / Object ports

沿用 SKILL.md 的初始化。节点编辑器切到 BXPresso，N 面板打开 BXPresso，选择已有图或新建。把大纲视图中的对象拖入画布，也可在添加菜单创建 Object 并指定物体。源节点添加输出端口，受控节点添加输入端口，从源连向目标。

## 先读候选

```python
obj = scene.objects["实际物体名"]
for scope in ("OBJECT", "MODIFIER", "CONSTRAINT", "POSE", "SHAPE"):
    for c in bx.list_channels(obj, scope, for_write=False):
        print(scope, c.label, c.path, c.index)
```

写入前用 `for_write=True` 再查。只用实际暴露的数值项。MODIFIER 包括支持的几何节点接口，SHAPE 用相对形态键。修改器改名或接口重建后重新查路径。普通变换另用专用端口。

## 授权建图时

以下假设 g 是已确认的目标图，src、dst 是场景对象。已有节点和端口先复用。

```python
a = bx.add_node(g, "Object")
a.entity = src
b = bx.add_node(g, "Object")
b.entity = dst
out = bx.add_property_port(a, bx.id_path("行程"), -1, is_input=False)
dest = bx.add_object_output(b, "Location", 1, is_input=True)
g.links.new(out, dest)
```

- 这条直连会将目标局部 Y 设成输入值。需要保持初始位置时用机械联动中的偏移公式。只读控制器属性时，不给控制器添加位置输入。
- 物体自定义属性用 `bx.id_path("prop")`。姿态骨骼用 `src.pose.bones["Bone"].path_from_id() + bx.id_path("prop")`，节点绑定骨架物体。核对骨架物体、骨架数据、编辑骨与姿态骨的区别。
- 标量索引为 -1，数组从 0 开始。Location、Rotation、Scale 用 0/1/2 表示 XYZ。整矢量用 Location Vector 等。World Location、World Rotation、World Scale 和矩阵只读。旋转按弧度处理。
- 未受控可写属性通过节点原生控件与原属性同步。受控值先查 Linked、Driver、Keyframe、NLA、Read-only。不要把 socket.default_value 当成对象属性写回。
- 枚举节点用 `bx.CATEGORIES` 和 `bx.SPECS`。重新排过端口时用 `bx.logical_sockets(node.inputs)` 及 outputs，连线按 identifier 核对。新图用 `bx.arrange_nodes(g)`，整理现有选区用 `bx.arrange_nodes(g, selected_only=True)`。只为排版时不用改变求值结构的 XGroup。

1.6.0 用几何节点修改器专用入口读写接口。物体节点上 gn_name、gn_owner 区分代理绑定。改名后授权调用 bx.workbench.sync_geometry(n,modifier) 前先核对真实修改器和旧连线。
