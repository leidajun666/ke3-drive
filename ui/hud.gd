class_name Hud
extends Control
## 游戏内 HUD：项目提示、语音播报横幅、分数/计时、扣分浮条、速度表、小地图、指引箭头、限速提示。

var _lbl_mode: Label
var _lbl_count: Label
var _lbl_item: Label
var _lbl_hint: Label
var _panel_right: PanelContainer
var _lbl_score: Label
var _lbl_time: Label
var _lbl_speed_max: Label
var _banner: PanelContainer
var _banner_lbl: Label
var _banner_t: float = 99.0
var _toast_box: VBoxContainer
var _toasts: Array = []
var _zone_chip: PanelContainer
var _zone_lbl: Label
var _warn_lbl: Label
var _speedo: Control
var _minimap: Control
var _guide: Control
var _guide_lbl: Label
var _drift_chip: PanelContainer
var _drift_lbl: Label
var _drift_on := false
var _drift_deg := 0.0
var _drift_cur := 0.0
var _drift_total := 0
var _exam: bool = true
var _dash_t := 0.0
var _next_item: Dictionary = {}
var _active_item: Dictionary = {}


class Speedo:
	extends Control
	var kmh := 0.0
	var gear := "N"
	var rpm := 0.0
	var sig_l := false
	var sig_r := false
	var hazard := false
	var handbrake := false
	var pos_light := false
	var low_beam := false
	var high_beam := false
	var engine_on := true
	var clock := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, 130.0)
		var r := 92.0
		var a0 := deg_to_rad(135.0)
		var a1 := deg_to_rad(405.0)
		var f_serif: Font = UiTheme.serif()
		var f_sans: Font = UiTheme.sans()
		# 底
		draw_circle(c, r + 22.0, Color(0.07, 0.06, 0.05, 0.74))
		draw_arc(c, r + 22.0, 0.0, TAU, 64, Color(1, 1, 1, 0.06), 1.2, true)
		# 刻度
		var k := 0
		while k <= 140:
			var t := float(k) / 140.0
			var ang := a0 + (a1 - a0) * t
			var dv := Vector2(cos(ang), sin(ang))
			var major := k % 20 == 0
			draw_line(c + dv * (r - (11.0 if major else 5.0)), c + dv * r, Color(0.95, 0.92, 0.86, 0.8 if major else 0.32), 2.0 if major else 1.2, true)
			if major:
				var tp := c + dv * (r - 23.0)
				draw_string(f_sans, tp + Vector2(-16, 5), str(k), HORIZONTAL_ALIGNMENT_CENTER, 32, 12, Color(0.73, 0.69, 0.62, 0.85))
			k += 10
		# 转速外环
		var tr := clampf(rpm / 6000.0, 0.0, 1.0)
		if tr > 0.01:
			var rc := UiTheme.HUD_JADE if rpm < 4200.0 else UiTheme.HUD_RED
			draw_arc(c, r + 9.0, a0, a0 + (a1 - a0) * tr, 48, rc, 4.0, true)
		# 速度弧
		var tv := clampf(kmh / 140.0, 0.0, 1.0)
		if tv > 0.004:
			var vc := UiTheme.CINNABAR if kmh < 51.0 else UiTheme.AMBER
			draw_arc(c, r - 3.0, a0, a0 + (a1 - a0) * tv, 48, vc, 4.5, true)
		# 指针
		var an := a0 + (a1 - a0) * tv
		var dn := Vector2(cos(an), sin(an))
		draw_line(c + dn * (r - 30.0), c + dn * (r - 2.0), UiTheme.HUD_TEXT, 3.0, true)
		# 数字
		var s := str(int(round(kmh)))
		draw_string(f_serif, c + Vector2(-80, 30), s, HORIZONTAL_ALIGNMENT_CENTER, 160, 54, UiTheme.HUD_TEXT)
		draw_string(f_sans, c + Vector2(-40, 50), "km/h", HORIZONTAL_ALIGNMENT_CENTER, 80, 13, UiTheme.HUD_SOFT)
		# 档位
		var gc := UiTheme.HUD_TEXT if engine_on else UiTheme.HUD_RED
		draw_string(f_serif, c + Vector2(-60, 82), gear, HORIZONTAL_ALIGNMENT_CENTER, 120, 22, gc)
		# 指示灯
		var blink := fmod(clock, 0.72) < 0.36
		var items := [
			["左", sig_l or hazard, true],
			["右", sig_r or hazard, true],
			["双闪", hazard, true],
			["手刹", handbrake, false],
			["示廓", pos_light, false],
			["近光", low_beam, false],
			["远光", high_beam, false],
		]
		var n := items.size()
		var step := size.x / float(n + 0.6)
		for i in n:
			var it = items[i]
			var lit: bool = bool(it[1]) and ((not bool(it[2])) or blink)
			var col := UiTheme.AMBER if lit else Color(0.55, 0.52, 0.47, 0.45)
			if it[0] == "手刹" and lit:
				col = UiTheme.HUD_RED
			draw_string(f_sans, Vector2(16.0 + step * i, size.y - 22.0), it[0], HORIZONTAL_ALIGNMENT_CENTER, step, 15, col)


class Minimap:
	extends Control
	const S := 0.335
	const OX := 272.0
	const OZ := 884.0
	var car_pos := Vector2.ZERO
	var car_yaw := 0.0
	var actors: Array = []
	var route_pts := PackedVector2Array()
	var ring_pos := Vector2(99999.0, 99999.0)
	var light_ns := "green"
	var light_ew := "green"

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _p(w: Vector2) -> Vector2:
		return Vector2((w.x + OX) * S, (w.y + OZ) * S)

	func _draw() -> void:
		# 底
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.55, 0.5, 0.42, 0.10))
		# 道路
		for r in CourseData.ROADS:
			var a: Vector2 = _p(r.a)
			var b: Vector2 = _p(r.b)
			draw_line(a, b, Color(0.62, 0.6, 0.56, 0.5), 14.0 * S + 1.0, true)
		# 路线
		if route_pts.size() > 1:
			draw_polyline(route_pts, Color(0.82, 0.36, 0.26, 0.85), 1.6, true)
		# 当前项目位置环
		if ring_pos.x < 9000.0:
			draw_arc(_p(ring_pos), 4.5, 0.0, TAU, 16, UiTheme.AMBER, 1.6, true)
		# 信号灯（两个路口）
		for j in CourseData.JUNCTIONS:
			var r2: Rect2 = j.rect
			var jc := _p(r2.position + r2.size * 0.5)
			var col := Color(0.3, 0.85, 0.55) if light_ns == "green" else (Color(0.95, 0.75, 0.25) if light_ns == "yellow" else Color(0.9, 0.32, 0.25))
			draw_circle(jc, 2.6, col)
		# 交通车
		for a in actors:
			draw_circle(_p(a), 2.6, UiTheme.AMBER)
		# 本车
		var cp := _p(car_pos)
		var f := Vector2(-sin(car_yaw), -cos(car_yaw))
		var rr := Vector2(cos(car_yaw), -sin(car_yaw))
		var tri := PackedVector2Array([cp + f * 6.5, cp - f * 3.6 + rr * 3.6, cp - f * 1.6, cp - f * 3.6 - rr * 3.6])
		draw_colored_polygon(tri, UiTheme.PAPER)


class GuideArrow:
	extends Control
	var angle := 0.0
	var active := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 34.0, Color(0.07, 0.06, 0.05, 0.7))
		draw_arc(c, 34.0, 0.0, TAU, 40, Color(1, 1, 1, 0.12), 1.2, true)
		draw_set_transform(c, angle, Vector2.ONE)
		var col := UiTheme.CINNABAR.lightened(0.15) if active else Color(0.85, 0.82, 0.76, 0.7)
		var pts := PackedVector2Array([
			Vector2(0, -20), Vector2(17, -2), Vector2(7, -2), Vector2(7, 19),
			Vector2(-7, 19), Vector2(-7, -2), Vector2(-17, -2),
		])
		draw_colored_polygon(pts, col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


func _panel(bg: Color = UiTheme.HUD_BG, border: Color = UiTheme.HUD_LINE, radius: int = 12, pad: int = 14) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiTheme.sb(bg, border, radius, 1, pad, pad))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _build() -> void:
	# ── 左上：项目信息 ──
	var tl := _panel()
	tl.anchor_left = 0.0
	tl.anchor_top = 0.0
	tl.offset_left = 26.0
	tl.offset_top = 24.0
	tl.offset_right = 26.0 + 380.0
	add_child(tl)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.add_child(v)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(row)
	_lbl_mode = UiTheme.label("模拟考试", 13, UiTheme.HUD_SOFT)
	row.add_child(_lbl_mode)
	_lbl_count = UiTheme.label("项目 0 / 14", 13, UiTheme.AMBER)
	row.add_child(_lbl_count)
	_lbl_item = UiTheme.label("—", 26, UiTheme.HUD_TEXT, true)
	v.add_child(_lbl_item)
	_lbl_hint = UiTheme.label("", 15, UiTheme.HUD_SOFT)
	_lbl_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_hint.custom_minimum_size = Vector2(348, 0)
	v.add_child(_lbl_hint)

	# ── 顶部居中：播报横幅 ──
	_banner = _panel(Color(0.075, 0.065, 0.055, 0.84), Color(0.95, 0.9, 0.82, 0.22), 10, 12)
	_banner.anchor_left = 0.5
	_banner.anchor_right = 0.5
	_banner.anchor_top = 0.0
	_banner.offset_left = -390.0
	_banner.offset_right = 390.0
	_banner.offset_top = 24.0
	_banner.offset_bottom = 24.0
	_banner.visible = false
	add_child(_banner)
	_banner_lbl = UiTheme.label("", 30, UiTheme.HUD_TEXT, true)
	_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.add_child(_banner_lbl)

	# ── 右上：分数 / 时间 ──
	_panel_right = _panel()
	_panel_right.anchor_left = 1.0
	_panel_right.anchor_right = 1.0
	_panel_right.anchor_top = 0.0
	_panel_right.offset_left = -286.0
	_panel_right.offset_right = -26.0
	_panel_right.offset_top = 24.0
	add_child(_panel_right)
	var vr := VBoxContainer.new()
	vr.add_theme_constant_override("separation", 0)
	vr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_right.add_child(vr)
	var hr := HBoxContainer.new()
	hr.add_theme_constant_override("separation", 8)
	hr.alignment = BoxContainer.ALIGNMENT_END
	hr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vr.add_child(hr)
	_lbl_score = UiTheme.label("100", 50, UiTheme.HUD_TEXT, true)
	hr.add_child(_lbl_score)
	var sfx := UiTheme.label("分", 16, UiTheme.HUD_SOFT)
	sfx.size_flags_vertical = Control.SIZE_SHRINK_END
	sfx.custom_minimum_size = Vector2(0, 34)
	sfx.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	hr.add_child(sfx)
	_lbl_time = UiTheme.label("00:00", 15, UiTheme.HUD_SOFT)
	_lbl_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vr.add_child(_lbl_time)
	_lbl_speed_max = UiTheme.label("限速 50 km/h", 13, UiTheme.HUD_DIM)
	_lbl_speed_max.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vr.add_child(_lbl_speed_max)

	# ── 扣分浮条 ──
	_toast_box = VBoxContainer.new()
	_toast_box.anchor_left = 1.0
	_toast_box.anchor_right = 1.0
	_toast_box.anchor_top = 0.0
	_toast_box.offset_left = -380.0
	_toast_box.offset_right = -26.0
	_toast_box.offset_top = 168.0
	_toast_box.offset_bottom = 168.0
	_toast_box.add_theme_constant_override("separation", 6)
	_toast_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast_box)

	# ── 限速提示 ──
	_zone_chip = _panel(Color(0.70, 0.26, 0.18, 0.86), Color(0.95, 0.85, 0.8, 0.35), 8, 8)
	_zone_chip.anchor_left = 0.5
	_zone_chip.anchor_right = 0.5
	_zone_chip.anchor_top = 0.0
	_zone_chip.offset_left = -150.0
	_zone_chip.offset_right = 150.0
	_zone_chip.offset_top = 92.0
	_zone_chip.offset_bottom = 92.0
	_zone_chip.visible = false
	add_child(_zone_chip)
	_zone_lbl = UiTheme.label("限速 30 · 学校区域", 17, UiTheme.PAPER, false)
	_zone_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zone_chip.add_child(_zone_lbl)

	# ── 警告文字（熄火等）──
	_warn_lbl = UiTheme.label("", 22, UiTheme.HUD_RED, true)
	_warn_lbl.anchor_left = 0.5
	_warn_lbl.anchor_right = 0.5
	_warn_lbl.anchor_top = 1.0
	_warn_lbl.anchor_bottom = 1.0
	_warn_lbl.offset_left = -320.0
	_warn_lbl.offset_right = 320.0
	_warn_lbl.offset_top = -212.0
	_warn_lbl.offset_bottom = -176.0
	_warn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_warn_lbl)

	# ── 速度表 ──
	var sp := _panel(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0)
	sp.anchor_left = 1.0
	sp.anchor_right = 1.0
	sp.anchor_top = 1.0
	sp.anchor_bottom = 1.0
	sp.offset_left = -292.0
	sp.offset_right = -24.0
	sp.offset_top = -288.0
	sp.offset_bottom = -22.0
	add_child(sp)
	_speedo = Speedo.new()
	_speedo.custom_minimum_size = Vector2(268, 262)
	sp.add_child(_speedo)

	# ── 漂移提示（自由练习，位于速度表上方）──
	_drift_chip = _panel(Color(0.075, 0.065, 0.055, 0.82), UiTheme.AMBER, 8, 8)
	_drift_chip.anchor_left = 1.0
	_drift_chip.anchor_right = 1.0
	_drift_chip.anchor_top = 1.0
	_drift_chip.anchor_bottom = 1.0
	_drift_chip.offset_left = -292.0
	_drift_chip.offset_right = -24.0
	_drift_chip.offset_top = -330.0
	_drift_chip.offset_bottom = -294.0
	_drift_chip.visible = false
	add_child(_drift_chip)
	_drift_lbl = UiTheme.label("", 15, UiTheme.AMBER, false)
	_drift_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_drift_chip.add_child(_drift_lbl)

	# ── 小地图 ──
	var mp := _panel(UiTheme.HUD_BG, UiTheme.HUD_LINE, 12, 10)
	mp.anchor_left = 0.0
	mp.anchor_top = 1.0
	mp.anchor_bottom = 1.0
	mp.offset_left = 26.0
	mp.offset_right = 26.0 + 180.0
	mp.offset_top = -24.0 - 352.0
	mp.offset_bottom = -24.0
	add_child(mp)
	_minimap = Minimap.new()
	_minimap.custom_minimum_size = Vector2(160, 330)
	_minimap.car_pos = CourseData.START_POS
	mp.add_child(_minimap)

	# ── 指引箭头 ──
	_guide = GuideArrow.new()
	_guide.anchor_left = 0.5
	_guide.anchor_right = 0.5
	_guide.anchor_top = 1.0
	_guide.anchor_bottom = 1.0
	_guide.offset_left = -40.0
	_guide.offset_right = 40.0
	_guide.offset_top = -118.0
	_guide.offset_bottom = -38.0
	add_child(_guide)
	_guide_lbl = UiTheme.label("", 14, UiTheme.HUD_SOFT)
	_guide_lbl.anchor_left = 0.5
	_guide_lbl.anchor_right = 0.5
	_guide_lbl.anchor_top = 1.0
	_guide_lbl.anchor_bottom = 1.0
	_guide_lbl.offset_left = -150.0
	_guide_lbl.offset_right = 150.0
	_guide_lbl.offset_top = -36.0
	_guide_lbl.offset_bottom = -14.0
	_guide_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_guide_lbl)


func set_route(route: RoutePlan) -> void:
	var pts := PackedVector2Array()
	var s := 0.0
	while s <= route.total_s:
		pts.append((_minimap as Minimap)._p(route.point_at(s)))
		s += 6.0
	(_minimap as Minimap).route_pts = pts


func set_exam(exam: bool) -> void:
	_exam = exam
	_panel_right.visible = exam
	_zone_chip.visible = false
	_lbl_mode.text = "模拟考试" if exam else "自由练习"
	_lbl_count.visible = exam
	if not exam:
		_lbl_item.text = "自由练习"
		_lbl_hint.text = "高速中按住 空格 + 转向 甩尾漂移 · P 教练演示 · C 切换视角 · Q/E 转向灯 · M 静音 · Backspace 复位"
		_toast_box.visible = false
	else:
		_toast_box.visible = true
		_lbl_hint.text = ""


func set_drift(on: bool, deg: float, cur: float, total: int) -> void:
	_drift_on = on
	_drift_deg = deg
	_drift_cur = cur
	_drift_total = total


func clear_transient() -> void:
	for t in _toasts:
		(t.node as Control).queue_free()
	_toasts.clear()
	_banner_t = 99.0
	_banner.visible = false
	_warn_lbl.text = ""


func banner(text: String, kind: String = "voice") -> void:
	_banner_lbl.text = text
	match kind:
		"pass":
			_banner_lbl.add_theme_color_override("font_color", UiTheme.HUD_JADE)
		"fail":
			_banner_lbl.add_theme_color_override("font_color", UiTheme.HUD_RED)
		"info":
			_banner_lbl.add_theme_color_override("font_color", UiTheme.AMBER)
		_:
			_banner_lbl.add_theme_color_override("font_color", UiTheme.HUD_TEXT)
	_banner.visible = true
	_banner.modulate.a = 1.0
	_banner_t = 0.0


func toast(entry: Dictionary) -> void:
	var p := PanelContainer.new()
	var fail: bool = bool(entry.get("fail", false))
	p.add_theme_stylebox_override("panel", UiTheme.sb(Color(0.09, 0.07, 0.06, 0.85), UiTheme.CINNABAR if not fail else Color("e2705a"), 8, 1, 12, 7))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	var pts := UiTheme.label("-%d" % int(entry.points), 20, UiTheme.HUD_RED, true)
	h.add_child(pts)
	var txt := UiTheme.label(str(entry.text), 15, UiTheme.HUD_TEXT)
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt.custom_minimum_size = Vector2(250, 0)
	h.add_child(txt)
	_toast_box.add_child(p)
	_toasts.append({"node": p, "t": 0.0})
	while _toasts.size() > 4:
		var old = _toasts.pop_front()
		(old.node as Control).queue_free()


func tick(dt: float, m: VehicleModel, session: ExamSession, route: RoutePlan, actors: Array, mode: String, car_s: float, clock: float) -> void:
	_dash_t += dt
	# 横幅计时
	if _banner.visible:
		_banner_t += dt
		if _banner_t > 2.6:
			_banner.visible = false
		elif _banner_t > 2.2:
			_banner.modulate.a = clampf(1.0 - (_banner_t - 2.2) / 0.4, 0.0, 1.0)
	# 浮条
	var i := 0
	while i < _toasts.size():
		var t = _toasts[i]
		t.t = float(t.t) + dt
		if t.t > 0.25 and t.t < 0.5:
			(t.node as Control).modulate.a = (float(t.t) - 0.25) / 0.25
		if t.t > 5.0:
			(t.node as Control).queue_free()
			_toasts.remove_at(i)
			continue
		i += 1

	# 速度表
	var sp: Speedo = _speedo
	sp.kmh = m.total_speed() * 3.6
	sp.gear = ("%s 档" % m.gear_name()) if m.gear != 0 and m.engine_on else ("N 档" if m.engine_on else "熄火")
	sp.rpm = m.rpm
	sp.sig_l = m.sig_left
	sp.sig_r = m.sig_right
	sp.hazard = m.hazard
	sp.handbrake = m.handbrake
	sp.pos_light = m.headlight == 1
	sp.low_beam = m.headlight == 2
	sp.high_beam = m.headlight == 3
	sp.engine_on = m.engine_on
	sp.clock = clock
	sp.queue_redraw()

	# 漂移提示（仅自由练习）
	if mode == "free":
		var show := _drift_on or _drift_cur > 0.5 or _drift_total > 0
		_drift_chip.visible = show
		if show:
			if _drift_on:
				_drift_lbl.text = "漂移 %d°　+%d　累计 %d" % [int(round(_drift_deg)), int(_drift_cur), _drift_total]
				_drift_lbl.add_theme_color_override("font_color", UiTheme.AMBER)
			elif _drift_cur > 0.5:
				_drift_lbl.text = "漂移 +%d　累计 %d" % [int(_drift_cur), _drift_total]
				_drift_lbl.add_theme_color_override("font_color", UiTheme.AMBER)
			else:
				_drift_lbl.text = "漂移累计 %d 分" % _drift_total
				_drift_lbl.add_theme_color_override("font_color", UiTheme.HUD_SOFT)
	else:
		_drift_chip.visible = false

	# 小地图
	var mm: Minimap = _minimap
	mm.car_pos = m.pos
	mm.car_yaw = m.yaw
	mm.actors.clear()
	for a in actors:
		if a.active:
			mm.actors.append(a.pos)
	mm.light_ns = CourseData.light_state("ns", session.drive_clock if (session != null and session.state == ExamSession.State.DRIVING) else clock)
	mm.light_ew = CourseData.light_state("ew", session.drive_clock if (session != null and session.state == ExamSession.State.DRIVING) else clock)
	mm.queue_redraw()

	# 指引箭头
	var p0 := route.point_at(car_s + 3.0)
	var p1 := route.point_at(car_s + 26.0)
	var p2 := route.point_at(car_s + 34.0)
	var d0 := (p1 - p0)
	var d1 := (p2 - p1)
	var dyaw := 0.0
	if d0.length() > 0.5 and d1.length() > 0.5:
		dyaw = angle_difference(d0.angle(), d1.angle())
	var ga: GuideArrow = _guide
	ga.angle = clampf(dyaw * 0.85, -1.15, 1.15)
	ga.active = absf(dyaw) > 0.32
	ga.queue_redraw()
	var gtxt := "保持直行"
	if absf(dyaw) > 0.32:
		gtxt = "前方左转" if dyaw < 0.0 else "前方右转"
	if mode == "exam" and session != null:
		var act_id := ""
		for it in session.items:
			if it.state == ExamSession.ItemState.ACTIVE:
				act_id = it.id
		if act_id == "uturn":
			gtxt = "前方掉头"
		elif act_id == "lane_change":
			gtxt = "向左变更车道"
		elif act_id == "overtake":
			gtxt = "从左侧超车"
		elif act_id == "park":
			gtxt = "靠边停车"
	_guide_lbl.text = gtxt

	# 限速区
	var shown := false
	if mode == "exam":
		var loc := CourseData.locate(m.pos)
		if loc.zone == "road":
			for z in CourseData.SPEED_ZONES:
				if loc.idx == int(z.road) and absf(loc.l) <= 7.3 and m.pos.y <= float(z.z0) and m.pos.y >= float(z.z1):
					_zone_lbl.text = "限速 %d km/h · %s" % [int(z.limit), z.name]
					shown = true
					break
	_zone_chip.visible = shown

	# 考试信息
	if mode == "exam" and session != null:
		_exam = true
		_lbl_score.text = str(session.score)
		_lbl_score.add_theme_color_override("font_color", UiTheme.HUD_TEXT if session.score >= 90 else UiTheme.HUD_RED)
		var tt := int(session.drive_clock)
		_lbl_time.text = "%02d:%02d   ·   已通过 %d / %d" % [tt / 60, tt % 60, _passed_count(session), session.items.size()]
		var cur_idx := session.items.size()
		for k in session.items.size():
			var st: int = int(session.items[k].state)
			if st == ExamSession.ItemState.ACTIVE or st == ExamSession.ItemState.PENDING:
				cur_idx = k + 1
				break
		_lbl_count.text = "第 %d 项 · 共 %d 项" % [cur_idx, session.items.size()]
		var act: Dictionary = {}
		for it in session.items:
			if it.state == ExamSession.ItemState.ACTIVE:
				act = it
		if not act.is_empty():
			_lbl_item.text = act.name
			_lbl_hint.text = act.hint
		elif session.state == ExamSession.State.DRIVING:
			_lbl_item.text = "等待指令"
			_lbl_hint.text = ""
		# 当前项目位置环
		if not act.is_empty():
			mm.ring_pos = route.point_at(float(act.s0))
		elif session.items.size() > 0:
			var nxt: Dictionary = {}
			for it in session.items:
				if it.state == ExamSession.ItemState.PENDING:
					nxt = it
					break
			if not nxt.is_empty():
				mm.ring_pos = route.point_at(float(nxt.s0))
		else:
			mm.ring_pos = Vector2(99999, 99999)

	# 熄火 / 手刹等警告
	if not m.engine_on:
		_warn_lbl.text = "发动机熄火 —— 按 I 键重新启动"
	elif m.handbrake and absf(m.speed) < 0.3 and m.throttle > 0.3:
		_warn_lbl.text = "驻车制动已拉起 —— 按 空格 松开"
	else:
		_warn_lbl.text = ""


func _passed_count(session: ExamSession) -> int:
	var n := 0
	for it in session.items:
		if it.state == ExamSession.ItemState.DONE:
			n += 1
	return n
