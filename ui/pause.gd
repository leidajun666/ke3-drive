class_name PauseOverlay
extends Control
## 暂停菜单

signal resume
signal restart
signal to_menu


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.045, 0.04, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.sb(UiTheme.PAPER, UiTheme.INK, 16, 2, 40, 34))
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -230.0
	card.offset_right = 230.0
	card.offset_top = -196.0
	card.offset_bottom = 196.0
	add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)
	var t := UiTheme.label("已暂停", 42, UiTheme.INK, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var sub := UiTheme.label("按 Esc 继续考试", 15, UiTheme.INK_MUTE)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	v.add_child(UiTheme.spacer(0, 6))
	var b1 := UiTheme.styled_button("继续", "cinnabar", 24)
	b1.custom_minimum_size = Vector2(0, 56)
	b1.pressed.connect(func() -> void: emit_signal("resume"))
	v.add_child(b1)
	var b2 := UiTheme.styled_button("重新开始", "paper", 22)
	b2.custom_minimum_size = Vector2(0, 52)
	b2.pressed.connect(func() -> void: emit_signal("restart"))
	v.add_child(b2)
	var b3 := UiTheme.styled_button("返回主菜单", "paper", 22)
	b3.custom_minimum_size = Vector2(0, 52)
	b3.pressed.connect(func() -> void: emit_signal("to_menu"))
	v.add_child(b3)
	b1.call_deferred("grab_focus")
