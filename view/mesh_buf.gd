class_name MeshBuf
extends RefCounted
## 轻量网格累加器：把大量方块 / 平面 / 条带合并成一个 ArrayMesh，减少 draw call。

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _i := PackedInt32Array()


func is_empty() -> bool:
	return _i.is_empty()


func _quad(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, hint: Vector3) -> void:
	var n := (p1 - p0).cross(p2 - p0)
	if n.length_squared() < 1e-12:
		n = (p2 - p0).cross(p3 - p0)
	n = n.normalized()
	if n.dot(((p0 + p1 + p2 + p3) * 0.25) - hint) < 0.0:
		var t := p1
		p1 = p3
		p3 = t
		n = -n
	var base := _v.size()
	_v.append(p0)
	_v.append(p1)
	_v.append(p2)
	_v.append(p3)
	for _k in 4:
		_n.append(n)
	_i.append(base)
	_i.append(base + 1)
	_i.append(base + 2)
	_i.append(base)
	_i.append(base + 2)
	_i.append(base + 3)


## 水平矩形（法线朝上）
func add_flat(x0: float, z0: float, x1: float, z1: float, y: float) -> void:
	var ax := minf(x0, x1)
	var bx := maxf(x0, x1)
	var az := minf(z0, z1)
	var bz := maxf(z0, z1)
	_quad(Vector3(ax, y, az), Vector3(bx, y, az), Vector3(bx, y, bz), Vector3(ax, y, bz),
		Vector3((ax + bx) * 0.5, y - 1.0, (az + bz) * 0.5))


## 任意方向水平条带
func add_strip(a: Vector2, b: Vector2, half_w: float, y: float) -> void:
	if a.distance_squared_to(b) < 1e-8:
		return
	var d := (b - a).normalized()
	var p := Vector2(-d.y, d.x) * half_w
	var c0 := a - p
	var c1 := a + p
	var c2 := b + p
	var c3 := b - p
	var mid := (c0 + c1 + c2 + c3) * 0.25
	_quad(Vector3(c0.x, y, c0.y), Vector3(c1.x, y, c1.y), Vector3(c2.x, y, c2.y), Vector3(c3.x, y, c3.y),
		Vector3(mid.x, y - 1.0, mid.y))


func add_box(mn: Vector3, mx: Vector3) -> void:
	var c := (mn + mx) * 0.5
	_quad(Vector3(mn.x, mx.y, mn.z), Vector3(mx.x, mx.y, mn.z), Vector3(mx.x, mx.y, mx.z), Vector3(mn.x, mx.y, mx.z), c)
	_quad(Vector3(mn.x, mn.y, mn.z), Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mn.y, mx.z), Vector3(mn.x, mn.y, mx.z), c)
	_quad(Vector3(mn.x, mn.y, mn.z), Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mx.y, mn.z), Vector3(mn.x, mx.y, mn.z), c)
	_quad(Vector3(mn.x, mn.y, mx.z), Vector3(mx.x, mn.y, mx.z), Vector3(mx.x, mx.y, mx.z), Vector3(mn.x, mx.y, mx.z), c)
	_quad(Vector3(mn.x, mn.y, mn.z), Vector3(mn.x, mn.y, mx.z), Vector3(mn.x, mx.y, mx.z), Vector3(mn.x, mx.y, mn.z), c)
	_quad(Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mn.y, mx.z), Vector3(mx.x, mx.y, mx.z), Vector3(mx.x, mx.y, mn.z), c)


func add_box_c(center: Vector3, size: Vector3) -> void:
	add_box(center - size * 0.5, center + size * 0.5)


## 垂直墙面（a→b 为水平线段，y0..y1 为高度）；hint_pt 为法线应朝向的参考点（水平坐标）
func add_vwall(a: Vector2, b: Vector2, y0: float, y1: float, hint_pt: Vector2) -> void:
	var mid := (a + b) * 0.5
	_quad(Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y),
		Vector3(hint_pt.x, (y0 + y1) * 0.5, hint_pt.y))


func make_mesh() -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _v
	arr[Mesh.ARRAY_NORMAL] = _n
	arr[Mesh.ARRAY_INDEX] = _i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func commit(parent: Node3D, mesh_name: String, mat: Material, cast_shadow := false) -> MeshInstance3D:
	if _i.is_empty():
		return null
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	mi.mesh = make_mesh()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
