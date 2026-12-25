class_name MenuOverlay
extends Control
## 主菜单：左侧暖纸信息卡（标题 / 简介 / 两种模式 / 键位），右侧露出 3D 考场。

signal start_exam
signal start_free

var _record_lbl: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()


func _key_chip(k: String, desc: String) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiTheme.sb(Color(0.12, 0.10, 0.08, 0.92), Color(0.12, 0.10, 0.08, 0.92), 5, 0, 8, 3))
	var kl := UiTheme.label(k, 13, UiTheme.PAPER, false)
	kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kl.custom_minimum_size = Vector2(26, 0)
	p.add_child(kl)
	hb.add_child(p)
	hb.add_child(UiTheme.label(desc, 14, UiTheme.INK_SOFT))
	return hb


func _build() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiTheme.sb(Color(0.95, 0.92, 0.86, 0.955), Color(0.12, 0.10, 0.08, 0.9), 18, 2, 46, 40))
	panel.anchor_left = 0.0
	panel.anchor_right = 0.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 52.0
	panel.offset_right = 52.0 + 640.0
	panel.offset_top = 44.0
	panel.offset_bottom = -44.0
	add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	panel.add_child(v)

	var top := HBoxContainer.new()
	top.add_child(UiTheme.label("GODOT 4.7 · 开源项目 · MIT", 13, UiTheme.INK_MUTE))
	v.add_child(top)

	v.add_child(UiTheme.spacer(0, 2))
	v.add_child(UiTheme.label("科目三", 92, UiTheme.INK, true))
	v.add_child(UiTheme.label("道路驾驶技能 · 3D 模拟考试", 28, UiTheme.INK_SOFT, true))
	var rule := ColorRect.new()
	rule.color = UiTheme.CINNABAR
	rule.custom_minimum_size = Vector2(72, 4)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(rule)
	v.add_child(UiTheme.spacer(0, 2))

	var desc := UiTheme.label("从上车准备到靠边停车，完整还原科目三：夜间灯光、起步、直线行驶、加减档、变更车道、超车、路口、学校、公交站、人行横道、会车、掉头、靠边停车。全程语音播报、实时评判，90 分合格。", 17, UiTheme.INK_SOFT)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(548, 0)
	v.add_child(desc)
	v.add_child(UiTheme.spacer(0, 4))

	var b1 := UiTheme.styled_button("模拟考试", "cinnabar", 32)
	b1.custom_minimum_size = Vector2(0, 72)
	b1.pressed.connect(func() -> void: emit_signal("start_exam"))
	v.add_child(b1)
	var c1 := UiTheme.label("上车准备 → 灯光考试 → 14 个道路驾驶项目 · 满分 100 · 90 分合格", 15, UiTheme.INK_MUTE)
	c1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(c1)
	v.add_child(UiTheme.spacer(0, 6))

	var b2 := UiTheme.styled_button("自由练习", "ink", 32)
	b2.custom_minimum_size = Vector2(0, 68)
	b2.pressed.connect(func() -> void: emit_signal("start_free"))
	v.add_child(b2)
	var c2 := UiTheme.label("不限时间、不判分 · 按 P 可开启「教练演示」自动驾驶跑完全程", 15, UiTheme.INK_MUTE)
	c2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(c2)

	_record_lbl = UiTheme.label("", 17, UiTheme.CINNABAR_DEEP, true)
	_record_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_record_lbl)

	v.add_child(UiTheme.spacer(0, 2))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 7)
	v.add_child(grid)
	grid.add_child(_key_chip("W", "油门"))
	grid.add_child(_key_chip("S", "制动"))
	grid.add_child(_key_chip("A D", "转向"))
	grid.add_child(_key_chip("1-5", "挂档"))
	grid.add_child(_key_chip("R", "倒档"))
	grid.add_child(_key_chip("空格", "手刹·漂移"))
	grid.add_child(_key_chip("Q E", "转向灯"))
	grid.add_child(_key_chip("L", "灯光"))
	grid.add_child(_key_chip("C", "视角"))
	grid.add_child(_key_chip("I", "重新点火"))
	grid.add_child(_key_chip("H", "双闪"))
	grid.add_child(_key_chip("M", "静音"))
	grid.add_child(_key_chip("Esc", "暂停"))

	var grow := Control.new()
	grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(grow)
	var foot := UiTheme.label("按 1 开始模拟考试 · 按 2 进入自由练习", 15, UiTheme.INK_MUTE)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(foot)
	# 右上角小提示（右侧 3D 画面上）
	var tip := PanelContainer.new()
	tip.add_theme_stylebox_override("panel", UiTheme.sb(Color(0.075, 0.065, 0.055, 0.62), UiTheme.HUD_LINE, 10, 1, 16, 10))
	tip.anchor_left = 1.0
	tip.anchor_right = 1.0
	tip.anchor_top = 1.0
	tip.anchor_bottom = 1.0
	tip.offset_left = -420.0
	tip.offset_right = -32.0
	tip.offset_top = -86.0
	tip.offset_bottom = -32.0
	add_child(tip)
	var tl := UiTheme.label("科目三考场 · 东大街 → 南街 → 东远路 · 全程约 1.5 km", 15, UiTheme.HUD_SOFT)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tip.add_child(tl)


func set_record(text: String) -> void:
	if _record_lbl != null:
		_record_lbl.text = text


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = (event as InputEventKey).keycode
		if k == KEY_1:
			emit_signal("start_exam")
		elif k == KEY_2:
			emit_signal("start_free")
