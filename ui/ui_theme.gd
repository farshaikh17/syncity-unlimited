class_name UiTheme
extends RefCounted
## One look for every panel, button and label, built in code so no image files are needed.

const PANEL: Color = Color(0.075, 0.105, 0.135, 0.90)
const PANEL_LIGHT: Color = Color(0.145, 0.190, 0.235, 0.96)
const HOVER: Color = Color(0.205, 0.270, 0.330, 1.0)
const ACCENT: Color = Color(0.180, 0.640, 0.720)
const TEXT: Color = Color(0.93, 0.95, 0.96)
const MUTED: Color = Color(0.66, 0.73, 0.78)
const DEFAULT_GOOD: Color = Color(0.46, 0.84, 0.52)
const DEFAULT_BAD: Color = Color(1.0, 0.48, 0.40)
## Blue and orange stay apart for people who can't tell red from green.
const SAFE_GOOD: Color = Color(0.36, 0.68, 1.0)
const SAFE_BAD: Color = Color(1.0, 0.56, 0.12)
static var GOOD: Color = DEFAULT_GOOD
const WARN: Color = Color(1.0, 0.77, 0.32)
static var BAD: Color = DEFAULT_BAD

const RESIDENTIAL: Color = Color(0.36, 0.78, 0.40)
const COMMERCIAL: Color = Color(0.34, 0.62, 0.95)
const INDUSTRIAL: Color = Color(0.95, 0.76, 0.25)

static var _theme: Theme


static func get_theme() -> Theme:
	if _theme != null:
		return _theme
	_theme = Theme.new()
	_theme.default_font_size = 15
	_theme.set_stylebox("panel", "PanelContainer", box(PANEL, 10, 10))
	for type_name: String in ["Button", "OptionButton"]:
		_theme.set_stylebox("normal", type_name, box(PANEL_LIGHT, 7, 8))
		_theme.set_stylebox("hover", type_name, box(HOVER, 7, 8))
		_theme.set_stylebox("pressed", type_name, box(ACCENT.darkened(0.25), 7, 8))
		_theme.set_stylebox("hover_pressed", type_name, box(ACCENT.darkened(0.12), 7, 8))
		_theme.set_stylebox("disabled", type_name, box(Color(0.12, 0.15, 0.18, 0.75), 7, 8))
		_theme.set_stylebox("focus", type_name, StyleBoxEmpty.new())
		_theme.set_color("font_color", type_name, TEXT)
		_theme.set_color("font_hover_color", type_name, Color.WHITE)
		_theme.set_color("font_pressed_color", type_name, Color.WHITE)
		_theme.set_color("font_disabled_color", type_name, Color(0.50, 0.56, 0.60))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		_theme.set_stylebox(state, "CheckBox", StyleBoxEmpty.new())
	_theme.set_icon("unchecked", "CheckBox", _check_icon(false))
	_theme.set_icon("checked", "CheckBox", _check_icon(true))
	_theme.set_color("font_color", "CheckBox", TEXT)
	_theme.set_color("font_pressed_color", "CheckBox", TEXT)
	_theme.set_stylebox("normal", "LineEdit", box(Color(0.05, 0.07, 0.09, 1.0), 7, 8))
	_theme.set_stylebox("focus", "LineEdit", outline(ACCENT, 7))
	var track: StyleBoxFlat = box(Color(0.03, 0.05, 0.07, 1.0), 3, 0)
	track.content_margin_top = 3.0
	track.content_margin_bottom = 3.0
	_theme.set_stylebox("slider", "HSlider", track)
	_theme.set_stylebox("grabber_area", "HSlider", box(ACCENT, 3, 0))
	_theme.set_stylebox("grabber_area_highlight", "HSlider", box(ACCENT.lightened(0.2), 3, 0))
	_theme.set_color("font_color", "Label", TEXT)
	_theme.set_stylebox("panel", "TooltipPanel", box(Color(0.05, 0.07, 0.09, 0.97), 6, 8))
	return _theme


## A round-cornered tick box drawn in code, so unticked boxes are visible on the dark panels.
static func _check_icon(on: bool) -> ImageTexture:
	var n: int = 20
	var img: Image = Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y: int in range(n):
		for x: int in range(n):
			var dx: float = maxf(absf(float(x) - 9.5) - 6.5, 0.0)
			var dy: float = maxf(absf(float(y) - 9.5) - 6.5, 0.0)
			var d: float = sqrt(dx * dx + dy * dy)
			if d < 3.0:
				var edge: bool = d > 1.3
				var c: Color = ACCENT.lightened(0.25) if edge else (ACCENT.darkened(0.15) if on else Color(0.14, 0.19, 0.24, 1.0))
				if edge and not on:
					c = Color(0.62, 0.70, 0.75)
				img.set_pixel(x, y, c)
	if on:
		for t: int in range(5):
			img.set_pixel(5 + t, 10 + t, Color.WHITE)
			img.set_pixel(5 + t, 11 + t, Color.WHITE)
		for t: int in range(8):
			img.set_pixel(9 + t, 14 - t, Color.WHITE)
			img.set_pixel(9 + t, 15 - t, Color.WHITE)
	return ImageTexture.create_from_image(img)


static func box(color: Color, radius: int, margin: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = float(margin)
	sb.content_margin_right = float(margin)
	sb.content_margin_top = float(margin) * 0.6
	sb.content_margin_bottom = float(margin) * 0.6
	return sb


static func outline(color: Color, radius: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = box(Color.TRANSPARENT, radius, 8)
	sb.draw_center = false
	sb.border_color = color
	sb.set_border_width_all(2)
	return sb


static func label(text: String, font_size: int = 15, color: Color = TEXT) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


static func button(text: String, action: Callable, tip: String = "") -> Button:
	var b: Button = Button.new()
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	return b


## 1234567 -> "$1,234,567"
static func money(amount: int) -> String:
	return ("-$" if amount < 0 else "$") + number(absi(amount))


static func number(value: int) -> String:
	var digits: String = str(absi(value))
	var out: String = ""
	while digits.length() > 3:
		out = "," + digits.right(3) + out
		digits = digits.left(digits.length() - 3)
	return ("-" if value < 0 else "") + digits + out


static func date_text(month_count: int) -> String:
	const NAMES: Array[String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	return "%s, Year %d" % [NAMES[month_count % 12], month_count / 12 + 1]


## Switches good/bad colours between green/red and blue/orange. Panels built afterwards use them.
static func set_colour_blind(on: bool) -> void:
	GOOD = SAFE_GOOD if on else DEFAULT_GOOD
	BAD = SAFE_BAD if on else DEFAULT_BAD
