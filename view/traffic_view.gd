class_name TrafficView
extends Node3D
## 交通车外观：慢速厢式货车（超车目标）/ 对向轿车（会车）。

func build(kind: String) -> void:
	if kind == "van":
		_build_van()
	else:
		_build_car()


func _box(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	add_child(mi)


func _wheels(xoff: float, zs: Array, r: float = 0.34) -> void:
	var tire := MatUtil.flat(Color("18191b"), 0.9)
	for wx in [xoff, -xoff]:
		for wz in zs:
			var mi := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = r
			cm.bottom_radius = r
			cm.height = 0.26
			cm.radial_segments = 12
			mi.mesh = cm
			mi.position = Vector3(wx, r, wz)
			mi.rotation_degrees = Vector3(0, 0, 90)
			mi.material_override = tire
			add_child(mi)


func _label(text: String, pos: Vector3, yaw: float, h: float, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = UiTheme.sans()
	l.font_size = 48
	l.pixel_size = h / 48.0
	l.modulate = col
	l.shaded = false
	l.position = pos
	l.rotation.y = yaw
	add_child(l)


func _build_van() -> void:
	var white := MatUtil.flat(Color("e9e4d8"), 0.55, 0.1)
	white.cull_mode = BaseMaterial3D.CULL_BACK
	var stripe := MatUtil.flat(Color("2f6a54"), 0.6)
	var glass := MatUtil.glass(Color(0.1, 0.14, 0.19, 0.9))
	var dark := MatUtil.flat(Color("26282c"), 0.7)
	_box(Vector3(2.1, 1.95, 4.5), Vector3(0, 1.45, 0.55), white)      # 货厢
	_box(Vector3(2.0, 1.25, 1.7), Vector3(0, 1.05, -2.15), white)     # 驾驶室
	_box(Vector3(1.9, 0.62, 0.06), Vector3(0, 1.42, -3.01), glass)    # 前挡
	_box(Vector3(0.06, 0.5, 1.0), Vector3(1.0, 1.42, -2.2), glass)
	_box(Vector3(0.06, 0.5, 1.0), Vector3(-1.0, 1.42, -2.2), glass)
	_box(Vector3(2.14, 0.34, 4.54), Vector3(0, 1.22, 0.55), stripe)   # 腰线
	_box(Vector3(2.06, 0.22, 0.2), Vector3(0, 0.5, -3.0), dark)       # 前杠
	_box(Vector3(2.06, 0.22, 0.2), Vector3(0, 0.5, 2.92), dark)       # 后杠
	var tail := MatUtil.emissive(Color("ff3a26"), 1.2)
	_box(Vector3(0.3, 0.14, 0.05), Vector3(0.78, 0.92, 2.96), tail)
	_box(Vector3(0.3, 0.14, 0.05), Vector3(-0.78, 0.92, 2.96), tail)
	var head := MatUtil.emissive(Color("fff0c8"), 1.4)
	_box(Vector3(0.3, 0.14, 0.05), Vector3(0.72, 0.88, -3.02), head)
	_box(Vector3(0.3, 0.14, 0.05), Vector3(-0.72, 0.88, -3.02), head)
	_wheels(0.92, [-2.2, 1.7], 0.36)
	_label("顺达速运", Vector3(0, 1.85, 2.815), 0.0, 0.42, Color("2f6a54"))
	_label("慢", Vector3(1.065, 1.25, 0.4), PI * 0.5, 0.5, Color("f2ebdf"))


func _build_car() -> void:
	var body := MatUtil.flat(Color("3d5a80"), 0.45, 0.2)
	body.cull_mode = BaseMaterial3D.CULL_BACK
	var glass := MatUtil.glass(Color(0.1, 0.14, 0.19, 0.9))
	var dark := MatUtil.flat(Color("24262a"), 0.7)
	_box(Vector3(1.78, 0.5, 4.3), Vector3(0, 0.62, 0), body)
	_box(Vector3(1.56, 0.42, 2.0), Vector3(0, 1.1, 0.15), body)
	_box(Vector3(1.44, 0.05, 0.86), Vector3(0, 1.1, -0.82), glass)
	_box(Vector3(1.44, 0.05, 0.8), Vector3(0, 1.1, 1.1), glass)
	_box(Vector3(1.6, 0.22, 0.18), Vector3(0, 0.46, -2.15), dark)
	_box(Vector3(1.6, 0.22, 0.18), Vector3(0, 0.46, 2.15), dark)
	var tail := MatUtil.emissive(Color("ff3a26"), 1.0)
	_box(Vector3(0.34, 0.11, 0.05), Vector3(0.58, 0.82, 2.17), tail)
	_box(Vector3(0.34, 0.11, 0.05), Vector3(-0.58, 0.82, 2.17), tail)
	var head := MatUtil.emissive(Color("fff0c8"), 1.2)
	_box(Vector3(0.32, 0.11, 0.05), Vector3(0.58, 0.74, -2.17), head)
	_box(Vector3(0.32, 0.11, 0.05), Vector3(-0.58, 0.74, -2.17), head)
	_wheels(0.8, [-1.32, 1.32], 0.31)
