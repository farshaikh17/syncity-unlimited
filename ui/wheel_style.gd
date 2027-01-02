class_name WheelStyle
extends RefCounted
## The shared parts of the wheel look (2 January): colours, fonts and boxes.
## Every screen should build from these. See docs/UI-PREMIUM.md.

const CORNER_SMALL: int = 4
const CORNER_BIG: int = 24

static var _medium: Font = load("res://assets/fonts/Barlow-Medium.woff2")
static var _bold: Font = load("res://assets/fonts/Barlow-Bold.woff2")
static var _title: Font = load("res://assets/fonts/BarlowCondensed-Bold.woff2")


static func ground(alpha: float = 0.95) -> Color:
	return Color(0.039, 0.071, 0.125, alpha) if UiTheme.is_dark else Color(0.965, 0.957, 0.937, alpha)


static func ink() -> Color:
	return Color("#FFFFFF") if UiTheme.is_dark else Color("#0A1220")


static func dim() -> Color:
	return Color("#9FB0C8") if UiTheme.is_dark else Color("#4E5B73")


static func accent() -> Color:
	return Color("#28C3D4") if UiTheme.is_dark else Color("#0B7C89")


static func on_accent() -> Color:
	return Color("#04212A") if UiTheme.is_dark else Color("#FFFFFF")


static func wash(alpha: float = 0.09) -> Color:
	return Color(ink(), alpha)


## A flat box. `leaf` gives the two small and two big corners that mark panels in this look.
static func box(color: Color, radius: int = 8, pad: float = 8.0, leaf: bool = false) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	if leaf:
		sb.corner_radius_top_left = CORNER_SMALL
		sb.corner_radius_bottom_right = CORNER_SMALL
		sb.corner_radius_top_right = CORNER_BIG
		sb.corner_radius_bottom_left = CORNER_BIG
	sb.set_content_margin_all(pad)
	sb.anti_aliasing = true
	return sb


static func panel(pad: float = 12.0) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = box(ground(), 8, pad, true)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(0, 6)
	p.add_theme_stylebox_override("panel", sb)
	return p


static func title_font() -> Font:
	return _title


## Plain words are Barlow; titles are capitals in Barlow Condensed.
static func label(text: String, size: int, color: Color, title: bool = false, strong: bool = false) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.uppercase = title
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", _title if title else (_bold if strong else _medium))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


## kind: "main" (the one thing to do), "quiet", "chip" or "chip_on".
static func button(text: String, kind: String = "quiet", size: int = 15) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	var fill: Color = wash()
	var words: Color = ink()
	if kind == "main":
		fill = accent()
		words = on_accent()
	elif kind == "chip":
		fill = ground()
	elif kind == "chip_on":
		fill = ink()
		words = ground(1.0)
	var radius: int = 18 if kind.begins_with("chip") else 8
	for state: String in ["normal", "pressed", "hover", "disabled", "focus"]:
		var color: Color = fill.lerp(words, 0.12) if state in ["hover", "pressed"] else fill
		var sb: StyleBoxFlat = box(color, radius, 6.0)
		sb.content_margin_left = 14.0
		sb.content_margin_right = 14.0
		b.add_theme_stylebox_override(state, sb)
	for name: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(name, words)
	b.add_theme_font_override("font", _bold)
	b.add_theme_font_size_override("font_size", size)
	return b


## A round button: the bubbles, Build, Map and Undo.
static func round_button(b: Button, diameter: float, fill: Color, rim: Color) -> void:
	for state: String in ["normal", "pressed", "hover", "focus", "disabled", "hover_pressed"]:
		var sb: StyleBoxFlat = box(fill.lerp(ink(), 0.12) if state.begins_with("hover") else fill, int(diameter * 0.5), 2.0)
		sb.set_border_width_all(2)
		sb.border_color = rim
		sb.shadow_color = Color(0, 0, 0, 0.3)
		sb.shadow_size = 7
		b.add_theme_stylebox_override(state, sb)
	b.custom_minimum_size = Vector2(diameter, diameter)


## An icon over a short word, centred on a round button.
static func round_face(b: Button, icon_id: String, words: String, color: Color, icon_size: float = 24.0, text_size: int = 11) -> void:
	var old: Node = b.get_node_or_null("Face")
	if old != null:
		b.remove_child(old)
		old.queue_free()
	var face: VBoxContainer = VBoxContainer.new()
	face.name = "Face"
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.alignment = BoxContainer.ALIGNMENT_CENTER
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_theme_constant_override("separation", 0)
	var icon: ToolIcon = ToolIcon.create(icon_id, icon_size, color)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	face.add_child(icon)
	var text: Label = label(words, text_size, color, true)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	face.add_child(text)
	b.add_child(face)
