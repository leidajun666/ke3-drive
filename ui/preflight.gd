class_name PreflightOverlay
extends Control
## 上车准备：绕车一周 → 调整座椅后视镜 → 系安全带（键盘或鼠标均可）。

signal completed

var _step := 0
var _hold := 0.0
var _hold_need := 1.6
var _pressing := false
var _done := false
var _finish_t := 0.0
var _rows: Array = []
var _btns: Array = []
var _status: Array = []
var _bar: ProgressBar


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.05, 0.04, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.sb(UiTheme.PAPER, UiTheme.INK, 16, 2, 44, 38))
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -380.0
	card.offset_right = 380.0
	card.offset_top = -256.0
	card.offset_bottom = 256.0
	add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)
	v.add_child(UiTheme.label("科目三 · 模拟考试", 15, UiTheme.CINNABAR))
	v.add_child(UiTheme.label("上车准备", 44, UiTheme.INK, true))
	v.add_child(UiTheme.label("上车前请依次完成以下三项。键盘操作或直接点击按钮均可。", 17, UiTheme.INK_SOFT))
	v.add_child(UiTheme.spacer(0, 6))

	var texts := [
		"绕车一周，观察车辆周围情况",
		"调整座椅、靠背与后视镜",
		"系好安全带",
	]
	var btn_texts := [
		"按住 [F] 绕车一周",
		"[R] 调整座椅后视镜",
		"[B] 系好安全带",
	]
	for i in 3:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		v.add_child(row)
		var num := UiTheme.label(["一", "二", "三"][i], 20, UiTheme.GOLD, true)
		num.custom_minimum_size = Vector2(30, 0)
		row.add_child(num)
		var txt := UiTheme.label(texts[i], 21, UiTheme.INK)
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(txt)
		var st := UiTheme.label("待完成", 16, UiTheme.INK_MUTE)
		st.custom_minimum_size = Vector2(72, 0)
		row.add_child(st)
		_status.append(st)
		_rows.append(txt)
		var b := UiTheme.styled_button(btn_texts[i], "paper", 18)
		b.custom_minimum_size = Vector2(236, 0)
		row.add_child(b)
		_btns.append(b)
		if i == 0:
			b.button_down.connect(func() -> void: _pressing = true)
			b.button_up.connect(func() -> void: _pressing = false)
		else:
			b.pressed.connect(_advance)

	v.add_child(UiTheme.spacer(0, 4))
	_bar = ProgressBar.new()
	_bar.max_value = 1.0
	_bar.value = 0.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 10)
	var bg := StyleBoxFlat.new()
	bg.bg_color = UiTheme.PAPER_DEEP
	bg.set_corner_radius_all(5)
	var fg := StyleBoxFlat.new()
	fg.bg_color = UiTheme.CINNABAR
	fg.set_corner_radius_all(5)
	_bar.add_theme_stylebox_override("background", bg)
	_bar.add_theme_stylebox_override("fill", fg)
	v.add_child(_bar)
	var foot := UiTheme.label("检查完成后进入「模拟夜间灯光考试」", 14, UiTheme.INK_MUTE)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(foot)
	_refresh()


func _refresh() -> void:
	for i in 3:
		var done := i < _step
		var cur := i == _step
		(_rows[i] as Label).add_theme_color_override("font_color", UiTheme.INK if cur else UiTheme.INK_MUTE)
		(_btns[i] as Button).visible = cur and not _done
		var lbl: Label = _status[i]
		if done:
			lbl.text = "已完成"
			lbl.add_theme_color_override("font_color", UiTheme.JADE)
		elif cur:
			lbl.text = "进行中"
			lbl.add_theme_color_override("font_color", UiTheme.CINNABAR)
		else:
			lbl.text = "待完成"
			lbl.add_theme_color_override("font_color", UiTheme.INK_MUTE)
	_bar.value = _hold / _hold_need if _step == 0 else 1.0


func _advance() -> void:
	if _done:
		return
	_step += 1
	_hold = 0.0
	if _step >= 3:
		_done = true
		_finish_t = 0.0
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _done:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = (event as InputEventKey).keycode
		if _step == 1 and k == KEY_R:
			_advance()
			get_viewport().set_input_as_handled()
		elif _step == 2 and k == KEY_B:
			_advance()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _done:
		_finish_t += delta
		_bar.value = 1.0
		if _finish_t > 0.45:
			visible = false
			emit_signal("completed")
		return
	if _step == 0:
		var holding: bool = _pressing or Input.is_key_pressed(KEY_F)
		if holding:
			_hold = minf(_hold + delta, _hold_need)
			(_status[0] as Label).text = "%d%%" % int(_hold / _hold_need * 100.0)
			_bar.value = _hold / _hold_need
			if _hold >= _hold_need:
				_advance()
		else:
			_hold = maxf(0.0, _hold - delta * 0.6)
			_bar.value = _hold / _hold_need
