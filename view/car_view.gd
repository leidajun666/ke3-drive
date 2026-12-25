class_name CarView
extends Node3D
## 程序化低多边形「考试车」：白车身 + 车轮转向/滚动 + 转向灯/刹车灯/大灯 + 悬挂俯仰侧倾。

var pivot: Node3D
var wheels: Array = []            # [{pivot: Node3D, spin: Node3D, front: bool}]
var _mat_body: StandardMaterial3D
var _mat_head: StandardMaterial3D
var _mat_tail: StandardMaterial3D
var _mat_sig_l: StandardMaterial3D
var _mat_sig_r: StandardMaterial3D
var _mat_rev: StandardMaterial3D
var _mesh_cache: Dictionary = {}
var _beam: SpotLight3D
var _roll := 0.0
var _pitch := 0.0
var _wheel_angle := 0.0
var _smoke: Array = []           # 后轮两团漂移胎烟 [CPUParticles3D, CPUParticles3D]


func _ready() -> void:
	_build()


func _box(size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var key := "%.2f_%.2f_%.2f" % [size.x, size.y, size.z]
	var mesh: BoxMesh
	if _mesh_cache.has(key):
		mesh = _mesh_cache[key]
	else:
		mesh = BoxMesh.new()
		mesh.size = size
		_mesh_cache[key] = mesh
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	pivot.add_child(mi)
	return mi


func _build() -> void:
	pivot = Node3D.new()
	pivot.name = "Body"
	add_child(pivot)
	_mat_body = MatUtil.flat(Color("ece7dd"), 0.42, 0.18)
	_mat_body.cull_mode = BaseMaterial3D.CULL_BACK
	var trim := MatUtil.flat(Color("22252b"), 0.6, 0.1)
	var glass := MatUtil.glass(Color(0.1, 0.14, 0.19, 0.88))
	glass.cull_mode = BaseMaterial3D.CULL_BACK
	_mat_head = StandardMaterial3D.new()
	_mat_head.albedo_color = Color("f6efd8")
	_mat_head.roughness = 0.25
	_mat_head.emission_enabled = true
	_mat_head.emission = Color("fff0c8")
	_mat_head.emission_energy_multiplier = 0.25
	_mat_tail = StandardMaterial3D.new()
	_mat_tail.albedo_color = Color("b3271c")
	_mat_tail.roughness = 0.35
	_mat_tail.emission_enabled = true
	_mat_tail.emission = Color("ff3a26")
	_mat_tail.emission_energy_multiplier = 0.5
	_mat_sig_l = StandardMaterial3D.new()
	_mat_sig_l.albedo_color = Color("7a4a18")
	_mat_sig_l.emission_enabled = true
	_mat_sig_l.emission = Color("ffa326")
	_mat_sig_l.emission_energy_multiplier = 0.0
	_mat_sig_r = _mat_sig_l.duplicate()
	_mat_rev = StandardMaterial3D.new()
	_mat_rev.albedo_color = Color("c9c6bd")
	_mat_rev.emission_enabled = true
	_mat_rev.emission = Color("ffffff")
	_mat_rev.emission_energy_multiplier = 0.0

	# 车身
	_box(Vector3(1.80, 0.46, 4.40), Vector3(0, 0.63, 0), _mat_body)
	_box(Vector3(1.70, 0.20, 4.10), Vector3(0, 0.93, 0.02), _mat_body)
	_box(Vector3(1.66, 0.10, 1.20), Vector3(0, 1.02, -1.52), _mat_body)
	_box(Vector3(1.66, 0.12, 0.92), Vector3(0, 1.03, 1.62), _mat_body)
	_box(Vector3(1.54, 0.44, 2.00), Vector3(0, 1.23, 0.18), _mat_body)
	# 前挡 / 后挡 / 侧窗
	_box(Vector3(1.46, 0.04, 0.92), Vector3(0, 1.22, -0.80), glass, Vector3(-34, 0, 0))
	_box(Vector3(1.46, 0.04, 0.82), Vector3(0, 1.23, 1.14), glass, Vector3(34, 0, 0))
	_box(Vector3(0.03, 0.32, 1.62), Vector3(0.785, 1.27, 0.17), glass)
	_box(Vector3(0.03, 0.32, 1.62), Vector3(-0.785, 1.27, 0.17), glass)
	# 保险杠 / 格栅 / 后视镜
	_box(Vector3(1.86, 0.24, 0.22), Vector3(0, 0.46, -2.20), trim)
	_box(Vector3(1.86, 0.24, 0.22), Vector3(0, 0.48, 2.20), trim)
	_box(Vector3(1.02, 0.14, 0.06), Vector3(0, 0.68, -2.31), trim)
	_box(Vector3(0.16, 0.10, 0.10), Vector3(0.97, 1.12, -0.60), _mat_body)
	_box(Vector3(0.16, 0.10, 0.10), Vector3(-0.97, 1.12, -0.60), _mat_body)
	# 大灯 / 尾灯 / 转向灯 / 倒车灯
	_box(Vector3(0.34, 0.12, 0.06), Vector3(0.60, 0.74, -2.26), _mat_head)
	_box(Vector3(0.34, 0.12, 0.06), Vector3(-0.60, 0.74, -2.26), _mat_head)
	_box(Vector3(0.40, 0.11, 0.05), Vector3(0.58, 0.84, 2.27), _mat_tail)
	_box(Vector3(0.40, 0.11, 0.05), Vector3(-0.58, 0.84, 2.27), _mat_tail)
	# 车头朝 -Z，因此 +X 是车身右侧、-X 是左侧
	_box(Vector3(0.11, 0.10, 0.06), Vector3(0.83, 0.74, -2.26), _mat_sig_r)
	_box(Vector3(0.11, 0.10, 0.06), Vector3(-0.83, 0.74, -2.26), _mat_sig_l)
	_box(Vector3(0.12, 0.10, 0.05), Vector3(0.83, 0.84, 2.27), _mat_sig_r)
	_box(Vector3(0.12, 0.10, 0.05), Vector3(-0.93, 0.84, 2.27), _mat_sig_l)
	_box(Vector3(0.20, 0.08, 0.05), Vector3(0.30, 0.70, 2.275), _mat_rev)
	_box(Vector3(0.20, 0.08, 0.05), Vector3(-0.30, 0.70, 2.275), _mat_rev)
	# 车顶「考试车」灯箱
	var sign_mat := MatUtil.flat(Color("f6f1e4"), 0.5)
	sign_mat.emission_enabled = true
	sign_mat.emission = Color("fff4d6")
	sign_mat.emission_energy_multiplier = 0.25
	_box(Vector3(0.56, 0.15, 0.36), Vector3(0, 1.52, 0.15), sign_mat)
	# 车牌
	_add_plate("学A·3001", Vector3(-0.10, 0.56, 2.32), 0.0, 0.13)
	_add_plate("学A·3001", Vector3(-0.10, 0.50, -2.32), PI, 0.10)

	# 车轮
	var tire_mat := MatUtil.flat(Color("18191b"), 0.9)
	var rim_mat := MatUtil.flat(Color("b9bcc2"), 0.35, 0.6)
	for wx in [0.80, -0.80]:
		for wz in [-1.36, 1.36]:
			var front: bool = wz < 0.0
			var wp := Node3D.new()
			wp.position = Vector3(wx, 0.32, wz)
			pivot.add_child(wp)
			var spin := Node3D.new()
			wp.add_child(spin)
			var tire := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.32
			cm.bottom_radius = 0.32
			cm.height = 0.23
			cm.radial_segments = 16
			tire.mesh = cm
			tire.rotation_degrees = Vector3(0, 0, 90)
			tire.material_override = tire_mat
			spin.add_child(tire)
			var rim := MeshInstance3D.new()
			var rm := CylinderMesh.new()
			rm.top_radius = 0.19
			rm.bottom_radius = 0.19
			rm.height = 0.245
			rm.radial_segments = 12
			rim.mesh = rm
			rim.rotation_degrees = Vector3(0, 0, 90)
			rim.material_override = rim_mat
			spin.add_child(rim)
			wheels.append({"pivot": wp, "spin": spin, "front": front})

	# 后轮胎烟（漂移时喷出，世界空间留在车后）
	_make_smoke(Vector3(-0.80, 0.30, 1.36))
	_make_smoke(Vector3(0.80, 0.30, 1.36))

	# 夜间大灯光束
	_beam = SpotLight3D.new()
	_beam.position = Vector3(0, 0.8, -2.2)
	_beam.rotation_degrees = Vector3(-6, 0, 0)
	_beam.spot_range = 55.0
	_beam.spot_angle = 26.0
	_beam.light_energy = 5.0
	_beam.light_color = Color("fff0cc")
	_beam.visible = false
	pivot.add_child(_beam)


func _make_smoke(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.position = pos
	p.amount = 52
	p.lifetime = 1.15
	p.local_coords = false
	p.emitting = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.2
	p.direction = Vector3(0.0, 0.8, 0.7)
	p.spread = 55.0
	p.gravity = Vector3(0.0, 0.8, 0.0)
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.9
	p.damping_min = 0.9
	p.damping_max = 1.8
	p.scale_amount_min = 0.55
	p.scale_amount_max = 0.9
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.5))
	c.add_point(Vector2(0.45, 1.7))
	c.add_point(Vector2(1.0, 3.3))
	p.scale_amount_curve = c
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	g.colors = PackedColorArray([
		Color(0.90, 0.89, 0.86, 0.0),
		Color(0.90, 0.89, 0.86, 0.40),
		Color(0.86, 0.85, 0.82, 0.0),
	])
	p.color_ramp = g
	var qm := QuadMesh.new()
	qm.size = Vector2(1.0, 1.0)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.billboard_keep_scale = true
	sm.vertex_color_use_as_albedo = true
	var tex := GradientTexture2D.new()
	var tg := Gradient.new()
	tg.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	tg.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	tex.gradient = tg
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	sm.albedo_texture = tex
	qm.material = sm
	p.mesh = qm
	pivot.add_child(p)
	_smoke.append(p)


func _add_plate(text: String, pos: Vector3, yaw: float, h: float) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = UiTheme.sans()
	l.font_size = 48
	l.pixel_size = h / 48.0
	l.modulate = Color("1c2a4a")
	l.shaded = false
	l.position = pos
	l.rotation.y = yaw
	pivot.add_child(l)


func update_view(dt: float, m: VehicleModel, night: float = 0.0) -> void:
	position = Vector3(m.pos.x, 0.0, m.pos.y)
	rotation.y = m.yaw
	# 悬挂：侧倾 / 俯仰
	_roll = lerpf(_roll, clampf(-m.lat_acc * 0.011, -0.07, 0.07), 1.0 - exp(-dt * 6.0))
	_pitch = lerpf(_pitch, clampf(m.acc * 0.009, -0.035, 0.03), 1.0 - exp(-dt * 6.0))
	pivot.rotation = Vector3(_pitch, 0.0, _roll)
	# 车轮：前轮随车速滚动；拉手刹时后轮抱死停转
	_wheel_angle -= m.speed * dt / 0.32
	for w in wheels:
		var spin: Node3D = w.spin
		if w.front or not m.handbrake:
			spin.rotation.x = _wheel_angle
		if w.front:
			var wp: Node3D = w.pivot
			wp.rotation.y = m.steer
	# 漂移胎烟：侧滑或手刹抱死时后轮冒烟
	var sliding: bool = (absf(m.lat_v) > 0.7 and m.total_speed() > 2.2) or (m.handbrake and m.total_speed() > 2.0)
	for p in _smoke:
		(p as CPUParticles3D).emitting = sliding
	# 灯光
	var braking: bool = m.brake > 0.05 or m.handbrake
	match m.headlight:
		0:
			_mat_head.emission_energy_multiplier = 0.05
		1:
			_mat_head.emission_energy_multiplier = 0.5
		2:
			_mat_head.emission_energy_multiplier = 2.2
		3:
			_mat_head.emission_energy_multiplier = 3.4
	_mat_tail.emission_energy_multiplier = 4.0 if braking else (1.5 if m.headlight >= 1 else 0.5)
	_mat_rev.emission_energy_multiplier = 2.2 if m.gear == -1 else 0.0
	_beam.visible = night > 0.35 and m.headlight >= 2
	_beam.light_energy = 6.5 if m.headlight == 3 else (4.2 if m.headlight == 2 else 0.0)
	# 转向灯闪烁
	var phase := fmod(m.clock, 0.72) < 0.36
	var left_on: bool = (m.sig_left or m.hazard) and phase
	var right_on: bool = (m.sig_right or m.hazard) and phase
	_mat_sig_l.emission_energy_multiplier = 3.2 if left_on else 0.0
	_mat_sig_r.emission_energy_multiplier = 3.2 if right_on else 0.0
