class_name ResultOverlay
extends Control
## 考试成绩单：得分、是否合格、各项目通过情况、扣分明细。

signal retry
signal to_menu


func present(res: Dictionary) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var passed: bool = bool(res.get("passed", false))
	var score: int = int(res.get("score", 0))
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.05, 0.04, 0.66)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.sb(UiTheme.PAPER, UiTheme.INK, 16, 2, 48, 38))
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -470.0
	card.offset_right = 470.0
	card.offset_top = -404.0
	card.offset_bottom = 404.0
	add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)

	v.add_child(UiTheme.label("科目三 · 道路驾驶技能考试 · 成绩单", 15, UiTheme.CINNABAR))

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 20)
	v.add_child(top)
	var status := UiTheme.label("合 格" if passed else "不合格", 78, UiTheme.JADE if passed else UiTheme.CINNABAR, true)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(status)
	var sc_box := HBoxContainer.new()
	sc_box.add_theme_constant_override("separation", 6)
	top.add_child(sc_box)
	var sc := UiTheme.label(str(score), 84, UiTheme.INK, true)
	sc_box.add_child(sc)
	var sfx := UiTheme.label("分", 24, UiTheme.INK_SOFT)
	sfx.size_flags_vertical = Control.SIZE_SHRINK_END
	sfx.custom_minimum_size = Vector2(0, 54)
	sfx.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	sc_box.add_child(sfx)

	if not passed:
		var reason: String = str(res.get("reason", ""))
		if reason == "":
			reason = "考试过程中出现不合格情形"
		v.add_child(UiTheme.label("不合格原因：" + reason, 20, UiTheme.CINNABAR))

	# 统计行
	var stats := HBoxContainer.new()
	stats.add_theme_constant_override("separation", 36)
	v.add_child(stats)
	var t: float = float(res.get("time", 0.0))
	var stat_defs := [
		["用时", "%02d:%02d" % [int(t) / 60, int(t) % 60]],
		["行驶里程", "%d 米" % int(res.get("distance", 0.0))],
		["最高车速", "%.1f km/h" % float(res.get("max_speed", 0.0))],
		["通过项目", "%d / %d" % [int(res.get("passed_items", 0)), int(res.get("total_items", 0))]],
	]
	for sd in stat_defs:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		col.add_child(UiTheme.label(str(sd[0]), 14, UiTheme.INK_MUTE))
		col.add_child(UiTheme.label(str(sd[1]), 26, UiTheme.INK, true))
		stats.add_child(col)

	var sep := ColorRect.new()
	sep.color = Color(UiTheme.INK.r, UiTheme.INK.g, UiTheme.INK.b, 0.18)
	sep.custom_minimum_size = Vector2(0, 1.5)
	v.add_child(sep)

	# 项目清单 + 扣分明细
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 36)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(cols)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 4)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left)
	left.add_child(UiTheme.label("考试项目", 15, UiTheme.INK_MUTE))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 3)
	left.add_child(grid)
	for it in res.get("items", []):
		var st: int = int(it.state)
		var nm := UiTheme.label(str(it.name), 19, UiTheme.INK if st == ExamSession.ItemState.DONE else UiTheme.INK_SOFT)
		nm.custom_minimum_size = Vector2(150, 0)
		grid.add_child(nm)
		var st_txt := "通过"
		var st_col := UiTheme.JADE
		if st == ExamSession.ItemState.FAILED:
			st_txt = "未通过"
			st_col = UiTheme.CINNABAR
		elif st == ExamSession.ItemState.PENDING or st == ExamSession.ItemState.ACTIVE:
			st_txt = "未完成"
			st_col = UiTheme.INK_MUTE
		grid.add_child(UiTheme.label(st_txt, 17, st_col))

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	right.add_child(UiTheme.label("扣分明细", 15, UiTheme.INK_MUTE))
	var ded: Array = res.get("deductions", [])
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 240)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 6)
	dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(dv)
	if ded.is_empty():
		var ok_lbl := UiTheme.label("全程无扣分，操作规范。", 19, UiTheme.JADE)
		ok_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dv.add_child(ok_lbl)
	else:
		for e in ded:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			dv.add_child(row)
			var p := UiTheme.label("-%d" % int(e.points), 20, UiTheme.CINNABAR, true)
			p.custom_minimum_size = Vector2(48, 0)
			row.add_child(p)
			var tx := UiTheme.label(str(e.text), 17, UiTheme.INK)
			tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(tx)
			var tm := float(e.time)
			row.add_child(UiTheme.label("%02d:%02d" % [int(tm) / 60, int(tm) % 60], 14, UiTheme.INK_MUTE))

	# 按钮
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 16)
	btns.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(btns)
	var b_menu := UiTheme.styled_button("返回主菜单", "paper", 22)
	b_menu.custom_minimum_size = Vector2(190, 54)
	b_menu.pressed.connect(func() -> void: emit_signal("to_menu"))
	btns.add_child(b_menu)
	var b_again := UiTheme.styled_button("再考一次", "cinnabar", 22)
	b_again.custom_minimum_size = Vector2(200, 54)
	b_again.pressed.connect(func() -> void: emit_signal("retry"))
	btns.add_child(b_again)
	b_again.call_deferred("grab_focus")
