class_name WheelStyle
extends RefCounted
## The shared parts of the wheel look (2 January): colours, fonts and boxes.
## Every screen should build from these. See docs/UI-PREMIUM.md.

const CORNER_SMALL: int = 4
const CORNER_BIG: int = 24

## Spacing rules (docs/UI-PREMIUM.md, "Spacing"). Every screen builds from these; tests/test_ui_spacing.gd checks them.
## Text inside a circle keeps this share of the circle's width clear on each side, measured along the text's own line.
const CIRCLE_CLEAR: float = 0.12
## Text inside a box keeps at least this many pixels from the box's edge (1366x768 and up).
const EDGE_PAD: float = 6.0
## The smallest size a text may be shrunk to before it goes onto more lines instead.
const MIN_TEXT_SIZE: int = 9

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


## The title band of a window: a strip in the accent colour with the title in capitals and a close
## button tinted to match (same as the building card). Returns the band; `band.get_meta("title")`
## is its title Label and `band.get_meta("close")` its close Button. It repaints when dark and
## light change, and can be put at the top of any window.
static func title_band(title: String, close_action: Callable, size: int = 22) -> PanelContainer:
	var band: PanelContainer = PanelContainer.new()
	band.name = "TitleBand"
	var row: HBoxContainer = HBoxContainer.new()
	band.add_child(row)
	var words: Label = label(title, size, on_accent(), true)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.clip_text = true
	words.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(words)
	var close_button: Button = UiTheme.close_button(close_action)
	UiTheme.enable_keyboard(close_button)
	row.add_child(close_button)
	band.set_meta("title", words)
	band.set_meta("close", close_button)
	var paint: Callable = func() -> void:
		if not is_instance_valid(band) or not is_instance_valid(words):
			return
		var strip: StyleBoxFlat = box(accent(), 6, 6.0)
		strip.content_margin_left = 14.0
		strip.corner_radius_top_right = CORNER_BIG - 6
		band.add_theme_stylebox_override("panel", strip)
		words.add_theme_color_override("font_color", on_accent())
		(close_button.get_child(0) as ToolIcon).set_tint(on_accent())
	paint.call()
	UiTheme.add_listener(paint)
	return band


## Put an existing header row (title label and close button) inside the accent title band, in place.
## Call it after `head` is in its parent. The title is turned into capitals in the title font.
static func band_header(head: Control, title: Label, close_button: Button = null) -> PanelContainer:
	var parent: Node = head.get_parent()
	var band: PanelContainer = PanelContainer.new()
	band.name = "TitleBand"
	if parent != null:
		var at: int = head.get_index()
		parent.remove_child(head)
		parent.add_child(band)
		parent.move_child(band, at)
	band.add_child(head)
	title.uppercase = true
	title.add_theme_font_override("font", _title)
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var paint: Callable = func() -> void:
		if not is_instance_valid(band) or not is_instance_valid(title):
			return
		var strip: StyleBoxFlat = box(accent(), 6, 6.0)
		strip.content_margin_left = 14.0
		strip.corner_radius_top_right = CORNER_BIG - 6
		band.add_theme_stylebox_override("panel", strip)
		title.add_theme_color_override("font_color", on_accent())
		if is_instance_valid(close_button) and close_button.get_child_count() > 0:
			(close_button.get_child(0) as ToolIcon).set_tint(on_accent())
	paint.call()
	UiTheme.add_listener(paint)
	return band


## True when a node sits inside a title band (recolouring loops must leave those alone).
static func in_band(n: Node) -> bool:
	var p: Node = n.get_parent()
	while p != null:
		if p.name == &"TitleBand":
			return true
		p = p.get_parent()
	return false

## How wide a line of text may be in a circle of this diameter when its line is `y` away from the middle (its far edge, in pixels):
## the width of the circle there, less the clear room on both sides.
static func circle_room(diameter: float, y: float, clear: float = CIRCLE_CLEAR) -> float:
	var r: float = diameter * 0.5
	var chord: float = 2.0 * sqrt(maxf(0.0, r * r - y * y))
	return maxf(0.0, chord - 2.0 * clear * diameter)


## Lays out lines of text stacked in the middle of a circle so that every line keeps the clear room at its own height. Long names
## go onto two or more lines, then a little smaller; words are never cut. `items`: [{"text", "size", "title", "strong"}] (a "fixed":
## Vector2 item is something that is not text, such as a button, with its own size; "optional": n marks a line that may be left out
## when the rest cannot fit, the highest n first). Returns {"items": the lines kept, "sizes", "widths", "heights", "top", "fits"}.
static func circle_stack(items_in: Array, diameter: float, gap: float = 2.0, clear: float = CIRCLE_CLEAR) -> Dictionary:
	var items: Array = items_in.duplicate()
	while true:
		var result: Dictionary = _stack_try(items, diameter, gap, clear)
		if bool(result["fits"]):
			return result
		var drop: int = -1
		for i: int in items.size():
			var rank: int = int((items[i] as Dictionary).get("optional", 0))
			if rank > 0 and (drop < 0 or rank > int((items[drop] as Dictionary).get("optional", 0))):
				drop = i
		if drop < 0:
			return result
		items.remove_at(drop)
	return {}


static func _stack_try(items: Array, diameter: float, gap: float, clear: float) -> Dictionary:
	var result: Dictionary = {}
	# A little more than the rule is kept in the calculation, so a line that sits a pixel or two lower than counted still passes.
	var safe: float = clear + 0.012
	for scale: float in [1.0, 0.92, 0.85, 0.78, 0.72, 0.66, 0.6]:
		var n: int = items.size()
		var sizes: Array[int] = []
		var widths: Array[float] = []
		var heights: Array[float] = []
		for i: int in n:
			sizes.append(maxi(MIN_TEXT_SIZE, int(round(float((items[i] as Dictionary).get("size", 12)) * scale))))
			widths.append(diameter * (1.0 - 2.0 * safe))
			heights.append(0.0)
		var top: float = 0.0
		for pass_no: int in 4:
			var total: float = 0.0
			for i: int in n:
				heights[i] = _stack_height(items[i] as Dictionary, sizes[i], widths[i])
				total += heights[i] + (gap if i > 0 else 0.0)
			top = -total * 0.5
			var y: float = top
			for i: int in n:
				var far: float = maxf(absf(y), absf(y + heights[i]))
				widths[i] = circle_room(diameter, far, safe)
				y += heights[i] + gap
		# The whole stack must also fit from top to bottom inside the clear room.
		var fits: bool = -2.0 * top <= diameter * (1.0 - 2.0 * safe)
		var y2: float = top
		for i: int in n:
			var item: Dictionary = items[i] as Dictionary
			var far2: float = maxf(absf(y2), absf(y2 + heights[i]))
			var need: float = (item["fixed"] as Vector2).x if item.has("fixed") else _longest_word(item, sizes[i])
			if need > circle_room(diameter, far2, safe) + 0.5:
				fits = false
			y2 += heights[i] + gap
		result = {"items": items, "sizes": sizes, "widths": widths, "heights": heights, "top": top, "fits": fits}
		if fits:
			return result
	return result


static func _font_for(item: Dictionary) -> Font:
	return _title if bool(item.get("title", false)) else (_bold if bool(item.get("strong", false)) else _medium)


static func _shown(item: Dictionary) -> String:
	var text: String = str(item.get("text", ""))
	return text.to_upper() if bool(item.get("title", false)) else text


static func _stack_height(item: Dictionary, size: int, width: float) -> float:
	if item.has("fixed"):
		return (item["fixed"] as Vector2).y
	var font: Font = _font_for(item)
	var wrapped: Vector2 = font.get_multiline_string_size(_shown(item), HORIZONTAL_ALIGNMENT_LEFT, maxf(1.0, width), size)
	return maxf(wrapped.y, font.get_height(size))


static func _longest_word(item: Dictionary, size: int) -> float:
	var font: Font = _font_for(item)
	var longest: float = 0.0
	for word: String in _shown(item).split(" ", false):
		longest = maxf(longest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x)
	return longest


## The biggest size, not over `size`, at which `text` in a title or plain font fits `width` in at most `lines` lines with no word cut.
static func size_to_fit(text: String, size: int, width: float, lines: int, title: bool = false, strong: bool = false) -> int:
	var item: Dictionary = {"text": text, "title": title, "strong": strong}
	var font: Font = _font_for(item)
	for s: int in range(size, MIN_TEXT_SIZE - 1, -1):
		if _longest_word(item, s) > width:
			continue
		var h: float = font.get_multiline_string_size(_shown(item), HORIZONTAL_ALIGNMENT_LEFT, width, s).y
		if h <= font.get_height(s) * float(lines) + 0.5:
			return s
	return MIN_TEXT_SIZE
