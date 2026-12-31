class_name UiTheme
extends RefCounted
## Style B: translucent charcoal by day and deeper graphite by night.
## Amber marks selection, with Space Grotesk labels and live colour-mode cross-fading.
## Semantic map and accessibility colours are independent of the UI accent.

const LIGHT_PANEL: Color = Color("#262824")
const DARK_PANEL: Color = Color("#141719")
const LIGHT_WINDOW: Color = Color("#282B27")
const DARK_WINDOW: Color = Color("#171A1C")
const LIGHT_CARD: Color = Color("#353831")
const DARK_CARD: Color = Color("#25292B")
const LIGHT_INK: Color = Color("#F3F1EB")
const DARK_INK: Color = Color("#ECEDE8")
const DARK_HEADLINE: Color = Color("#F7F5EE")
const LIGHT_QUIET: Color = Color("#C0C1B9")
const DARK_QUIET: Color = Color("#B1B8B9")
const LIGHT_AMBER: Color = Color("#E8B768")
const DARK_AMBER: Color = Color("#DFA45B")
const LIGHT_AMBER_TEXT: Color = Color("#E8B768")
const DARK_AMBER_TEXT: Color = Color("#F1C784")
const LIGHT_HOVER: Color = Color(0.91, 0.72, 0.41, 0.14)
const DARK_HOVER: Color = Color(0.87, 0.64, 0.36, 0.20)
const DARK_HOVER_TEXT: Color = Color("#FFE0AB")
const LIGHT_GOOD: Color = Color("#76D7A0")
const DARK_GOOD: Color = Color("#5FD39A")
const LIGHT_BAD: Color = Color("#FFAA89")
const DARK_BAD: Color = Color("#FF9878")
const LIGHT_HOME: Color = Color("#64D98B")
const DARK_HOME: Color = Color("#3DD67F")
const LIGHT_SHOP: Color = Color("#75B8F0")
const DARK_SHOP: Color = Color("#4A9BFF")
const LIGHT_IND: Color = Color("#E8B768")
const DARK_IND: Color = Color("#FFB524")
const LIGHT_EDGE: Color = Color(0.90, 0.88, 0.80, 0.23)
const DARK_EDGE: Color = Color(1.0, 1.0, 1.0, 0.10)
const DARK_TOP_EDGE: Color = Color(1.0, 1.0, 1.0, 0.18)
const LIGHT_SHADOW: Color = Color(0.0, 0.0, 0.0, 0.35)
const DARK_SHADOW: Color = Color(0.0, 0.0, 0.0, 0.40)

## Blue and orange stay apart for people who can't tell red from green.
const SAFE_GOOD: Color = Color(0.40, 0.70, 1.0)
const SAFE_GOOD_DARK: Color = Color(0.36, 0.68, 1.0)
const SAFE_BAD: Color = Color(1.0, 0.62, 0.24)
const SAFE_BAD_DARK: Color = Color(1.0, 0.56, 0.12)
const DEFAULT_GOOD: Color = LIGHT_GOOD
const DEFAULT_BAD: Color = LIGHT_BAD

## Shared logical-pixel typography and spacing. These preserve the existing
## Style B values; replace them here when the next design is approved.
const FONT_BADGE: int = 10
const FONT_TINY: int = 11
const FONT_CAPTION: int = 12
const FONT_SMALL: int = 13
const FONT_BODY: int = 14
const FONT_EMPHASIS: int = 15
const FONT_SECTION: int = 16
const FONT_SUBHEADING: int = 17
const FONT_HEADING: int = 18
const FONT_HEADING_LARGE: int = 19
const FONT_TITLE_SMALL: int = 20
const FONT_TITLE_MEDIUM: int = 21
const FONT_TITLE: int = 22
const FONT_TITLE_LARGE: int = 24
const FONT_DISPLAY: int = 26
const FONT_HERO: int = 40

const SPACE_0: int = 0
const SPACE_1: int = 1
const SPACE_2: int = 2
const SPACE_3: int = 3
const SPACE_4: int = 4
const SPACE_5: int = 5
const SPACE_6: int = 6
const SPACE_7: int = 7
const SPACE_8: int = 8
const SPACE_10: int = 10
const SPACE_12: int = 12
const SPACE_14: int = 14
const SPACE_16: int = 16
const SPACE_18: int = 18
const SPACE_20: int = 20
const SPACE_28: int = 28
const BUTTON_PADDING: int = SPACE_12
const WINDOW_PADDING: int = SPACE_16
const DOCK_PADDING: float = float(SPACE_8)
const CLOSE_SIZE: float = 36.0

const RADIUS_START: int = 24
const RADIUS_PANEL: int = 13
const RADIUS_BUTTON: int = 9
const RADIUS_CARD: int = 14
const SCREEN_EDGE: float = 14.0

## Room taken by the bar at the top and the dock at the bottom.
const TOP_HEIGHT: float = 78.0
const DESK_HEIGHT: float = 92.0
const WINDOW_TOP: float = 90.0

const CLEAR: Color = Color(1, 1, 1, 0)
const AMBER: Color = Color("#E8B768")
const WARN: Color = Color("#E8B768")

const FONT_FILE: FontFile = preload("res://assets/fonts/SpaceGrotesk-Regular.ttf")
const FONT_BOLD_FILE: FontFile = preload("res://assets/fonts/SpaceGrotesk-Bold.ttf")
const FROST_SHADER: Shader = preload("res://ui/shaders/frosted_panel.gdshader")

## Live palette tokens updated smoothly whenever dark_blend (0 = light, 1 = dark) changes.
static var dark_blend: float = 0.0
static var is_dark: bool = false
static var colour_blind: bool = false
static var frosted_enabled: bool = true
static var reduce_motion: bool = false

static var PANEL: Color = LIGHT_PANEL
static var WINDOW_BG: Color = LIGHT_WINDOW
static var CARD: Color = LIGHT_CARD
static var BAR_ALPHA: float = 0.80
static var WINDOW_ALPHA: float = 0.95
static var PANEL_LIGHT: Color = Color(1.0, 1.0, 1.0, 0.08)
static var HOVER: Color = LIGHT_HOVER
static var WELL: Color = Color(1.0, 1.0, 1.0, 0.08)
static var HAIRLINE: Color = Color(1.0, 1.0, 1.0, 0.13)
static var EDGE: Color = LIGHT_EDGE
static var TOP_EDGE: Color = LIGHT_EDGE
static var SHADOW: Color = LIGHT_SHADOW
static var PICKED: Color = LIGHT_AMBER
static var ON_PICKED: Color = Color("#20170C")
static var ACCENT: Color = LIGHT_AMBER_TEXT
static var TEXT: Color = LIGHT_INK
static var HEADLINE: Color = LIGHT_INK
static var MUTED: Color = LIGHT_QUIET
static var HOVER_TEXT: Color = LIGHT_AMBER_TEXT
static var GOOD: Color = LIGHT_GOOD
static var BAD: Color = LIGHT_BAD
static var RESIDENTIAL: Color = LIGHT_HOME
static var COMMERCIAL: Color = LIGHT_SHOP
static var INDUSTRIAL: Color = LIGHT_IND

static var FONT: Font
static var FONT_BOLD: Font
static var _theme: Theme
static var _frost_materials: Array[Dictionary] = []
static var _theme_listeners: Array[Callable] = []
# Palette changes only affect semantic colours, not the shared Theme. Walk existing
# controls in small slices; replacing every stylebox invalidates the whole UI.
static var _palette_nodes: Array[Node] = []
static var _previous_good: Color
static var _previous_bad: Color


static func _ensure_fonts() -> void:
	if FONT != null:
		return
	FONT = FONT_FILE
	FONT_BOLD = FONT_BOLD_FILE


static func add_listener(callback: Callable) -> void:
	if not _theme_listeners.has(callback):
		_theme_listeners.append(callback)


static func remove_listener(callback: Callable) -> void:
	_theme_listeners.erase(callback)


static func _notify_listeners() -> void:
	var alive: Array[Callable] = []
	for cb: Callable in _theme_listeners:
		if cb.is_valid():
			cb.call()
			alive.append(cb)
	_theme_listeners = alive


## Sets the theme blend factor (0.0 = daylight charcoal, 1.0 = night graphite) and refreshes live tokens.
static func set_dark_blend(blend: float) -> void:
	var clamped: float = clampf(blend, 0.0, 1.0)
	if is_equal_approx(clamped, dark_blend) and _theme != null:
		return
	dark_blend = clamped
	is_dark = clamped >= 0.5
	_apply_palette()
	_refresh_theme()
	_refresh_frost_materials()
	_notify_listeners()


static func set_dark_mode(dark: bool) -> void:
	set_dark_blend(1.0 if dark else 0.0)


static func set_frosted_panels(on: bool) -> void:
	if frosted_enabled == on:
		return
	frosted_enabled = on
	# Only the frosted backing actually implements blur. Do not rebuild the
	# shared Theme (and every button's layout) when changing its shader.
	_refresh_frost_materials()


static func set_reduce_motion(on: bool) -> void:
	reduce_motion = on


## Switches good/bad colours between green/red and blue/orange in both light and dark modes.
static func set_colour_blind(on: bool, incremental: bool = false, scope: Node = null) -> void:
	if colour_blind == on:
		return
	_previous_good = GOOD
	_previous_bad = BAD
	colour_blind = on
	_apply_palette()
	_palette_nodes.clear()
	if scope == null:
		var tree: SceneTree = Engine.get_main_loop() as SceneTree
		scope = tree.root if tree != null else null
	if scope != null:
		_palette_nodes.append(scope)
	if not incremental:
		while palette_pending():
			step_palette()


static func palette_pending() -> bool:
	return not _palette_nodes.is_empty()


static func step_palette() -> void:
	var began: int = Time.get_ticks_usec()
	var count: int = 0
	while not _palette_nodes.is_empty() and count < 200 and Time.get_ticks_usec() - began < 2000:
		var node: Node = _palette_nodes.pop_back()
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		_palette_nodes.append_array(node.get_children())
		count += 1
		if node is Control:
			var control: Control = node as Control
			for role: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				if control.has_theme_color_override(role):
					var old: Color = control.get_theme_color(role)
					var chosen: Color = _semantic_replacement(old)
					if chosen != old:
						control.add_theme_color_override(role, chosen)
			var tint: Color = _semantic_replacement(control.modulate)
			if tint != control.modulate:
				control.modulate = tint
			# Custom chart draw methods read the live palette rather than label overrides.
			if control.has_method("_draw") and control.is_visible_in_tree():
				control.queue_redraw()


static func _semantic_replacement(old: Color) -> Color:
	if old.is_equal_approx(_previous_good):
		return GOOD
	if old.is_equal_approx(_previous_bad):
		return BAD
	return old


static func _apply_palette() -> void:
	var t: float = dark_blend
	PANEL = LIGHT_PANEL.lerp(DARK_PANEL, t)
	WINDOW_BG = LIGHT_WINDOW.lerp(DARK_WINDOW, t)
	CARD = LIGHT_CARD.lerp(DARK_CARD, t)
	BAR_ALPHA = lerpf(0.80, 0.85, t)
	WINDOW_ALPHA = 0.95
	TEXT = LIGHT_INK.lerp(DARK_INK, t)
	HEADLINE = LIGHT_INK.lerp(DARK_HEADLINE, t)
	MUTED = LIGHT_QUIET.lerp(DARK_QUIET, t)
	WELL = Color(LIGHT_INK, 0.07).lerp(Color(1.0, 1.0, 1.0, 0.09), t)
	PANEL_LIGHT = WELL
	HAIRLINE = Color(LIGHT_INK, 0.11).lerp(Color(1.0, 1.0, 1.0, 0.12), t)
	EDGE = LIGHT_EDGE.lerp(DARK_EDGE, t)
	TOP_EDGE = LIGHT_EDGE.lerp(DARK_TOP_EDGE, t)
	SHADOW = LIGHT_SHADOW.lerp(DARK_SHADOW, t)
	PICKED = LIGHT_AMBER.lerp(DARK_AMBER, t)
	ON_PICKED = Color("#20170C")
	ACCENT = LIGHT_AMBER_TEXT.lerp(DARK_AMBER_TEXT, t)
	HOVER = LIGHT_HOVER.lerp(DARK_HOVER, t)
	HOVER_TEXT = LIGHT_AMBER_TEXT.lerp(DARK_HOVER_TEXT, t)
	if colour_blind:
		GOOD = SAFE_GOOD.lerp(SAFE_GOOD_DARK, t)
		BAD = SAFE_BAD.lerp(SAFE_BAD_DARK, t)
	else:
		GOOD = LIGHT_GOOD.lerp(DARK_GOOD, t)
		BAD = LIGHT_BAD.lerp(DARK_BAD, t)
	RESIDENTIAL = LIGHT_HOME.lerp(DARK_HOME, t)
	COMMERCIAL = LIGHT_SHOP.lerp(DARK_SHOP, t)
	INDUSTRIAL = LIGHT_IND.lerp(DARK_IND, t)


static func get_theme() -> Theme:
	_ensure_fonts()
	if _theme == null:
		_theme = Theme.new()
		_apply_palette()
		_refresh_theme()
	return _theme


static func _refresh_theme() -> void:
	if _theme == null:
		return
	_theme.default_font = FONT
	_theme.default_font_size = FONT_BODY
	_theme.set_stylebox("panel", "PanelContainer", window_box())
	for type_name: String in ["Panel", "PopupPanel"]:
		_theme.set_stylebox("panel", type_name, window_box())
	for type_name: String in ["Button", "OptionButton", "ColorPickerButton"]:
		_theme.set_stylebox("normal", type_name, box(WELL, RADIUS_BUTTON, BUTTON_PADDING))
		_theme.set_stylebox("hover", type_name, box(HOVER, RADIUS_BUTTON, BUTTON_PADDING))
		_theme.set_stylebox("pressed", type_name, box(PICKED, RADIUS_BUTTON, BUTTON_PADDING))
		_theme.set_stylebox("hover_pressed", type_name, box(PICKED.lightened(0.08), RADIUS_BUTTON, BUTTON_PADDING))
		_theme.set_stylebox("disabled", type_name, box(Color(TEXT, 0.04), RADIUS_BUTTON, BUTTON_PADDING))
		_theme.set_stylebox("focus", type_name, focus_ring(RADIUS_BUTTON))
		_theme.set_color("font_color", type_name, TEXT)
		_theme.set_color("font_hover_color", type_name, HOVER_TEXT)
		_theme.set_color("font_pressed_color", type_name, ON_PICKED)
		_theme.set_color("font_hover_pressed_color", type_name, ON_PICKED)
		_theme.set_color("font_disabled_color", type_name, Color(MUTED, 0.6))
		_theme.set_color("font_focus_color", type_name, TEXT)
	# Explicitly theme mirrored drop-downs rather than falling back to engine grey.
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		_theme.set_stylebox(state + "_mirrored", "OptionButton", _theme.get_stylebox(state, "OptionButton"))
	_theme.set_stylebox("embedded_border", "Window", window_box())
	_theme.set_stylebox("embedded_unfocused_border", "Window", window_box())
	_theme.set_color("title_color", "Window", TEXT)
	_theme.set_stylebox("panel", "TabContainer", StyleBoxEmpty.new())
	_theme.set_stylebox("tab_selected", "TabContainer", box(PICKED, RADIUS_BUTTON, BUTTON_PADDING))
	_theme.set_stylebox("tab_unselected", "TabContainer", box(WELL, RADIUS_BUTTON, BUTTON_PADDING))
	_theme.set_stylebox("tab_hovered", "TabContainer", box(HOVER, RADIUS_BUTTON, BUTTON_PADDING))
	_theme.set_color("font_selected_color", "TabContainer", ON_PICKED)
	_theme.set_color("font_unselected_color", "TabContainer", TEXT)
	_theme.set_color("font_hovered_color", "TabContainer", HOVER_TEXT)
	_theme.set_color("font_disabled_color", "TabContainer", MUTED)
	_theme.set_stylebox("tab_disabled", "TabContainer", box(Color(TEXT, 0.04), RADIUS_BUTTON, BUTTON_PADDING))
	_theme.set_stylebox("tab_focus", "TabContainer", focus_ring(RADIUS_BUTTON))
	_theme.set_stylebox("tabbar_background", "TabContainer", box(CLEAR, RADIUS_BUTTON, 0))
	_theme.set_stylebox("panel", "PopupMenu", window_box())
	_theme.set_stylebox("hover", "PopupMenu", box(HOVER, 8, 8))
	_theme.set_color("font_color", "PopupMenu", TEXT)
	_theme.set_color("font_hover_color", "PopupMenu", HOVER_TEXT)
	_theme.set_color("font_disabled_color", "PopupMenu", Color(MUTED, 0.6))
	_theme.set_color("font_accelerator_color", "PopupMenu", MUTED)
	_theme.set_color("font_separator_color", "PopupMenu", MUTED)
	for type_name: String in ["CheckBox", "PopupMenu"]:
		for on: bool in [false, true]:
			var key: String = "checked" if on else "unchecked"
			_theme.set_icon(key, type_name, _check_icon(on))
			_theme.set_icon(key + "_disabled", type_name, _check_icon(on, true))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		_theme.set_stylebox(state, "CheckButton", StyleBoxEmpty.new())
	_theme.set_stylebox("focus", "CheckButton", focus_ring(RADIUS_BUTTON))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		_theme.set_color(state, "CheckButton", TEXT)
	_theme.set_color("font_disabled_color", "CheckButton", Color(MUTED, 0.6))
	for on: bool in [false, true]:
		var key: String = "checked" if on else "unchecked"
		for disabled: bool in [false, true]:
			var state: String = key + ("_disabled" if disabled else "")
			_theme.set_icon(state, "CheckButton", _switch_icon(on, disabled))
			_theme.set_icon(state + "_mirrored", "CheckButton", _switch_icon(on, disabled, true))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		_theme.set_stylebox(state, "CheckBox", StyleBoxEmpty.new())
	_theme.set_stylebox("focus", "CheckBox", focus_ring(RADIUS_BUTTON))
	_theme.set_color("font_color", "CheckBox", TEXT)
	_theme.set_color("font_hover_color", "CheckBox", TEXT)
	_theme.set_color("font_pressed_color", "CheckBox", TEXT)
	_theme.set_color("font_hover_pressed_color", "CheckBox", TEXT)
	_theme.set_color("font_focus_color", "CheckBox", TEXT)
	_theme.set_color("font_disabled_color", "CheckBox", Color(MUTED, 0.6))
	_theme.set_stylebox("normal", "LineEdit", box(WELL, RADIUS_BUTTON, 10))
	_theme.set_stylebox("focus", "LineEdit", focus_ring(RADIUS_BUTTON))
	_theme.set_color("font_color", "LineEdit", TEXT)
	_theme.set_stylebox("read_only", "LineEdit", box(WELL, RADIUS_BUTTON, 10))
	_theme.set_color("font_uneditable_color", "LineEdit", MUTED)
	_theme.set_color("font_placeholder_color", "LineEdit", MUTED)
	_theme.set_color("caret_color", "LineEdit", PICKED)
	_theme.set_color("selection_color", "LineEdit", PICKED)
	_theme.set_color("font_selected_color", "LineEdit", ON_PICKED)
	_theme.set_color("clear_button_color", "LineEdit", MUTED)
	_theme.set_color("clear_button_color_pressed", "LineEdit", PICKED)
	for direction: String in ["up", "down"]:
		for state: String in ["", "_hovered", "_pressed", "_disabled"]:
			var ink: Color = PICKED if state == "_pressed" else (HOVER if state == "_hovered" else WELL)
			_theme.set_stylebox(direction + "_background" + state, "SpinBox", box(ink, 3, 0))
		for state: String in ["", "_hover", "_pressed", "_disabled"]:
			_theme.set_color(direction + state + "_icon_modulate", "SpinBox", ON_PICKED if state == "_pressed" else MUTED)
	_theme.set_stylebox("background", "ProgressBar", box(WELL, 5, 0))
	_theme.set_stylebox("fill", "ProgressBar", box(PICKED, 5, 0))
	_theme.set_color("font_color", "ProgressBar", TEXT)
	_theme.set_color("font_outline_color", "ProgressBar", PANEL)
	_theme.set_constant("outline_size", "ProgressBar", 3)
	var track: StyleBoxFlat = box(HAIRLINE, 3, 0)
	track.content_margin_top = 3.0
	track.content_margin_bottom = 3.0
	_theme.set_stylebox("slider", "HSlider", track)
	_theme.set_stylebox("grabber_area", "HSlider", box(PICKED, 3, 0))
	_theme.set_stylebox("grabber_area_highlight", "HSlider", box(PICKED.lightened(0.12), 3, 0))
	_theme.set_icon("grabber", "HSlider", _slider_thumb(PICKED))
	_theme.set_icon("grabber_highlight", "HSlider", _slider_thumb(PICKED.lightened(0.12)))
	_theme.set_icon("grabber_disabled", "HSlider", _slider_thumb(Color(MUTED, 0.6)))
	_theme.set_color("font_color", "Label", TEXT)
	for kind: String in ["HSeparator", "VSeparator"]:
		var line: StyleBoxLine = StyleBoxLine.new()
		line.color = HAIRLINE
		line.vertical = kind == "VSeparator"
		_theme.set_stylebox("separator", kind, line)
	for bar: String in ["VScrollBar", "HScrollBar"]:
		_theme.set_stylebox("scroll", bar, box(CLEAR, 3, 3))
		_theme.set_stylebox("grabber", bar, box(Color(TEXT, 0.22), 3, 3))
		_theme.set_stylebox("grabber_highlight", bar, box(Color(TEXT, 0.36), 3, 3))
		_theme.set_stylebox("grabber_pressed", bar, box(Color(TEXT, 0.48), 3, 3))
	_theme.set_stylebox("panel", "TooltipPanel", box(Color(PANEL, 0.96), 10, 10))
	_theme.set_color("font_color", "TooltipLabel", TEXT)


static func _check_icon(on: bool, disabled: bool = false) -> ImageTexture:
	var n: int = 20
	var img: Image = Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y: int in range(n):
		for x: int in range(n):
			var dx: float = maxf(absf(float(x) - 9.5) - 6.5, 0.0)
			var dy: float = maxf(absf(float(y) - 9.5) - 6.5, 0.0)
			var d: float = sqrt(dx * dx + dy * dy)
			if d < 3.0:
				var edge: bool = d > 1.3
				var c: Color = PICKED if on else (MUTED if edge else WELL)
				img.set_pixel(x, y, c)
	if on:
		for t: int in range(5):
			img.set_pixel(5 + t, 10 + t, ON_PICKED)
			img.set_pixel(5 + t, 11 + t, ON_PICKED)
		for t: int in range(8):
			img.set_pixel(9 + t, 14 - t, ON_PICKED)
			img.set_pixel(9 + t, 15 - t, ON_PICKED)
	if disabled:
		for y: int in range(n):
			for x: int in range(n):
				var c: Color = img.get_pixel(x, y)
				img.set_pixel(x, y, Color(c, c.a * 0.45))
	return ImageTexture.create_from_image(img)


## Programmatic original icons keep switch and slider states consistent with the palette.
static func _switch_icon(on: bool, disabled: bool, mirrored: bool = false) -> ImageTexture:
	var img: Image = Image.create(36, 20, false, Image.FORMAT_RGBA8)
	var dot_x: float = 25.5 if on != mirrored else 9.5
	for y: int in range(20):
		for x: int in range(36):
			var p: Vector2 = Vector2(float(x), float(y))
			var center: Vector2 = Vector2(clampf(p.x, 9.5, 25.5), 9.5)
			var d: float = p.distance_to(center)
			var ink: Color = Color.TRANSPARENT
			if d <= 9.5:
				ink = PICKED if on else (MUTED if d >= 8.0 else CARD)
			if p.distance_to(Vector2(dot_x, 9.5)) <= 6.5:
				ink = ON_PICKED if on else TEXT
			if disabled:
				ink.a *= 0.45
			img.set_pixel(x, y, ink)
	return ImageTexture.create_from_image(img)


static func _slider_thumb(tint: Color) -> ImageTexture:
	var img: Image = Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y: int in range(16):
		for x: int in range(16):
			if Vector2(x, y).distance_to(Vector2(7.5, 7.5)) <= 7.5:
				img.set_pixel(x, y, tint)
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


## A large window (City Hall, Settings, etc.): opaque enough for comfortable reading.
static func window_box(margin: int = WINDOW_PADDING) -> StyleBoxFlat:
	var sb: StyleBoxFlat = box(Color(WINDOW_BG, WINDOW_ALPHA if frosted_enabled else 0.97), RADIUS_PANEL, margin)
	sb.border_color = EDGE
	sb.set_border_width_all(1)
	sb.shadow_color = SHADOW
	sb.shadow_size = int(lerpf(16.0, 24.0, dark_blend))
	sb.shadow_offset = Vector2(0.0, lerpf(12.0, 18.0, dark_blend))
	return sb


## Floating panel backing with shadow and padding (frost shader is attached separately via apply_frost).
static func dock_box(radius: int = RADIUS_PANEL, margin: float = DOCK_PADDING) -> StyleBoxFlat:
	var sb: StyleBoxFlat = box(Color(PANEL, BAR_ALPHA if frosted_enabled else 0.97), radius, 0)
	sb.set_content_margin_all(margin)
	sb.border_color = EDGE
	sb.set_border_width_all(1)
	sb.shadow_color = SHADOW
	sb.shadow_size = int(lerpf(14.0, 22.0, dark_blend))
	sb.shadow_offset = Vector2(0.0, lerpf(10.0, 16.0, dark_blend))
	return sb


## Attaches a full-bleed frosted-glass blur shader behind a PanelContainer.
## For flush alignment, pass a StyleBoxFlat with 0 content margins on `panel` and put padding
## on a MarginContainer inside (see `frosted_card()`).
static func apply_frost(panel: PanelContainer, radius: int = RADIUS_PANEL, is_window: bool = false) -> void:
	var existing: Node = panel.get_node_or_null("FrostBacking")
	if existing != null:
		return
	var backing: ColorRect = ColorRect.new()
	backing.name = "FrostBacking"
	backing.show_behind_parent = true
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backing.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	backing.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = FROST_SHADER
	mat.set_shader_parameter("corner_radius", float(radius))
	mat.set_shader_parameter("border_width", 1.0)
	backing.material = mat
	panel.add_child(backing)
	panel.move_child(backing, 0)
	var backing_ref: WeakRef = weakref(backing)
	var panel_ref: WeakRef = weakref(panel)
	var sync_size: Callable = func() -> void:
		var b: Control = backing_ref.get_ref() as Control
		var p: Control = panel_ref.get_ref() as Control
		if b != null and p != null:
			mat.set_shader_parameter("rect_size", p.size)
	panel.resized.connect(sync_size)
	var entry: Dictionary = {"mat": mat, "panel": panel, "radius": radius, "window": is_window}
	_frost_materials.append(entry)
	_update_frost_entry(entry)
	sync_size.call_deferred()


## Wraps `child` in a MarginContainer inside a zero-margin frosted PanelContainer so the blur,
## rounded corners, 1 px border and drop shadow align flush with the panel edges.
static func make_frosted_panel(pad_left: float, pad_top: float, pad_right: float, pad_bottom: float, radius: int = RADIUS_PANEL, is_window: bool = false) -> Array:
	var panel: PanelContainer = PanelContainer.new()
	panel.theme = get_theme()
	var sb: StyleBoxFlat = dock_box(radius, 0.0)
	panel.add_theme_stylebox_override("panel", sb)
	apply_frost(panel, radius, is_window)
	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", int(pad_left))
	margin.add_theme_constant_override("margin_top", int(pad_top))
	margin.add_theme_constant_override("margin_right", int(pad_right))
	margin.add_theme_constant_override("margin_bottom", int(pad_bottom))
	panel.add_child(margin)
	return [panel, margin]


static func _update_frost_entry(entry: Dictionary) -> void:
	var mat: ShaderMaterial = entry["mat"] as ShaderMaterial
	var panel: PanelContainer = entry["panel"] as PanelContainer
	if not is_instance_valid(panel) or mat == null:
		return
	var is_win: bool = bool(entry["window"])
	var alpha: float = (WINDOW_ALPHA if is_win else BAR_ALPHA) if frosted_enabled else 0.97
	var base: Color = WINDOW_BG if is_win else PANEL
	mat.set_shader_parameter("panel_color", Color(base.r, base.g, base.b, alpha))
	mat.set_shader_parameter("border_color", EDGE)
	mat.set_shader_parameter("top_edge_color", TOP_EDGE)
	mat.set_shader_parameter("blur_radius", 22.0)
	mat.set_shader_parameter("blur_strength", 1.0 if frosted_enabled else 0.0)
	mat.set_shader_parameter("saturation", lerpf(1.3, 1.1, dark_blend))
	var sb: StyleBoxFlat = panel.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		var copy: StyleBoxFlat = sb.duplicate() as StyleBoxFlat
		copy.bg_color = Color(base.r, base.g, base.b, 0.0 if frosted_enabled else 0.97)
		copy.border_color = Color.TRANSPARENT if frosted_enabled else EDGE
		copy.shadow_color = SHADOW
		copy.shadow_size = int(lerpf(12.0, 20.0, dark_blend))
		copy.shadow_offset = Vector2(0.0, lerpf(8.0, 14.0, dark_blend))
		panel.add_theme_stylebox_override("panel", copy)


static func _refresh_frost_materials() -> void:
	var alive: Array[Dictionary] = []
	for entry: Dictionary in _frost_materials:
		if is_instance_valid(entry["panel"]):
			_update_frost_entry(entry)
			alive.append(entry)
	_frost_materials = alive


## The old top-bar stylebox (kept for any legacy caller).
static func bar_box() -> StyleBoxFlat:
	var sb: StyleBoxFlat = box(Color(PANEL, BAR_ALPHA), 0, 0)
	sb.border_color = HAIRLINE
	sb.border_width_bottom = 1
	return sb


## Active HUD tools use a warm tinted surface and an unmistakable amber outline.
static func hud_selection(hovered: bool = false) -> StyleBoxFlat:
	var sb: StyleBoxFlat = box(Color(PICKED, 0.24 if hovered else 0.16), RADIUS_BUTTON, 0)
	sb.border_color = PICKED
	sb.set_border_width_all(2)
	sb.shadow_color = Color(PICKED, 0.25)
	sb.shadow_size = 5
	return sb


static func flat(b: Button, margin: int = 0) -> void:
	b.add_theme_stylebox_override("normal", box(CLEAR, RADIUS_BUTTON, margin))
	b.add_theme_stylebox_override("disabled", box(CLEAR, RADIUS_BUTTON, margin))


static func icon_button(icon_id: String, words: String, action: Callable, tip: String, caption: bool = false, icon_size: float = 22.0) -> Button:
	var b: Button = button("", action, tip)
	b.set_meta("label", words)
	var icon: ToolIcon = ToolIcon.create(icon_id, icon_size)
	if caption:
		var col: VBoxContainer = VBoxContainer.new()
		col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_theme_constant_override("separation", SPACE_2)
		col.add_child(icon)
		var words_label: Label = label(words, FONT_CAPTION)
		words_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(words_label)
		b.add_child(col)
	else:
		icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		b.add_child(icon)
	return b


## A floating button styled with Daylight surface + optional hover/press motion.
static func dock_button(b: Button, radius: int = RADIUS_PANEL) -> void:
	for state: String in ["normal", "disabled"]:
		b.add_theme_stylebox_override(state, dock_box(radius, 6.0))
	var over: StyleBoxFlat = dock_box(radius, 6.0)
	over.bg_color = Color(PANEL.lerp(PICKED, 0.12), BAR_ALPHA if frosted_enabled else 0.97)
	b.add_theme_stylebox_override("hover", over)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", HOVER_TEXT)
	attach_motion(b, true)


## Hover rise (3 px, 120 ms ease-out) and press scale (97%, 60 ms). Respects reduce_motion.
static func attach_motion(control: Control, lift: bool = true) -> void:
	if control.has_meta("daylight_motion"):
		return
	control.set_meta("daylight_motion", true)
	var cref: WeakRef = weakref(control)
	var update_pivot: Callable = func() -> void:
		var c: Control = cref.get_ref() as Control
		if c != null:
			c.pivot_offset = c.size * 0.5
	control.resized.connect(update_pivot)
	update_pivot.call_deferred()
	if lift:
		control.mouse_entered.connect(func() -> void:
			var c: Control = cref.get_ref() as Control
			if c == null or reduce_motion or not c.is_inside_tree():
				return
			if c is Button and (c as Button).disabled:
				return
			var tw: Tween = c.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(c, "position:y", float(c.get_meta("rest_y", c.position.y)) - 3.0, 0.12))
		control.mouse_exited.connect(func() -> void:
			var c: Control = cref.get_ref() as Control
			if c == null or not c.is_inside_tree():
				return
			var rest: float = float(c.get_meta("rest_y", c.position.y))
			if reduce_motion:
				c.position.y = rest
				return
			var tw: Tween = c.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(c, "position:y", rest, 0.12))
	if control is BaseButton:
		var bb: BaseButton = control as BaseButton
		bb.button_down.connect(func() -> void:
			var c: Control = cref.get_ref() as Control
			if c == null or reduce_motion or not c.is_inside_tree():
				return
			c.pivot_offset = c.size * 0.5
			var tw: Tween = c.create_tween()
			tw.tween_property(c, "scale", Vector2(0.97, 0.97), 0.06))
		bb.button_up.connect(func() -> void:
			var c: Control = cref.get_ref() as Control
			if c == null or not c.is_inside_tree():
				return
			if reduce_motion:
				c.scale = Vector2.ONE
				return
			var tw: Tween = c.create_tween()
			tw.tween_property(c, "scale", Vector2.ONE, 0.08))


static func close_button(action: Callable) -> Button:
	var b: Button = icon_button("close", "Close", action, "Close (Esc)", false, 18.0)
	flat(b)
	b.custom_minimum_size = Vector2(CLOSE_SIZE, CLOSE_SIZE)
	b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return b


static func outline(color: Color, radius: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = box(Color.TRANSPARENT, radius, 8)
	sb.draw_center = false
	sb.border_color = color
	sb.set_border_width_all(2)
	return sb


## 2 px amber focus ring, 2 px outside the control.
static func focus_ring(radius: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = outline(PICKED, radius + 2)
	sb.expand_margin_left = 2.0
	sb.expand_margin_right = 2.0
	sb.expand_margin_top = 2.0
	sb.expand_margin_bottom = 2.0
	return sb


static func label(text: String, font_size: int = FONT_BODY, color: Color = Color(-1, -1, -1, -1)) -> Label:
	_ensure_fonts()
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	if font_size >= FONT_SECTION:
		l.add_theme_font_override("font", FONT_BOLD)
	else:
		l.add_theme_font_override("font", FONT)
	l.add_theme_color_override("font_color", TEXT if color.r < 0.0 else color)
	return l


static func button(text: String, action: Callable, tip: String = "") -> Button:
	var b: Button = Button.new()
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	return b


static func enable_keyboard(control: Control) -> void:
	control.focus_mode = Control.FOCUS_ALL
	control.add_theme_stylebox_override("focus", focus_ring(RADIUS_BUTTON))
	if control is Button:
		var btn: Button = control as Button
		var keep: Color = btn.get_theme_color("font_color") if btn.has_theme_color_override("font_color") else TEXT
		btn.add_theme_color_override("font_focus_color", keep)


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
