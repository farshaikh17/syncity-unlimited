class_name UiTheme
extends RefCounted
## One look for every panel, button and label, built in code so no image files are needed.

## The colours and sizes are explained in docs/LOOK.md.
const PANEL: Color = Color("1d303d")
const PANEL_LIGHT: Color = Color("2b4453")
const HOVER: Color = Color("385768")
const WELL: Color = Color("13222c")
const EDGE: Color = Color("0f1d26")
## What is picked, always with dark text on it.
const PICKED: Color = Color("ffc233")
const ON_PICKED: Color = Color("1b2830")
## The city sign only.
const SIGN: Color = Color("12654a")
const ACCENT: Color = Color("5fb4d6")
const TEXT: Color = Color("f2f5f4")
const MUTED: Color = Color("a8bbc4")
const DEFAULT_GOOD: Color = Color("7ed29a")
const DEFAULT_BAD: Color = Color("ff8a73")
## Blue and orange stay apart for people who can't tell red from green.
const SAFE_GOOD: Color = Color(0.36, 0.68, 1.0)
const SAFE_BAD: Color = Color(1.0, 0.56, 0.12)
static var GOOD: Color = DEFAULT_GOOD
const WARN: Color = Color(1.0, 0.77, 0.32)
static var BAD: Color = DEFAULT_BAD

const RESIDENTIAL: Color = Color(0.36, 0.78, 0.40)
const COMMERCIAL: Color = Color(0.34, 0.62, 0.95)
const INDUSTRIAL: Color = Color(0.95, 0.76, 0.25)

## Room taken by the bar at the top and the desk at the bottom. Windows and messages start below the one and end above the other.
const TOP_HEIGHT: float = 54.0
const DESK_HEIGHT: float = 92.0
const WINDOW_TOP: float = 64.0

const FONT: FontFile = preload("res://assets/fonts/Overpass-SemiBold.ttf")
const FONT_BOLD: FontFile = preload("res://assets/fonts/Overpass-Bold.ttf")

static var _theme: Theme


static func get_theme() -> Theme:
	if _theme != null:
		return _theme
	_theme = Theme.new()
	_theme.default_font = FONT
	_theme.default_font_size = 15
	_theme.set_stylebox("panel", "PanelContainer", window_box())
	for type_name: String in ["Button", "OptionButton"]:
		_theme.set_stylebox("normal", type_name, box(PANEL_LIGHT, 5, 9))
		_theme.set_stylebox("hover", type_name, box(HOVER, 5, 9))
		_theme.set_stylebox("pressed", type_name, box(PICKED, 5, 9))
		_theme.set_stylebox("hover_pressed", type_name, box(PICKED.lightened(0.15), 5, 9))
		_theme.set_stylebox("disabled", type_name, box(Color(PANEL_LIGHT, 0.45), 5, 9))
		_theme.set_stylebox("focus", type_name, StyleBoxEmpty.new())
		_theme.set_color("font_color", type_name, TEXT)
		_theme.set_color("font_hover_color", type_name, Color.WHITE)
		_theme.set_color("font_pressed_color", type_name, ON_PICKED)
		_theme.set_color("font_hover_pressed_color", type_name, ON_PICKED)
		_theme.set_color("font_disabled_color", type_name, Color(MUTED, 0.6))
	_theme.set_stylebox("panel", "TabContainer", StyleBoxEmpty.new())
	_theme.set_stylebox("tab_selected", "TabContainer", box(PICKED, 5, 9))
	_theme.set_stylebox("tab_unselected", "TabContainer", box(PANEL_LIGHT, 5, 9))
	_theme.set_stylebox("tab_hovered", "TabContainer", box(HOVER, 5, 9))
	_theme.set_color("font_selected_color", "TabContainer", ON_PICKED)
	_theme.set_color("font_unselected_color", "TabContainer", TEXT)
	_theme.set_stylebox("panel", "PopupMenu", window_box())
	_theme.set_stylebox("hover", "PopupMenu", box(HOVER, 4, 6))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		_theme.set_stylebox(state, "CheckBox", StyleBoxEmpty.new())
	_theme.set_icon("unchecked", "CheckBox", _check_icon(false))
	_theme.set_icon("checked", "CheckBox", _check_icon(true))
	_theme.set_color("font_color", "CheckBox", TEXT)
	_theme.set_color("font_pressed_color", "CheckBox", TEXT)
	_theme.set_stylebox("normal", "LineEdit", box(WELL, 5, 9))
	_theme.set_stylebox("focus", "LineEdit", outline(PICKED, 5))
	var track: StyleBoxFlat = box(WELL, 3, 0)
	track.content_margin_top = 3.0
	track.content_margin_bottom = 3.0
	_theme.set_stylebox("slider", "HSlider", track)
	_theme.set_stylebox("grabber_area", "HSlider", box(PICKED, 3, 0))
	_theme.set_stylebox("grabber_area_highlight", "HSlider", box(PICKED.lightened(0.2), 3, 0))
	_theme.set_color("font_color", "Label", TEXT)
	_theme.set_stylebox("panel", "TooltipPanel", box(EDGE, 5, 9))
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
				var c: Color = PICKED if edge or on else WELL
				if edge and not on:
					c = MUTED
				img.set_pixel(x, y, c)
	if on:
		for t: int in range(5):
			img.set_pixel(5 + t, 10 + t, ON_PICKED)
			img.set_pixel(5 + t, 11 + t, ON_PICKED)
		for t: int in range(8):
			img.set_pixel(9 + t, 14 - t, ON_PICKED)
			img.set_pixel(9 + t, 15 - t, ON_PICKED)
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


## A window or a menu lying on the city: solid, with a dark edge and a soft shadow.
static func window_box(margin: int = 10) -> StyleBoxFlat:
	var sb: StyleBoxFlat = box(PANEL, 8, margin)
	sb.content_margin_top = float(margin) * 0.8
	sb.content_margin_bottom = float(margin) * 0.8
	sb.border_color = EDGE
	sb.set_border_width_all(2)
	sb.shadow_color = Color(0, 0, 0, 0.28)
	sb.shadow_size = 8
	return sb


## The bars along the top and the bottom of the screen.
static func bar_box(line_at_top: bool) -> StyleBoxFlat:
	var sb: StyleBoxFlat = box(PANEL, 0, 0)
	sb.border_color = EDGE
	sb.border_width_top = 2 if line_at_top else 0
	sb.border_width_bottom = 0 if line_at_top else 2
	return sb


## A small picture button. The words come up under the mouse; `caption` also puts them under the picture.
static func icon_button(icon_id: String, words: String, action: Callable, tip: String, caption: bool = false) -> Button:
	var b: Button = button("", action, tip)
	b.set_meta("label", words)
	var icon: ToolIcon = ToolIcon.create(icon_id, 20.0)
	if caption:
		var col: VBoxContainer = VBoxContainer.new()
		col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_theme_constant_override("separation", 0)
		col.add_child(icon)
		var words_label: Label = label(words, 12)
		words_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(words_label)
		b.add_child(col)
	else:
		icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		b.add_child(icon)
	return b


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
	if font_size >= 16:
		l.add_theme_font_override("font", FONT_BOLD)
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
