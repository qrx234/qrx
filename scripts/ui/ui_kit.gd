class_name UIKit
extends RefCounted
## 统一 UI 工具：字体、胶囊按钮、文字样式。
## 全部按 1280x720 逻辑分辨率标定，iOS 上等比放大。

const FONT_REG := "res://fonts/NotoSansSC-Regular.otf"
const FONT_BOLD := "res://fonts/NotoSansSC-Bold.otf"

const TEXT := Color(0.98, 0.98, 1.0, 1.0)
const TEXT_DIM := Color(0.72, 0.73, 0.78, 1.0)
const ACCENT := Color(1.0, 0.62, 0.16, 1.0)

static var _theme: Theme = null
static var _bold: Font = null

static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = load(FONT_REG)
	t.default_font_size = 22
	_theme = t
	return t

static func bold() -> Font:
	if _bold == null:
		_bold = load(FONT_BOLD)
	return _bold

static func label(text: String, size: int = 22, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

static func title(text: String, size: int = 34) -> Label:
	var l := label(text, size, TEXT)
	l.add_theme_font_override("font", bold())
	return l

static func caption(text: String) -> Label:
	var l := label(text, 16, Color(0.90, 0.91, 0.95, 0.85))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("outline_size", 5)
	return l


static func _sb(color: Color, radius: int = 26) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	sb.anti_aliasing = true
	return sb


## 胶囊按钮：primary = 亮色实心，否则半透明玻璃感
static func pill_button(text: String, primary: bool = false, height: int = 52) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, height)
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_font_override("font", bold())
	b.add_theme_color_override("font_color", Color(0.06, 0.06, 0.08) if primary else TEXT)
	b.add_theme_color_override("font_hover_color", Color(0.06, 0.06, 0.08) if primary else TEXT)
	b.add_theme_color_override("font_pressed_color", Color(0.06, 0.06, 0.08) if primary else Color(1, 1, 1, 0.6))
	b.add_theme_color_override("font_focus_color", Color(0.06, 0.06, 0.08) if primary else TEXT)
	if primary:
		b.add_theme_stylebox_override("normal", _sb(Color(1, 1, 1, 0.94)))
		b.add_theme_stylebox_override("hover", _sb(Color(1, 1, 1, 1.0)))
		b.add_theme_stylebox_override("pressed", _sb(Color(0.88, 0.88, 0.9, 0.9)))
	else:
		b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.5))
		b.add_theme_constant_override("outline_size", 5)
		b.add_theme_stylebox_override("normal", _sb(Color(0, 0, 0, 0.18)))
		b.add_theme_stylebox_override("hover", _sb(Color(0, 0, 0, 0.26)))
		b.add_theme_stylebox_override("pressed", _sb(Color(0, 0, 0, 0.12)))
	var empty := StyleBoxEmpty.new()
	b.add_theme_stylebox_override("focus", empty)
	return b


## 圆形图标按钮（⚙ 之类）
static func round_button(text: String, diameter: int = 56) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(diameter, diameter)
	b.size = Vector2(diameter, diameter)
	b.add_theme_font_size_override("font_size", 26)
	b.add_theme_color_override("font_color", TEXT)
	var sb := _sb(Color(1, 1, 1, 0.14), int(diameter / 2.0))
	sb.content_margin_left = 0
	sb.content_margin_right = 0
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", _sb(Color(1, 1, 1, 0.1), int(diameter / 2.0)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b


static func hairline(width: float) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(1, 1, 1, 0.09)
	r.custom_minimum_size = Vector2(width, 1)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return r
