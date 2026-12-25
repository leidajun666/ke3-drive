class_name SkidMarks
extends Node3D
## 漂移胎痕：记录后轮接地点，用 ImmediateMesh 画成贴地深色带状四边形（环形缓冲）。
## 只在侧滑或拉手刹抱死时留痕；痕迹留在世界里，不随车移动。

const MAX_SEGS := 340
const Y := 0.046               # 略高于路面(0.02)与标线(0.04)，避免 z-fighting
const HALF_W := 0.13           # 胎痕半宽（轮胎宽约 0.26m）
const MIN_STEP := 0.10         # 相邻采样点最小间距（米）
const MAX_GAP := 3.2           # 一帧跨度过大（如高速/加速演示）时断开

var _im: ImmediateMesh
var _segs: Array = []          # [[l0, r0, l1, r1], ...] 世界坐标 Vector2
var _prev: Array = [null, null]  # 左后轮 / 右后轮上一采样点（道路平面坐标）
var _dirty := false


func _ready() -> void:
	_im = ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(0.02, 0.02, 0.022, 0.86)
	var mi := MeshInstance3D.new()
	mi.mesh = _im
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func clear() -> void:
	_segs.clear()
	_prev = [null, null]
	_dirty = true


## 每帧调用：active=false（菜单/暂停/静止展示）时不采样但保留已有痕迹
func update_marks(m: VehicleModel, active: bool) -> void:
	var vtot := m.total_speed()
	var slipping := active and ((absf(m.lat_v) > 0.65 and vtot > 2.2) or (m.handbrake and vtot > 1.8))
	for side in 2:
		var off: float = -0.80 if side == 0 else 0.80
		var c: Vector2 = m.pos + m.right() * off - m.forward() * 1.36
		if not slipping:
			_prev[side] = null
			continue
		var p = _prev[side]
		if p == null:
			_prev[side] = c
			continue
		var d: float = c.distance_to(p)
		if d < MIN_STEP:
			continue
		if d <= MAX_GAP:
			var dirv: Vector2 = (c - p) / d
			var nrm: Vector2 = Vector2(-dirv.y, dirv.x) * HALF_W
			_segs.append([p + nrm, p - nrm, c + nrm, c - nrm])
			if _segs.size() > MAX_SEGS:
				_segs.pop_front()
			_dirty = true
		_prev[side] = c
	if _dirty:
		_rebuild()


func _rebuild() -> void:
	_dirty = false
	_im.clear_surfaces()
	if _segs.is_empty():
		return
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in _segs:
		var a: Vector2 = q[0]
		var b: Vector2 = q[1]
		var c: Vector2 = q[2]
		var d: Vector2 = q[3]
		_im.surface_add_vertex(Vector3(a.x, Y, a.y))
		_im.surface_add_vertex(Vector3(b.x, Y, b.y))
		_im.surface_add_vertex(Vector3(c.x, Y, c.y))
		_im.surface_add_vertex(Vector3(b.x, Y, b.y))
		_im.surface_add_vertex(Vector3(d.x, Y, d.y))
		_im.surface_add_vertex(Vector3(c.x, Y, c.y))
	_im.surface_end()
