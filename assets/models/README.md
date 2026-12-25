# assets/models

本项目默认**不包含任何外部模型**：考试车与交通车均由 `view/car_view.gd`、`view/traffic_view.gd` 用基础几何体程序化拼出。

如果想换成下载的模型（推荐 CC0 协议的免费素材，例如 Kenney 的 Car Kit / City Kit）：

1. 把 `.glb` / `.gltf` 文件放到本目录（例如 `assets/models/sedan.glb`）。
2. 用 Godot 编辑器打开项目，确认资源已导入。
3. 在 `CarView._build()` 中用 `load("res://assets/models/sedan.glb").instantiate()` 替换程序化车身节点（保留 `wheels` 车轮节点与 `_mat_sig_l` / `_mat_sig_r` / `_mat_tail` 等灯光材质的引用，即可继续复用转向灯、刹车灯与车轮转向逻辑）。
4. 若模型车头朝向/尺寸不同，在 `CarView` 内套一层 `Node3D` 调整缩放与朝向，使车头朝 **−Z**、车宽约 1.84m、轴距约 2.7m。

放素材时请把对应的 LICENSE 文件一并放在本目录，并在 README 中注明来源。
