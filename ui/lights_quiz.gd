class_name LightsQuizOverlay
extends Control
## 模拟夜间灯光考试：5 题，9 秒/题，按 1–5 或点击作答。

signal quiz_finished

var session: ExamSession
var _lbl_idx: Label
var _lbl_q: Label
var _lbl_fb: Label
var _bar: ProgressBar
var _btns: Array = []
var _timer := 0.0
var _limit := 9.0
var _locked := false
var _lock_t := 0.0
var _answered: Array = []
var _cur: Dictionary = {}
var _correct: int = 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	_show_question()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.05, 0.58)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.sb(Color(0.075, 0.07, 0.065, 0.96), Color(0.69, 0.54, 0.31, 0.55), 16, 1, 48, 36))
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -450.0
	card.offset_right = 450.0
	card.offset_top = -300.0
	card.offset_bottom = 300.0
	add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var t1 := UiTheme.label("模拟夜间灯光考试", 34, UiTheme.PAPER, true)
	t1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t1)
	_lbl_idx = UiTheme.label("1 / 5", 17, UiTheme.GOLD)
	_lbl_idx.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_lbl_idx)

	v.add_child(UiTheme.spacer(0, 6))
	var sub := UiTheme.label("请听题，选择正确的灯光操作", 15, UiTheme.HUD_DIM)
	v.add_child(sub)
	_lbl_q = UiTheme.label("", 38, UiTheme.HUD_TEXT, true)
	_lbl_q.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_q.custom_minimum_size = Vector2(780, 110)
	_lbl_q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	v.add_child(_lbl_q)

	for i in ExamSession.QUIZ_OPTIONS.size():
		var b := UiTheme.styled_button("%d    %s" % [i + 1, ExamSession.QUIZ_OPTIONS[i]], "ghost", 22)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 50)
		b.pressed.connect(_answer.bind(i))
		b.mouse_entered.connect(_on_hover.bind(b))
		b.mouse_exited.connect(_on_hover_end.bind(b))
		v.add_child(b)
		_btns.append(b)

	_lbl_fb = UiTheme.label("", 19, UiTheme.HUD_SOFT)
	_lbl_fb.custom_minimum_size = Vector2(0, 28)
	v.add_child(_lbl_fb)

	_bar = ProgressBar.new()
	_bar.max_value = 1.0
	_bar.value = 1.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 6)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.08)
	bg.set_corner_radius_all(3)
	var fg := StyleBoxFlat.new()
	fg.bg_color = UiTheme.GOLD
	fg.set_corner_radius_all(3)
	_bar.add_theme_stylebox_override("background", bg)
	_bar.add_theme_stylebox_override("fill", fg)
	v.add_child(_bar)
	var foot := UiTheme.label("数字键 1–5 或点击作答 · 每题限时 9 秒 · 答对加分，答错扣 10 分", 13, UiTheme.HUD_DIM)
	v.add_child(foot)


func _on_hover(b: Button) -> void:
	if _locked:
		return
	b.add_theme_stylebox_override("normal", UiTheme.sb(Color(1, 1, 1, 0.09), Color(0.69, 0.54, 0.31, 0.55), 8, 1, 22, 10))


func _on_hover_end(b: Button) -> void:
	b.add_theme_stylebox_override("normal", UiTheme.sb(Color(0, 0, 0, 0), UiTheme.HUD_LINE, 8, 1, 22, 10))


func _show_question() -> void:
	_cur = session.quiz_current()
	if _cur.is_empty():
		emit_signal("quiz_finished")
		return
	_lbl_q.text = "“%s”" % str(_cur.q)
	var qa = session.quiz[int(_cur.index)]
	_correct = int((qa as Dictionary).a)
	_lbl_idx.text = "第 %d / %d 题" % [int(_cur.index) + 1, int(_cur.total)]
	_lbl_fb.text = ""
	_timer = _limit
	_locked = false
	for b in _btns:
		(b as Button).disabled = false
		(b as Button).add_theme_stylebox_override("normal", UiTheme.sb(Color(0, 0, 0, 0), UiTheme.HUD_LINE, 8, 1, 22, 10))
		(b as Button).add_theme_color_override("font_color", UiTheme.HUD_TEXT)
	_bar.value = 1.0


func _answer(i: int) -> void:
	if _locked or session == null:
		return
	_locked = true
	var correct: int = _correct
	var opt: int = i if i >= 0 else -1
	var ok: bool = false
	if opt >= 0:
		ok = session.answer_quiz(opt)
	else:
		session.answer_quiz(-1)
	# 反馈
	var c_idx: int = correct
	for k in _btns.size():
		var b: Button = _btns[k]
		b.disabled = true
		if k == c_idx:
			b.add_theme_stylebox_override("normal", UiTheme.sb(Color(0.25, 0.42, 0.35, 0.55), UiTheme.HUD_JADE, 8, 2, 22, 10))
			b.add_theme_stylebox_override("disabled", UiTheme.sb(Color(0.25, 0.42, 0.35, 0.55), UiTheme.HUD_JADE, 8, 2, 22, 10))
			b.add_theme_color_override("font_disabled_color", UiTheme.HUD_TEXT)
		elif k == opt and not ok:
			b.add_theme_stylebox_override("disabled", UiTheme.sb(Color(0.5, 0.2, 0.16, 0.55), UiTheme.HUD_RED, 8, 2, 22, 10))
			b.add_theme_color_override("font_disabled_color", UiTheme.HUD_TEXT)
		else:
			b.add_theme_stylebox_override("disabled", UiTheme.sb(Color(0, 0, 0, 0), UiTheme.HUD_LINE, 8, 1, 22, 10))
			b.add_theme_color_override("font_disabled_color", Color(0.75, 0.72, 0.66, 0.55))
	if ok:
		_lbl_fb.text = "回答正确"
		_lbl_fb.add_theme_color_override("font_color", UiTheme.HUD_JADE)
	else:
		var why := "超时未作答" if opt < 0 else "回答错误"
		_lbl_fb.text = "%s —— 正确答案：%s" % [why, ExamSession.QUIZ_OPTIONS[c_idx]]
		_lbl_fb.add_theme_color_override("font_color", UiTheme.HUD_RED)
	_lock_t = 1.4


func _process(delta: float) -> void:
	if _locked:
		_lock_t -= delta
		if _lock_t <= 0.0:
			if session != null and session.state == ExamSession.State.QUIZ:
				_show_question()
			else:
				visible = false
				emit_signal("quiz_finished")
		return
	_timer -= delta
	_bar.value = clampf(_timer / _limit, 0.0, 1.0)
	if _timer <= 0.0:
		_answer(-1)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _locked:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = (event as InputEventKey).keycode
		if k >= KEY_1 and k <= KEY_5:
			_answer(k - KEY_1)
			get_viewport().set_input_as_handled()
