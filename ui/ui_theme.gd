class_name UiTheme
extends RefCounted
## 界面设计语言：暖纸 · 墨色 · 朱砂。所有界面元素由代码构建，字体走系统字体回退（不打包字体文件）。

const PAPER := Color("f2ebdf")
const PAPER_DEEP := Color("e8dcc7")
const PAPER_LINE := Color("cdbea3")
const INK := Color("1f1a15")
const INK_SOFT := Color("4b4238")
const INK_MUTE := Color("7d7264")
const CINNABAR := Color("b5432e")
const CINNABAR_DEEP := Color("8d3120")
const JADE := Color("3f6b58")
const GOLD := Color("b08a4f")

const HUD_BG := Color(0.075, 0.065, 0.055, 0.72)
const HUD_BG_SOLID := Color(0.085, 0.075, 0.062, 0.9)
const HUD_LINE := Color(0.95, 0.92, 0.86, 0.16)
const HUD_TEXT := Color("f2ebdf")
const HUD_SOFT := Color("b9ae9c")
const HUD_DIM := Color("8a8172")
const AMBER := Color("f0b24a")
const HUD_JADE := Color("7fbf9a")
const HUD_RED := Color("e2705a")

static var _serif: Font = null
static var _sans: Font = null


static func serif() -> Font:
	if _serif == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Source Han Serif SC", "Noto Serif CJK SC", "Songti SC", "STSong", "SimSun", "Noto Serif SC", "Microsoft YaHei", "PingFang SC"])
		f.allow_system_fallback = true
		_serif = f
	return _serif


static func sans() -> Font:
	if _sans == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Source Han Sans SC", "Noto Sans CJK SC", "Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "SimHei"])
		f.allow_system_fallback = true
		_sans = f
	return _sans


static func sb(bg: Color, border: Color = Color(0, 0, 0, 0), radius: int = 10, bw: int = 0, pad_h: int = 16, pad_v: int = 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	s.anti_aliasing = true
	return s


static func label(text: String, size: int, color: Color = INK, use_serif: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", serif() if use_serif else sans())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func styled_button(text: String, kind: String = "ink", font_size: int = 20) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_override("font", serif() if kind != "ghost" else sans())
	b.add_theme_font_size_override("font_size", font_size)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var bg := INK
	var fg := PAPER
	var bd := INK
	var bg_hover := Color("3a3229")
	var bg_press := CINNABAR
	match kind:
		"paper":
			bg = Color(0.98, 0.95, 0.9, 0.9)
			fg = INK
			bd = INK
			bg_hover = PAPER_DEEP
			bg_press = CINNABAR
		"cinnabar":
			bg = CINNABAR
			fg = PAPER
			bd = CINNABAR_DEEP
			bg_hover = Color("c8533c")
			bg_press = CINNABAR_DEEP
		"ghost":
			bg = Color(0, 0, 0, 0)
			fg = HUD_TEXT
			bd = HUD_LINE
			bg_hover = Color(1, 1, 1, 0.08)
			bg_press = Color(1, 1, 1, 0.14)
		"hud":
			bg = HUD_BG
			fg = HUD_TEXT
			bd = HUD_LINE
			bg_hover = Color(0.16, 0.14, 0.12, 0.9)
			bg_press = CINNABAR
	b.add_theme_stylebox_override("normal", sb(bg, bd, 8, 1, 22, 10))
	b.add_theme_stylebox_override("hover", sb(bg_hover, bd, 8, 1, 22, 10))
	b.add_theme_stylebox_override("pressed", sb(bg_press, bd, 8, 1, 22, 10))
	b.add_theme_stylebox_override("focus", sb(Color(0, 0, 0, 0), GOLD, 8, 2, 22, 10))
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg if kind != "ink" else PAPER)
	b.add_theme_color_override("font_pressed_color", PAPER)
	b.add_theme_color_override("font_focus_color", fg)
	return b


static func panel(bg: Color, border: Color = Color(0, 0, 0, 0), radius: int = 14, bw: int = 0, pad: int = 24) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", sb(bg, border, radius, bw, pad, pad))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func spacer(w: float = 0.0, h: float = 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c
