class_name DriveCamera
extends Camera3D
## 机位：0 追尾 / 1 车头 / 2 远景。带速度自适应 FOV 与平滑跟随。

var mode: int = 0
var _pos := Vector3.ZERO
var _look := Vector3.ZERO
var _fov := 62.0
var _inited := false


func _ready() -> void:
	near = 0.08
	far = 2400.0
	fov = 62.0
	current = true


func snap(m: VehicleModel) -> void:
	var t := _targets(m)
	_pos = t[0]
	_look = t[1]
	_fov = t[2]
	_inited = true
	_apply()


func _targets(m: VehicleModel) -> Array:
	var f := Vector3(m.forward().x, 0.0, m.forward().y)
	var car := Vector3(m.pos.x, 0.0, m.pos.y)
	var v := m.total_speed()
	match mode:
		1:
			return [car + f * 1.15 + Vector3(0, 1.14, 0), car + f * 14.0 + Vector3(0, 1.0, 0), 68.0 + minf(v * 0.32, 12.0)]
		2:
			return [car - f * (10.5 + v * 0.06) + Vector3(0, 5.4, 0), car + f * 5.0 + Vector3(0, 1.0, 0), 58.0 + minf(v * 0.3, 10.0)]
		_:
			return [car - f * (6.9 + v * 0.06) + Vector3(0, 2.75 + v * 0.02, 0), car + f * 7.0 + Vector3(0, 1.1, 0), 62.0 + minf(v * 0.55, 14.0)]


func follow(dt: float, m: VehicleModel) -> void:
	var t := _targets(m)
	if not _inited:
		snap(m)
	var k_pos := 1.0 - exp(-dt * (18.0 if mode == 1 else 6.0))
	var k_look := 1.0 - exp(-dt * (18.0 if mode == 1 else 8.0))
	_pos = _pos.lerp(t[0], k_pos)
	_look = _look.lerp(t[1], k_look)
	_fov = lerpf(_fov, t[2], 1.0 - exp(-dt * 3.0))
	_apply()


func _apply() -> void:
	global_position = _pos
	look_at(_look, Vector3.UP)
	fov = _fov


func next_mode() -> void:
	mode = (mode + 1) % 3
	_inited = false
