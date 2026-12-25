class_name CourseBuilder
extends Node3D
## 程序化考场：天空/光照/地面、道路、标线、人行道、楼群、行道树、路灯、站牌、公交站、学校、
## 信号灯、围挡。全部由代码生成，无外部素材。

var _lamps: Array = []          # [{mi, mat, color, axis}]
var _env: Environment
var _sun: DirectionalLight3D
var _sky_mat: ProceduralSkyMaterial
var _rng := RandomNumberGenerator.new()
var _blocked: Array = []

const ROAD_Y := 0.02
const MARK_Y := 0.035
const WALK_Y := 0.16


func build() -> void:
	_rng.seed = 20261225
	_prepare_blocked()
	_build_env()
	_build_ground()
	_build_roads()
	_build_markings_extra()
	_build_props()
	_build_buildings()
	_build_greenery()
	_build_traffic_lights()


## 夜间/黄昏过渡（灯光模拟时调用）：0 = 白天，1 = 夜晚
func set_night(f: float) -> void:
	if _sun != null:
		_sun.light_energy = lerpf(1.55, 0.08, f)
		_sun.light_color = Color("ffe8c8").lerp(Color("9fb3d9"), f)
	if _env != null:
		_env.ambient_light_energy = lerpf(0.9, 0.22, f)
		_env.fog_light_color = Color("e6d5bd").lerp(Color("1b2233"), f)
	if _sky_mat != null:
		_sky_mat.sky_top_color = Color("4f86c0").lerp(Color("0b1220"), f)
		_sky_mat.sky_horizon_color = Color("f0d3ad").lerp(Color("1a2233"), f)
		_sky_mat.ground_horizon_color = Color("d8c8ae").lerp(Color("11151c"), f)
		_sky_mat.ground_bottom_color = Color("6e6654").lerp(Color("0a0c10"), f)


func update(clock: float) -> void:
	var ns := CourseData.light_state("ns", clock)
	var ew := CourseData.light_state("ew", clock)
	for lp in _lamps:
		var on: bool = (ns if lp.axis == "ns" else ew) == lp.color
		var mat: StandardMaterial3D = lp.mat
		var col: Color = lp.col
		if on:
			mat.albedo_color = col
			mat.emission_enabled = true
			mat.emission = col
			mat.emission_energy_multiplier = 4.5
		else:
			mat.albedo_color = col.darkened(0.78)
			mat.emission_enabled = false


# ══════════════════════════════════════════════════════════════════
#  环境
# ══════════════════════════════════════════════════════════════════
func _build_env() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sky_top_color = Color("4f86c0")
	_sky_mat.sky_horizon_color = Color("f0d3ad")
	_sky_mat.ground_horizon_color = Color("d8c8ae")
	_sky_mat.ground_bottom_color = Color("6e6654")
	_sky_mat.sun_angle_max = 14.0
	_sky_mat.sun_curve = 0.08
	sky.sky_material = _sky_mat
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.78
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 0.96
	_env.tonemap_white = 1.4
	_env.fog_enabled = true
	_env.fog_light_color = Color("e6d5bd")
	_env.fog_density = 0.00085
	_env.fog_sky_affect = 0.12
	_env.glow_enabled = true
	_env.glow_intensity = 0.22
	_env.glow_bloom = 0.04
	_env.glow_hdr_threshold = 1.15
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = _env
	add_child(we)

	_sun = DirectionalLight3D.new()
	_sun.name = "Sun"
	_sun.rotation_degrees = Vector3(-46.0, -38.0, 0.0)
	_sun.light_color = Color("ffe8c8")
	_sun.light_energy = 1.45
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 190.0
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_blend_splits = true
	_sun.light_angular_distance = 0.7
	add_child(_sun)


func _build_ground() -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 col_a : source_color = vec3(0.45, 0.53, 0.35);
uniform vec3 col_b : source_color = vec3(0.62, 0.58, 0.42);
varying vec3 wp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n = vnoise(wp.xz * 0.045) * 0.62 + vnoise(wp.xz * 0.33) * 0.38;
	ALBEDO = mix(col_a, col_b, smoothstep(0.34, 0.72, n));
	ROUGHNESS = 1.0;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	var plane := PlaneMesh.new()
	plane.size = Vector2(4200.0, 4200.0)
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = plane
	mi.material_override = sm
	mi.position = Vector3(0.0, -0.03, -380.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ══════════════════════════════════════════════════════════════════
#  道路 / 标线 / 人行道
# ══════════════════════════════════════════════════════════════════
func _junction_trims(idx: int) -> Array:
	var out: Array = []
	var L := CourseData.road_length(idx)
	for j in CourseData.JUNCTIONS:
		var r: Rect2 = j.rect
		var c0 := CourseData.to_local(idx, r.position)
		var c1 := CourseData.to_local(idx, r.end)
		var smin := minf(c0.x, c1.x)
		var smax := maxf(c0.x, c1.x)
		var lmin := minf(c0.y, c1.y)
		var lmax := maxf(c0.y, c1.y)
		if lmax <= -CourseData.ROAD_HALF - 0.1 or lmin >= CourseData.ROAD_HALF + 0.1:
			continue
		out.append(Vector2(maxf(smin, 0.0), minf(smax, L)))
	return out


func _free_intervals(idx: int) -> Array:
	var L := CourseData.road_length(idx)
	var out: Array = [Vector2(0.0, L)]
	for tr in _junction_trims(idx):
		var next: Array = []
		for iv in out:
			var a: float = iv.x
			var b: float = iv.y
			if float(tr.y) <= a or float(tr.x) >= b:
				next.append(iv)
				continue
			if float(tr.x) > a:
				next.append(Vector2(a, float(tr.x)))
			if float(tr.y) < b:
				next.append(Vector2(float(tr.y), b))
		out = next
	return out


func _build_roads() -> void:
	var asphalt := MeshBuf.new()
	var walk := MeshBuf.new()
	var white := MeshBuf.new()
	var yellow := MeshBuf.new()

	for idx in CourseData.ROADS.size():
		var len_s := CourseData.road_length(idx)
		asphalt.add_strip(CourseData.to_world(idx, 0.0, 0.0), CourseData.to_world(idx, len_s, 0.0), CourseData.ROAD_HALF, ROAD_Y)
		for iv in _free_intervals(idx):
			_sidewalk(idx, walk, float(iv.x), float(iv.y))
			_road_paint(idx, white, yellow, float(iv.x), float(iv.y))

	# 起点停车带
	asphalt.add_flat(CourseData.PARKING_BAY.position.x, CourseData.PARKING_BAY.position.y,
		CourseData.PARKING_BAY.end.x, CourseData.PARKING_BAY.end.y, ROAD_Y + 0.004)

	asphalt.commit(self, "Asphalt", MatUtil.flat(Color("34353a"), 0.95))
	walk.commit(self, "Sidewalk", MatUtil.flat(Color("9a9388"), 0.92))
	white.commit(self, "MarkingsWhite", MatUtil.flat(Color("efe9dc"), 0.8))
	yellow.commit(self, "MarkingsYellow", MatUtil.flat(Color("d9a03c"), 0.8))


func _sidewalk(idx: int, buf: MeshBuf, s0: float, s1: float) -> void:
	if s1 - s0 < 0.5:
		return
	var hw := CourseData.SIDEWALK_W * 0.5
	for side in [1.0, -1.0]:
		var la: float = side * CourseData.ROAD_HALF
		var lb: float = side * (CourseData.ROAD_HALF + CourseData.SIDEWALK_W)
		var lc: float = (la + lb) * 0.5
		# 起点停车带处不铺人行道
		var segs: Array = [[s0, s1]]
		if idx == 0 and side > 0.0:
			segs = []
			var gap0 := 2.0
			var gap1 := 70.0
			if s0 < gap0:
				segs.append([s0, minf(s1, gap0)])
			if s1 > gap1:
				segs.append([maxf(s0, gap1), s1])
		for sg in segs:
			var a: float = sg[0]
			var b: float = sg[1]
			if b - a < 0.5:
				continue
			buf.add_strip(CourseData.to_world(idx, a, lc), CourseData.to_world(idx, b, lc), hw, WALK_Y)
			# 路缘侧面（朝向路面）
			buf.add_vwall(CourseData.to_world(idx, a, la), CourseData.to_world(idx, b, la), 0.0, WALK_Y, CourseData.to_world(idx, (a + b) * 0.5, 0.0))


func _road_paint(idx: int, white: MeshBuf, yellow: MeshBuf, s0: float, s1: float) -> void:
	if s1 - s0 < 1.0:
		return
	# 双黄中心线（东大街掉头开口处断开）
	if idx == 0:
		var g0 := 80.0 - CourseData.UTURN_OPENING.y   # z=-744 → s=824
		var g1 := 80.0 - CourseData.UTURN_OPENING.x   # z=-790 → s=870
		var segs: Array = []
		if s0 < g0:
			segs.append([s0, minf(s1, g0)])
		if s1 > g1:
			segs.append([maxf(s0, g1), s1])
		for sg in segs:
			var a: float = sg[0]
			var b: float = sg[1]
			if b - a > 0.5:
				for off in [0.13, -0.13]:
					yellow.add_strip(CourseData.to_world(idx, a, off), CourseData.to_world(idx, b, off), 0.075, MARK_Y)
	else:
		for off in [0.13, -0.13]:
			yellow.add_strip(CourseData.to_world(idx, s0 + 0.2, off), CourseData.to_world(idx, s1 - 0.2, off), 0.075, MARK_Y)

	# 车道分界虚线（4m 线 / 6m 空）
	var s := s0 + 1.0
	while s + 4.0 <= s1:
		for off in [3.5, -3.5]:
			white.add_strip(CourseData.to_world(idx, s, off), CourseData.to_world(idx, s + 4.0, off), 0.065, MARK_Y)
		s += 10.0
	# 路边缘实线
	for off in [6.72, -6.72]:
		white.add_strip(CourseData.to_world(idx, s0 + 0.4, off), CourseData.to_world(idx, s1 - 0.4, off), 0.08, MARK_Y)


func _zebra(buf: MeshBuf, idx: int, sc: float, band: float, l0: float, l1: float) -> void:
	var l := l0 + 0.225
	while l + 0.225 <= l1 + 0.01:
		buf.add_strip(CourseData.to_world(idx, sc - band * 0.5, l), CourseData.to_world(idx, sc + band * 0.5, l), 0.225, MARK_Y + 0.004)
		l += 0.9


func _stopline(buf: MeshBuf, idx: int, s: float, l0: float, l1: float) -> void:
	buf.add_strip(CourseData.to_world(idx, s, l0), CourseData.to_world(idx, s, l1), 0.2, MARK_Y + 0.004)


func _outline_rect(buf: MeshBuf, x0: float, z0: float, x1: float, z1: float, hw: float = 0.06) -> void:
	buf.add_strip(Vector2(x0, z0), Vector2(x1, z0), hw, MARK_Y + 0.005)
	buf.add_strip(Vector2(x0, z1), Vector2(x1, z1), hw, MARK_Y + 0.005)
	buf.add_strip(Vector2(x0, z0), Vector2(x0, z1), hw, MARK_Y + 0.005)
	buf.add_strip(Vector2(x1, z0), Vector2(x1, z1), hw, MARK_Y + 0.005)


func _arrow_straight(buf: MeshBuf, idx: int, s: float, l: float) -> void:
	# 指向 s 增大方向
	var tail := CourseData.to_world(idx, s, l)
	var head := CourseData.to_world(idx, s + 2.2, l)
	buf.add_strip(tail, head, 0.09, MARK_Y + 0.004)
	buf.add_strip(head, CourseData.to_world(idx, s + 1.65, l + 0.38), 0.08, MARK_Y + 0.004)
	buf.add_strip(head, CourseData.to_world(idx, s + 1.65, l - 0.38), 0.08, MARK_Y + 0.004)


func _build_markings_extra() -> void:
	var white := MeshBuf.new()
	# ── 路口 A 斑马线 + 停止线 ──
	_zebra(white, 0, 376.2, 6.0, 0.5, 7.0)          # 北行
	_zebra(white, 0, 383.8, 6.0, -7.0, -0.5)        # 南行
	_zebra(white, 1, 255.9, 5.8, 0.5, 7.0)          # 东行（西进口）
	_zebra(white, 1, 264.1, 5.8, -7.0, -0.5)        # 西行（东进口）
	_stopline(white, 0, 371.0, 0.3, 7.0)
	_stopline(white, 0, 390.0, -7.0, -0.3)
	_stopline(white, 1, 250.0, 0.3, 7.0)
	_stopline(white, 1, 270.0, -7.0, -0.3)
	# ── 路口 B 斑马线 + 停止线 ──
	_zebra(white, 1, 416.0, 5.6, 0.5, 7.0)
	_zebra(white, 2, 3.5, 6.0, -7.0, -0.5)
	_stopline(white, 1, 410.0, 0.3, 7.0)
	_stopline(white, 2, 9.5, -7.0, -0.3)
	# ── 人行横道（考试项目）与学校区域前斑马线 ──
	_zebra(white, 0, 722.0, 6.0, -6.6, 6.6)
	_zebra(white, 0, 691.5, 5.0, -6.6, 6.6)
	# ── 导向箭头 ──
	_arrow_straight(white, 0, 342.0, 1.75)
	_arrow_straight(white, 0, 339.0, 5.25)
	_arrow_straight(white, 0, 342.0, 5.25)
	_arrow_straight(white, 1, 340.0, 5.25)
	# ── 起点停车位 + 终点靠边停车位 ──
	_outline_rect(white, 7.25, 14.0, 9.85, 70.0, 0.05)
	_outline_rect(white, 153.8, -216.0, 155.9, -178.0, 0.07)
	white.commit(self, "MarkingsExtra", MatUtil.flat(Color("efe9dc"), 0.8))


# ══════════════════════════════════════════════════════════════════
#  道具：站牌、公交站、学校、围挡、起点/终点
# ══════════════════════════════════════════════════════════════════
func _label3d(parent: Node3D, text: String, pos: Vector3, yaw: float, height_m: float, color: Color, use_serif: bool = true) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UiTheme.serif() if use_serif else UiTheme.sans()
	l.font_size = 64
	l.pixel_size = height_m / 64.0
	l.modulate = color
	l.shaded = false
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	l.position = pos
	l.rotation.y = yaw
	parent.add_child(l)
	return l


## 立杆标牌：牌面法线方向 = yaw（Label3D 的 +Z 朝向）
func _sign(parent: Node3D, poles: MeshBuf, boards: MeshBuf, x: float, z: float, yaw: float, text: String, _board_col: Color, text_col: Color, w: float = 1.5, h: float = 0.6, pole_h: float = 2.8, text_h: float = 0.36) -> void:
	poles.add_box(Vector3(x - 0.06, 0.0, z - 0.06), Vector3(x + 0.06, pole_h, z + 0.06))
	var dir := Vector3(sin(yaw), 0.0, cos(yaw))
	var fwd := Vector2(dir.x, dir.z)
	var right := Vector2(fwd.y, -fwd.x)
	var c := Vector2(x, z) + fwd * 0.10
	var c0 := c - right * (w * 0.5)
	var c1 := c + right * (w * 0.5)
	var yb := pole_h - h * 0.5 - 0.02
	boards.add_box(Vector3(minf(c0.x, c1.x) - 0.04, yb - h * 0.5, minf(c0.y, c1.y) - 0.04),
		Vector3(maxf(c0.x, c1.x) + 0.04, yb + h * 0.5, maxf(c0.y, c1.y) + 0.04))
	_label3d(parent, text, Vector3(c.x, yb, c.y) + dir * 0.09, yaw, text_h, text_col)


func _colored_buf_commit(buf: MeshBuf, mesh_name: String, col: Color) -> void:
	buf.commit(self, mesh_name, MatUtil.flat(col, 0.8))


func _build_props() -> void:
	var poles := MeshBuf.new()
	var boards_blue := MeshBuf.new()
	var boards_yellow := MeshBuf.new()
	var boards_red := MeshBuf.new()
	var metal := MeshBuf.new()
	var roof := MeshBuf.new()
	var glass := MeshBuf.new()
	var white := MeshBuf.new()
	var red := MeshBuf.new()

	# ── 起点：候考亭 + 标牌 ──
	_sign(self, poles, boards_red, 9.2, 67.0, 0.0, "科目三考场 · 起点", UiTheme.CINNABAR, UiTheme.PAPER, 2.6, 0.72, 3.1, 0.34)
	metal.add_box(Vector3(9.7, WALK_Y, 78.0), Vector3(11.9, 2.75, 80.4))
	roof.add_box(Vector3(9.5, 2.75, 77.8), Vector3(12.1, 2.95, 80.6))
	glass.add_box(Vector3(9.66, 1.1, 78.6), Vector3(9.72, 2.3, 80.0))
	_label3d(self, "候考亭", Vector3(9.64, 2.45, 79.2), -PI * 0.5, 0.3, Color("4a4238"))

	# ── 公共汽车站（东侧 l>0，z ∈ [-586,-562]）──
	_sign(self, poles, boards_blue, 7.92, -560.5, 0.0, "公交站", Color("2f5d8a"), Color("f2ebdf"), 0.9, 0.55, 2.7, 0.34)
	# 候车亭：顶棚 + 立柱 + 背板 + 长凳
	roof.add_box(Vector3(7.5, 2.55, -586.0), Vector3(9.5, 2.68, -564.0))
	glass.add_box(Vector3(9.36, 0.5, -586.0), Vector3(9.46, 2.4, -564.0))
	for pz in [-585.0, -575.0, -565.0]:
		metal.add_box(Vector3(7.6, WALK_Y, pz - 0.06), Vector3(7.72, 2.5, pz + 0.06))
		metal.add_box(Vector3(9.3, WALK_Y, pz - 0.06), Vector3(9.42, 2.5, pz + 0.06))
	metal.add_box(Vector3(8.45, 0.42, -583.5), Vector3(8.95, 0.5, -567.5))
	metal.add_box(Vector3(8.5, WALK_Y, -583.0), Vector3(8.6, 0.42, -583.0 + 0.12))
	metal.add_box(Vector3(8.5, WALK_Y, -568.0), Vector3(8.6, 0.42, -568.0 + 0.12))
	# 站台地面
	glass.add_box(Vector3(7.1, WALK_Y, -585.5), Vector3(9.5, WALK_Y + 0.03, -564.5))

	# ── 学校区域（东侧，z ∈ [-630,-604]）──
	_sign(self, poles, boards_yellow, 7.95, -602.5, 0.0, "学校区域 · 减速慢行", Color("e0b33a"), Color("2a2110"), 2.2, 0.56, 2.9, 0.3)
	# 围墙
	for wz in range(-630, -604, 2):
		metal.add_box(Vector3(9.4, WALK_Y, float(wz) - 0.14), Vector3(9.62, 1.9, float(wz) + 0.14))
	metal.add_box(Vector3(9.42, 0.9, -630.0), Vector3(9.6, 1.1, -604.0))
	# 校园大门 + 教学楼
	metal.add_box(Vector3(9.4, WALK_Y, -618.0), Vector3(9.8, 2.6, -617.6))
	metal.add_box(Vector3(9.4, WALK_Y, -613.4), Vector3(9.8, 2.6, -613.0))
	roof.add_box(Vector3(9.2, 2.6, -618.6), Vector3(10.4, 2.82, -612.4))
	_label3d(self, "实验小学", Vector3(9.2, 2.2, -615.5), -PI * 0.5, 0.32, Color("7a2a1c"))
	metal.add_box(Vector3(19.0, 0.0, -652.0), Vector3(34.0, 14.5, -604.0))
	roof.add_box(Vector3(18.6, 14.5, -652.4), Vector3(34.4, 15.1, -603.6))
	for fy in [3.4, 6.4, 9.4]:
		glass.add_box(Vector3(18.92, fy, -650.0), Vector3(19.02, fy + 1.1, -606.0))
	_label3d(self, "立德楼", Vector3(18.9, 12.6, -628.0), -PI * 0.5, 1.4, Color("3a3128"))

	# ── 人行横道标牌 ──
	_sign(self, poles, boards_blue, 7.95, -636.0, 0.0, "人行横道", Color("2f5d8a"), Color("f2ebdf"), 1.1, 0.5, 2.7, 0.32)

	# ── 掉头标牌（开口两侧）──
	_sign(self, poles, boards_blue, 7.95, -742.0, 0.0, "掉头", Color("2f5d8a"), Color("f2ebdf"), 0.8, 0.5, 2.8, 0.34)
	_sign(self, poles, boards_blue, -7.95, -742.0, PI, "掉头", Color("2f5d8a"), Color("f2ebdf"), 0.8, 0.5, 2.8, 0.34)

	# ── 终点 / 靠边停车（东远路西侧 x=152.2）──
	_sign(self, poles, boards_red, 152.4, -180.0, PI, "终点 · 靠边停车", UiTheme.CINNABAR, UiTheme.PAPER, 2.4, 0.66, 3.0, 0.32)

	# ── 围挡（四个尽头）──
	_fence_barrier(white, red, -7.0, 7.0, 80.2, PI, "道路封闭 · 禁止通行")
	_fence_barrier(white, red, -7.0, 7.0, -860.2, 0.0, "道路封闭 · 禁止通行")
	_fence_barrier(white, red, -7.0, 7.0, -300.0, PI * 0.5, "道路封闭 · 禁止通行", Vector2(-260.2, 0.0))
	_fence_barrier(white, red, -7.0, 7.0, -40.0, PI, "道路封闭 · 禁止通行", Vector2(0.0, 0.0), Vector2(160.0, 0.0))

	poles.commit(self, "PropPoles", MatUtil.flat(Color("5b5a58"), 0.6, 0.3))
	boards_blue.commit(self, "SignsBlue", MatUtil.flat(Color(0.18, 0.36, 0.54), 0.7))
	boards_yellow.commit(self, "SignsYellow", MatUtil.flat(Color(0.88, 0.7, 0.23), 0.7))
	boards_red.commit(self, "SignsRed", MatUtil.flat(UiTheme.CINNABAR, 0.7))
	metal.commit(self, "PropMetal", MatUtil.flat(Color("6e6a64"), 0.75, 0.2))
	roof.commit(self, "PropRoof", MatUtil.flat(Color("4d5a66"), 0.7))
	glass.commit(self, "PropGlass", MatUtil.glass(Color(0.32, 0.42, 0.5, 0.62)))
	white.commit(self, "BarrierWhite", MatUtil.flat(Color("e8e2d6"), 0.8))
	red.commit(self, "BarrierRed", MatUtil.flat(UiTheme.CINNABAR, 0.8))


## 围挡：按位置自动判断朝向
func _fence_barrier(bw: MeshBuf, br: MeshBuf, _x0: float, _x1: float, cz: float, yaw: float, text: String, origin: Vector2 = Vector2.ZERO, _along_x: Variant = null) -> void:
	var a2 := Vector2(-7.0, cz)
	var b2 := Vector2(7.0, cz)
	if absf(cz + 300.0) < 1.0 and origin != Vector2.ZERO:
		# 南街西尽头：沿 z 方向
		a2 = Vector2(-260.2, -307.0)
		b2 = Vector2(-260.2, -293.0)
	elif origin == Vector2(160.0, 0.0):
		# 东远路南端：沿 x 方向
		a2 = Vector2(153.0, -39.8)
		b2 = Vector2(167.0, -39.8)
	var dir := (b2 - a2).normalized()
	var total := (b2 - a2).length()
	var seg := 1.0
	var i := 0
	while i * seg < total:
		var s0 := float(i) * seg
		var s1 := minf(s0 + seg, total)
		var p0 := a2 + dir * s0
		var p1 := a2 + dir * s1
		var tgt := bw if i % 2 == 0 else br
		var perp := Vector2(-dir.y, dir.x) * 0.22
		tgt.add_box(
			Vector3(minf(p0.x - perp.x, p1.x - perp.x), 0.0, minf(p0.y - perp.y, p1.y - perp.y)),
			Vector3(maxf(p0.x + perp.x, p1.x + perp.x), 1.05, maxf(p0.y + perp.y, p1.y + perp.y)))
		i += 1
	var mid := (a2 + b2) * 0.5
	var fdir := Vector2(-sin(yaw), -cos(yaw))
	_label3d(self, text, Vector3(mid.x + fdir.x * 0.3, 1.62, mid.y + fdir.y * 0.3), yaw, 0.42, Color("f2ebdf"))


# ══════════════════════════════════════════════════════════════════
#  楼群
# ══════════════════════════════════════════════════════════════════
func _rect_blocked(r: Rect2) -> bool:
	for b in _blocked:
		if (b as Rect2).intersects(r):
			return true
	return false


func _prepare_blocked() -> void:
	_blocked = []
	for idx in CourseData.ROADS.size():
		var a := (CourseData.ROADS[idx].a as Vector2)
		var b := (CourseData.ROADS[idx].b as Vector2)
		var pad := CourseData.ROAD_HALF + CourseData.SIDEWALK_W + 2.0
		var r := Rect2(Vector2(minf(a.x, b.x) - pad, minf(a.y, b.y) - pad), Vector2(absf(b.x - a.x) + pad * 2.0, absf(b.y - a.y) + pad * 2.0))
		_blocked.append(r)
	for j in CourseData.JUNCTIONS:
		var jr: Rect2 = j.rect
		_blocked.append(jr.grow(16.0))
	var bay := CourseData.PARKING_BAY
	_blocked.append(Rect2(bay.position.x - 3.0, bay.position.y - 26.0, bay.size.x + 9.0, bay.size.y + 34.0))
	# 公交站、学校、终点附近留空
	_blocked.append(Rect2(7.0, -604.0, 18.0, 46.0))     # 公交站 + 学校围墙
	_blocked.append(Rect2(150.0, -260.0, 12.0, 80.0))   # 终点靠边停车（西侧）
	_blocked.append(Rect2(14.0, -662.0, 26.0, 62.0))     # 学校教学楼

const BUILDING_COLORS := [
	Color("c9a97e"), Color("b98f6a"), Color("a8927a"), Color("d6c2a0"), Color("9c8a72"),
	Color("c2a184"), Color("b09a7c"), Color("a29280"), Color("cbb594"), Color("8f7f6c"),
]


func _build_buildings() -> void:
	var bodies: Array = []
	var bands: Array = []
	var roofs: Array = []
	for idx in CourseData.ROADS.size():
		var len_s := CourseData.road_length(idx)
		for side in [1.0, -1.0]:
			var s := 8.0 + _rng.randf_range(0.0, 6.0)
			while s < len_s - 12.0:
				var w := _rng.randf_range(11.0, 22.0)
				var d := _rng.randf_range(10.0, 17.0)
				var h := _rng.randf_range(7.0, 22.0)
				if _rng.randf() < 0.22:
					h = _rng.randf_range(24.0, 40.0)
				var gap := _rng.randf_range(3.0, 7.5)
				var lc: float = side * (CourseData.ROAD_HALF + CourseData.SIDEWALK_W + 2.4 + d * 0.5)
				var p0 := CourseData.to_world(idx, s, lc - d * 0.5)
				var p1 := CourseData.to_world(idx, s + w, lc + d * 0.5)
				var rect := Rect2(Vector2(minf(p0.x, p1.x), minf(p0.y, p1.y)), Vector2(absf(p1.x - p0.x), absf(p1.y - p0.y)))
				if _rect_blocked(rect):
					s += w * 0.55 + gap
					continue
				var col: Color = BUILDING_COLORS[_rng.randi_range(0, BUILDING_COLORS.size() - 1)]
				col = col.lightened(_rng.randf_range(-0.04, 0.05))
				var cx := (rect.position.x + rect.end.x) * 0.5
				var cz := (rect.position.y + rect.end.y) * 0.5
				var sx := rect.size.x
				var sz := rect.size.y
				bodies.append({"xf": Transform3D(Basis.from_scale(Vector3(sx, h, sz)), Vector3(cx, h * 0.5, cz)), "col": col})
				roofs.append({"xf": Transform3D(Basis.from_scale(Vector3(sx + 0.7, 0.6, sz + 0.7)), Vector3(cx, h + 0.3, cz)), "col": col.darkened(0.5)})
				# 底层商铺带
				bands.append({"xf": Transform3D(Basis.from_scale(Vector3(sx + 0.16, 2.9, sz + 0.16)), Vector3(cx, 1.55, cz)), "col": Color("2e2d33").lerp(col, 0.12)})
				# 楼层窗带
				var fy := 4.4
				while fy + 1.3 < h - 1.0:
					bands.append({"xf": Transform3D(Basis.from_scale(Vector3(sx + 0.1, 1.25, sz + 0.1)), Vector3(cx, fy + 0.6, cz)), "col": Color("2f3b48").lerp(col, 0.10)})
					fy += 3.5
				# 屋顶设备
				if h > 12.0 and _rng.randf() < 0.6:
					roofs.append({"xf": Transform3D(Basis.from_scale(Vector3(sx * 0.32, 1.6, sz * 0.32)), Vector3(cx + sx * 0.12, h + 1.4, cz - sz * 0.1)), "col": col.darkened(0.5)})
				s += w + gap
	var box := BoxMesh.new()
	box.size = Vector3(1, 1, 1)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.86
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mm("Buildings", box, bodies, mat)
	var mat_b := StandardMaterial3D.new()
	mat_b.vertex_color_use_as_albedo = true
	mat_b.roughness = 0.35
	mat_b.metallic = 0.3
	mat_b.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mm("BuildingBands", box, bands, mat_b)
	_mm("BuildingRoofs", box, roofs, mat)


func _mm(node_name: String, mesh: Mesh, items: Array, mat: Material, cast_shadow: bool = true) -> void:
	if items.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = items.size()
	for i in items.size():
		mm.set_instance_transform(i, items[i].xf)
		mm.set_instance_color(i, items[i].col)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


# ══════════════════════════════════════════════════════════════════
#  行道树 + 路灯
# ══════════════════════════════════════════════════════════════════
func _build_greenery() -> void:
	var trunks: Array = []
	var crowns: Array = []
	var pole_items: Array = []
	var head_items: Array = []
	var greens := [Color("5c7a4a"), Color("6b8a52"), Color("4f6b45"), Color("7a8f55"), Color("64805a")]
	for idx in CourseData.ROADS.size():
		var len_s := CourseData.road_length(idx)
		var d := CourseData.road_dir(idx)
		var perp := Vector2(-d.y, d.x)
		var trims := _junction_trims(idx)
		# 树
		for side in [1.0, -1.0]:
			var s := 9.0
			while s < len_s - 6.0:
				s += 12.0 + _rng.randf_range(-1.5, 2.0)
				var skip := _rng.randf() < 0.12
				if not skip:
					for tr in trims:
						if s > float(tr.x) - 15.0 and s < float(tr.y) + 15.0:
							skip = true
				if idx == 0 and side > 0.0 and s < 78.0:
					skip = true
				if idx == 0 and side > 0.0 and s > 636.0 and s < 690.0:
					skip = true
				if idx == 0 and side > 0.0 and s > 706.0 and s < 760.0:
					skip = true
				if idx == 0 and side < 0.0 and s > 640.0 and s < 672.0:
					skip = true
				if idx == 2 and side < 0.0 and s > 30.0 and s < 130.0:
					skip = true
				if skip:
					continue
				var wp := CourseData.to_world(idx, s, side * (CourseData.ROAD_HALF + 1.55))
				var sc := _rng.randf_range(0.82, 1.22)
				trunks.append({"xf": Transform3D(Basis.from_scale(Vector3(sc, sc, sc)), Vector3(wp.x, WALK_Y, wp.y)), "col": Color("5a4636")})
				var ccol: Color = greens[_rng.randi_range(0, greens.size() - 1)]
				crowns.append({"xf": Transform3D(Basis.from_scale(Vector3(2.2 * sc, 2.0 * sc, 2.2 * sc)), Vector3(wp.x, WALK_Y + 3.5 * sc, wp.y)), "col": ccol})
			# 路灯（与树错开）
			s = 6.0
			while s < len_s - 6.0:
				s += 34.0
				var skip2 := false
				for tr in trims:
					if s > float(tr.x) - 8.0 and s < float(tr.y) + 8.0:
						skip2 = true
				if idx == 0 and side > 0.0 and s < 80.0:
					skip2 = true
				if idx == 0 and side > 0.0 and s > 640.0 and s < 680.0:
					skip2 = true
				if skip2:
					continue
				var lpos: float = side * (CourseData.ROAD_HALF + 0.85)
				var wp2 := CourseData.to_world(idx, s, lpos)
				var arm_dir: Vector2 = -perp * side
				var yaw := atan2(arm_dir.y, -arm_dir.x)
				pole_items.append({"xf": Transform3D(Basis(Vector3.UP, yaw), Vector3(wp2.x, WALK_Y, wp2.y)), "col": Color("4c4a48")})
				head_items.append({"xf": Transform3D(Basis(Vector3.UP, yaw), Vector3(wp2.x, WALK_Y, wp2.y)), "col": Color("f4e2b8")})
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.12
	trunk_mesh.bottom_radius = 0.19
	trunk_mesh.height = 2.6
	trunk_mesh.radial_segments = 6
	trunk_mesh.rings = 1
	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = 1.0
	crown_mesh.height = 1.9
	crown_mesh.radial_segments = 8
	crown_mesh.rings = 4
	var mat_t := StandardMaterial3D.new()
	mat_t.vertex_color_use_as_albedo = true
	mat_t.roughness = 0.95
	_mm("TreeTrunks", trunk_mesh, trunks, mat_t)
	var mat_c := StandardMaterial3D.new()
	mat_c.vertex_color_use_as_albedo = true
	mat_c.roughness = 0.92
	_mm("TreeCrowns", crown_mesh, crowns, mat_c)

	# 路灯网格
	var pb := MeshBuf.new()
	pb.add_box(Vector3(-0.07, 0.0, -0.07), Vector3(0.07, 6.6, 0.07))
	pb.add_box(Vector3(-1.95, 6.46, -0.055), Vector3(0.0, 6.58, 0.055))
	var pole_mesh := pb.make_mesh()
	var hb := MeshBuf.new()
	hb.add_box(Vector3(-2.35, 6.36, -0.16), Vector3(-1.72, 6.47, 0.16))
	var head_mesh := hb.make_mesh()
	var mat_pole := StandardMaterial3D.new()
	mat_pole.vertex_color_use_as_albedo = true
	mat_pole.roughness = 0.6
	mat_pole.metallic = 0.3
	_mm("LampPoles", pole_mesh, pole_items, mat_pole)
	var mat_head := StandardMaterial3D.new()
	mat_head.vertex_color_use_as_albedo = true
	mat_head.emission_enabled = true
	mat_head.emission = Color("ffe6b0")
	mat_head.emission_energy_multiplier = 0.6
	_mm("LampHeads", head_mesh, head_items, mat_head, false)


# ══════════════════════════════════════════════════════════════════
#  信号灯
# ══════════════════════════════════════════════════════════════════
func _build_traffic_lights() -> void:
	var metal := MeshBuf.new()
	var heads := [
		{"pole": Vector2(7.9, -308.6), "arm": [[Vector2(7.9, -308.6), Vector2(3.0, -308.6)]], "lamp": Vector2(3.0, -308.6), "yaw": PI, "axis": "ns"},
		{"pole": Vector2(-7.9, -291.4), "arm": [[Vector2(-7.9, -291.4), Vector2(-3.0, -291.4)]], "lamp": Vector2(-3.0, -291.4), "yaw": 0.0, "axis": "ns"},
		{"pole": Vector2(152.0, -290.6), "arm": [[Vector2(152.0, -290.6), Vector2(152.0, -296.2)], [Vector2(152.0, -296.2), Vector2(154.6, -296.2)]], "lamp": Vector2(154.6, -296.2), "yaw": PI * 0.5, "axis": "ew"},
	]
	var lamp_h := 6.15
	for hd in heads:
		var pole: Vector2 = hd.pole
		metal.add_box(Vector3(pole.x - 0.09, 0.0, pole.y - 0.09), Vector3(pole.x + 0.09, lamp_h + 0.25, pole.y + 0.09))
		for seg in hd.arm:
			var a: Vector2 = seg[0]
			var b: Vector2 = seg[1]
			metal.add_box(Vector3(minf(a.x, b.x) - 0.07, lamp_h - 0.07, minf(a.y, b.y) - 0.07),
				Vector3(maxf(a.x, b.x) + 0.07, lamp_h + 0.07, maxf(a.y, b.y) + 0.07))
		var lp: Vector2 = hd.lamp
		var yaw: float = hd.yaw
		var hx := 0.46
		var hz := 0.32
		if absf(sin(yaw)) > 0.5:
			hx = 0.32
			hz = 0.46
		metal.add_box(Vector3(lp.x - hx * 0.5, lamp_h - 0.68, lp.y - hz * 0.5), Vector3(lp.x + hx * 0.5, lamp_h + 0.68, lp.y + hz * 0.5))
		# 三个灯珠（朝向 yaw 方向的 -Z 面）
		var fdir := Vector2(-sin(yaw), -cos(yaw))
		var cols := [["red", Color(0.95, 0.26, 0.18), 0.44], ["yellow", Color(0.98, 0.76, 0.22), 0.0], ["green", Color(0.25, 0.86, 0.52), -0.44]]
		for cc in cols:
			var mat := StandardMaterial3D.new()
			mat.albedo_color = (cc[1] as Color).darkened(0.75)
			mat.roughness = 0.4
			var sph := SphereMesh.new()
			sph.radius = 0.15
			sph.height = 0.3
			sph.radial_segments = 12
			sph.rings = 6
			var mi := MeshInstance3D.new()
			mi.mesh = sph
			mi.material_override = mat
			mi.position = Vector3(lp.x + fdir.x * 0.18, lamp_h + float(cc[2]), lp.y + fdir.y * 0.18)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			_lamps.append({"mi": mi, "mat": mat, "color": cc[0], "axis": hd.axis, "col": cc[1]})
	metal.commit(self, "TrafficLightMetal", MatUtil.flat(Color("3a3d42"), 0.7, 0.3), true)
	update(0.0)
