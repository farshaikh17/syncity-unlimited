class_name UiTheme
extends RefCounted
## Shared approved premium skin: Obsidian Glass (dark) and Alabaster Daylight (light).
## See docs/UI-PREMIUM.md. Semantic map colours remain separate from the UI accent.
## Semantic map and accessibility colours are independent of the UI accent.

const LIGHT_PANEL: Color = Color("#F6F4EF")
const DARK_PANEL: Color = Color("#0A1220")
const LIGHT_WINDOW: Color = Color("#F6F4EF")
const DARK_WINDOW: Color = Color("#0A1220")
const LIGHT_CARD: Color = Color(0.039, 0.071, 0.125, 0.06)
const DARK_CARD: Color = Color(1, 1, 1, 0.07)
const LIGHT_INK: Color = Color("#0A1220")
const DARK_INK: Color = Color("#FFFFFF")
const DARK_HEADLINE: Color = Color("#FFFFFF")
const LIGHT_QUIET: Color = Color("#4E5B73")
const DARK_QUIET: Color = Color("#9FB0C8")
const LIGHT_AMBER: Color = Color("#0B7C89")
const DARK_AMBER: Color = Color("#28C3D4")
const LIGHT_AMBER_TEXT: Color = Color("#0B7C89")
const DARK_AMBER_TEXT: Color = Color("#28C3D4")
const LIGHT_HOVER: Color = Color(Color("#0F172A"), 0.07)
const DARK_HOVER: Color = Color(1, 1, 1, 0.10)
const DARK_HOVER_TEXT: Color = Color("#FFFFFF")
const LIGHT_GOOD: Color = Color("#059669")
const DARK_GOOD: Color = Color("#34D399")
const LIGHT_BAD: Color = Color("#D14B1F")
const DARK_BAD: Color = Color("#FF9878")
const LIGHT_HOME: Color = Color("#64D98B")
const DARK_HOME: Color = Color("#3DD67F")
const LIGHT_SHOP: Color = Color("#75B8F0")
const DARK_SHOP: Color = Color("#4A9BFF")
const LIGHT_IND: Color = Color("#E8B768")
const DARK_IND: Color = Color("#FFB524")
const LIGHT_EDGE: Color = Color(Color("#0F172A"), 0.08)
const DARK_EDGE: Color = Color(1.0, 1.0, 1.0, 0.10)
const DARK_TOP_EDGE: Color = DARK_EDGE
const LIGHT_SHADOW: Color = Color(Color("#0F172A"), 0.12)
const DARK_SHADOW: Color = Color(0, 0, 0, 0.28)

## Blue and orange stay apart for people who can't tell red from green.
const SAFE_GOOD: Color = Color(0.40, 0.70, 1.0)
const SAFE_GOOD_DARK: Color = Color(0.36, 0.68, 1.0)
const SAFE_BAD: Color = Color(1.0, 0.62, 0.24)
const SAFE_BAD_DARK: Color = Color(1.0, 0.56, 0.12)
const DEFAULT_GOOD: Color = LIGHT_GOOD
const DEFAULT_BAD: Color = LIGHT_BAD

## Shared metrics. Screen-specific legacy sizes remain available while the
## owned screens migrate to the resolution-aware premium metrics below.
const FONT_BADGE: int = 10
const FONT_TINY: int = 11
const FONT_CAPTION: int = 12
const FONT_SMALL: int = 13
const FONT_BODY: int = 13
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
const RADIUS_PANEL: int = 16
const RADIUS_BUTTON: int = 8
const RADIUS_CARD: int = 16
const SCREEN_EDGE: float = 14.0

## Room taken by the bar at the top and the dock at the bottom.
const TOP_HEIGHT: float = 78.0
const DESK_HEIGHT: float = 92.0
const WINDOW_TOP: float = 90.0

const CLEAR: Color = Color(1, 1, 1, 0)
const AMBER: Color = Color("#E8B768")
const WARN: Color = Color("#D97706")

const INTER_FILE: FontFile = preload("res://assets/fonts/Inter.ttf")
const JAKARTA_FILE: FontFile = preload("res://assets/fonts/PlusJakartaSans.ttf")
const RADIUS_RAIL: int = 12
const RADIUS_BADGE: int = 4
const ICON_SIZE: int = 20
const ICON_STROKE: float = 1.5
const WARNING_DOT_SIZE: int = 8
const ROW_GAP: int = 12
const ICON_LABEL_GAP: int = 8
const LIGHT_BASE: Color = Color("#0F172A")
const LIGHT_DISABLED: Color = Color("#85909D")
const DARK_DISABLED: Color = Color("#687482")
const PANEL_SHADOW_CONTACT_LIGHT: Color = Color(LIGHT_BASE, 0.08)
const PANEL_SHADOW_CONTACT_DARK: Color = Color(0, 0, 0, 0.35)
const BAR_SHADOW_CONTACT_LIGHT: Color = Color(LIGHT_BASE, 0.05)
const BAR_SHADOW_CONTACT_DARK: Color = Color(0, 0, 0, 0.30)

## These are physical pixels at the normal interface scale; the existing game
## cancels automatic 1280x720 stretch. Small/Big accessibility scale still applies.
static func premium_metrics(window_size: Vector2) -> Dictionary:
	var compact: bool = window_size.x < 1600.0 or window_size.y < 900.0
	return {"title": 24 if compact else 28, "panel_title": 18 if compact else 20,
		"section": 14 if compact else 15, "body": 13, "caption": 11,
		"outer": 12 if compact else 16, "padding": 16 if compact else 20,
		"top_height": 40 if compact else 44, "rail_width": 48 if compact else 52,
		"drawer_width": 236 if compact else 260, "row_gap": ROW_GAP,
		"icon_gap": ICON_LABEL_GAP, "rail_gap": 12,
		"panel_line_height": 1.25, "section_line_height": 1.35, "caption_line_height": 1.3,
		"title_tracking": 0.06 if is_dark else 0.04}

static func metrics_for_window() -> Dictionary:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	return premium_metrics(Vector2(tree.root.size) if tree != null else Vector2(1366, 768))

const USE_FROST_BACKING: bool = false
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
static var BAR_ALPHA: float = 0.88
static var WINDOW_ALPHA: float = 0.92
static var PANEL_LIGHT: Color = Color(LIGHT_BASE, 0.03)
static var HOVER: Color = LIGHT_HOVER
static var WELL: Color = Color(LIGHT_BASE, 0.03)
static var HAIRLINE: Color = Color(LIGHT_BASE, 0.06)
static var EDGE: Color = LIGHT_EDGE
static var TOP_EDGE: Color = LIGHT_EDGE
static var SHADOW: Color = LIGHT_SHADOW
static var PICKED: Color = LIGHT_AMBER
static var ON_PICKED: Color = Color.WHITE
static var ACCENT: Color = LIGHT_AMBER_TEXT
static var TEXT: Color = LIGHT_INK
static var HEADLINE: Color = LIGHT_INK
static var MUTED: Color = LIGHT_QUIET
static var HOVER_TEXT: Color = LIGHT_INK
static var GOOD: Color = LIGHT_GOOD
static var BAD: Color = LIGHT_BAD
static var RESIDENTIAL: Color = LIGHT_HOME
static var COMMERCIAL: Color = LIGHT_SHOP
static var INDUSTRIAL: Color = LIGHT_IND

static var FONT: Font
static var FONT_MEDIUM: Font
static var FONT_BOLD: Font
static var FONT_NUMBERS: Font
static var DISABLED_TEXT: Color = LIGHT_DISABLED
static var _font_dark: bool = false
static var _font_cache: Dictionary = {}
static var _theme: Theme
static var _frost_materials: Array[Dictionary] = []
static var _theme_listeners: Array[Callable] = []
# Palette changes only affect semantic colours, not the shared Theme. Walk existing
# controls in small slices; replacing every stylebox invalidates the whole UI.
static var _palette_nodes: Array[Node] = []
static var _previous_good: Color
static var _previous_bad: Color


static func _weight(base: FontFile, weight: int, tabular: bool = false) -> FontVariation:
	var face: FontVariation = FontVariation.new()
	face.base_font = base
	face.variation_opentype = {"wght": weight}
	if tabular:
		face.opentype_features = {"tnum": 1}
	return face


static func _ensure_fonts() -> void:
	if FONT != null and _font_dark == is_dark:
		return
	_font_dark = is_dark
	if not _font_cache.has(is_dark):
		# The wheel look (docs/UI-PREMIUM.md): Barlow for words, Barlow Condensed for titles.
		var medium: Font = load("res://assets/fonts/Barlow-Medium.woff2")
		var bold: Font = load("res://assets/fonts/Barlow-Bold.woff2")
		var numbers: FontVariation = FontVariation.new()
		numbers.base_font = medium
		numbers.opentype_features = {"tnum": 1}
		_font_cache[is_dark] = [medium, medium, bold, numbers]
	var faces: Array = _font_cache[is_dark]
	FONT = faces[0]
	FONT_MEDIUM = faces[1]
	FONT_BOLD = faces[2]
	FONT_NUMBERS = faces[3]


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


## Sets the premium palette blend (0 = Alabaster, 1 = Obsidian).
static func set_dark_blend(blend: float) -> void:
	var clamped: float = clampf(blend, 0.0, 1.0)
	if is_equal_approx(clamped, dark_blend) and _theme != null:
		return
	dark_blend = clamped
	is_dark = clamped >= 0.5
	_ensure_fonts()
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
	BAR_ALPHA = 0.96
	WINDOW_ALPHA = 0.97
	TEXT = LIGHT_INK.lerp(DARK_INK, t)
	HEADLINE = LIGHT_INK.lerp(DARK_HEADLINE, t)
	MUTED = LIGHT_QUIET.lerp(DARK_QUIET, t)
	WELL = Color(LIGHT_BASE, 0.03).lerp(Color(1, 1, 1, 0.04), t)
	PANEL_LIGHT = WELL
	HAIRLINE = Color(LIGHT_BASE, 0.06).lerp(Color(1, 1, 1, 0.07), t)
	EDGE = LIGHT_EDGE.lerp(DARK_EDGE, t)
	TOP_EDGE = LIGHT_EDGE.lerp(DARK_TOP_EDGE, t)
	SHADOW = LIGHT_SHADOW.lerp(DARK_SHADOW, t)
	PICKED = LIGHT_AMBER.lerp(DARK_AMBER, t)
	ON_PICKED = Color.WHITE.lerp(Color("#04212A"), t)
	DISABLED_TEXT = LIGHT_DISABLED.lerp(DARK_DISABLED, t)
	ACCENT = LIGHT_AMBER_TEXT.lerp(DARK_AMBER_TEXT, t)
	HOVER = LIGHT_HOVER.lerp(DARK_HOVER, t)
	HOVER_TEXT = LIGHT_INK.lerp(DARK_HOVER_TEXT, t)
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
	# Hundreds of set_* calls would each tell every control in the game to re-theme itself;
	# with a full city open that flooded the engine's message queue. Tell them once at the end.
	_theme.set_block_signals(true)
	_refresh_theme_items()
	_theme.set_block_signals(false)
	_theme.emit_changed()


## An invisible box that keeps a switch or tick box and its words 8 px from the edge of the button.
static func _roomy_empty() -> StyleBoxEmpty:
	var sb: StyleBoxEmpty = StyleBoxEmpty.new()
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb


static func _refresh_theme_items() -> void:
	if _theme == null:
		return
	_theme.default_font = FONT
	_theme.default_font_size = FONT_BODY
	_theme.set_stylebox("panel", "PanelContainer", window_box())
	for type_name: String in ["Panel", "PopupPanel"]:
		_theme.set_stylebox("panel", type_name, window_box())
	for type_name: String in ["Button", "OptionButton", "ColorPickerButton"]:
		_apply_button_states(type_name, "secondary")
	for variant: String in ["PremiumPrimary", "PremiumRail"]:
		_theme.set_type_variation(variant, "Button")
		_apply_button_states(variant, "primary" if variant == "PremiumPrimary" else "rail")
	for variant: String in ["PremiumHeading", "PremiumMedium", "PremiumNumbers"]:
		_theme.set_type_variation(variant, "Label")
		_theme.set_font("font", variant, FONT_BOLD if variant == "PremiumHeading" else (FONT_NUMBERS if variant == "PremiumNumbers" else FONT_MEDIUM))
	for weight: String in ["Regular", "Heading", "Medium"]:
		for role: String in ["Secondary", "Disabled", "Accent"]:
			var variant: String = "Premium" + weight + role
			_theme.set_type_variation(variant, "Label")
			_theme.set_font("font", variant, FONT_BOLD if weight == "Heading" else (FONT_MEDIUM if weight == "Medium" else FONT))
			_theme.set_color("font_color", variant, MUTED if role == "Secondary" else (DISABLED_TEXT if role == "Disabled" else ACCENT))
	_theme.set_constant("separation", "HBoxContainer", ROW_GAP)
	_theme.set_constant("separation", "VBoxContainer", ROW_GAP)
	_theme.set_constant("outline_size", "Label", 0)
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
		_theme.set_stylebox(state, "CheckButton", _roomy_empty())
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
		_theme.set_stylebox(state, "CheckBox", _roomy_empty())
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
	_theme.set_stylebox("panel", "TooltipPanel", box(Color(PANEL, BAR_ALPHA), 10, 10))
	_theme.set_color("font_color", "TooltipLabel", TEXT)


## Every premium button state is generated here; screens choose a role, not colours.
static func _button_ink(role: String, state: String) -> Color:
	if role == "primary":
		return DISABLED_TEXT if state == "disabled" else ON_PICKED
	if role == "rail":
		if state == "disabled":
			return Color(Color("#94A3B8"), 0.45).lerp(Color(Color("#525E6B"), 0.40), dark_blend)
		if state in ["pressed", "hover_pressed"]:
			return ACCENT
		return TEXT if state == "hover" else Color("#334155").lerp(Color("#C8D1DC"), dark_blend)
	if state == "disabled":
		return Color(LIGHT_DISABLED, 0.50).lerp(Color(DARK_DISABLED, 0.45), dark_blend)
	return HOVER_TEXT if state in ["hover", "pressed", "hover_pressed"] else TEXT


static func premium_button_box(role: String, state: String) -> StyleBoxFlat:
	var t: float = dark_blend
	var light: Color = LIGHT_BASE
	var dark: Color = Color.WHITE
	var border: Color = CLEAR
	var fill: Color = CLEAR
	var shadow: Color = CLEAR
	var shadow_size: int = 0
	var shadow_y: float = 0.0
	var active: bool = state in ["pressed", "hover_pressed"]
	if role == "primary":
		if state == "disabled":
			fill = Color(light, 0.06).lerp(Color(dark, 0.06), t)
			border = Color(light, 0.06).lerp(Color(dark, 0.05), t)
		elif active:
			fill = ACCENT.lerp(ON_PICKED, 0.22)
		elif state == "hover":
			fill = ACCENT.lerp(Color.WHITE, 0.18)
		else:
			fill = ACCENT
	elif role == "rail":
		if active:
			fill = Color(LIGHT_AMBER, 0.12).lerp(Color(DARK_AMBER, 0.16), t)
			border = CLEAR.lerp(Color(DARK_AMBER, 0.35), t)
			shadow = Color(LIGHT_AMBER, 0.20).lerp(CLEAR, t)
			shadow_size = roundi(lerpf(6, 0, t)); shadow_y = lerpf(2, 0, t)
		elif state == "hover":
			fill = Color(light, 0.06).lerp(Color(dark, 0.08), t)
	else:
		# Quiet buttons: a faint wash, no outline.
		if state == "disabled":
			fill = Color(light, 0.04).lerp(Color(dark, 0.04), t)
		elif active:
			fill = Color(light, 0.12).lerp(Color(dark, 0.15), t)
		elif state == "hover":
			fill = Color(light, 0.10).lerp(Color(dark, 0.12), t)
		else:
			fill = Color(light, 0.07).lerp(Color(dark, 0.09), t)
	var sb: StyleBoxFlat = box(fill, RADIUS_BUTTON, BUTTON_PADDING)
	sb.border_color = border
	sb.set_border_width_all(1 if border.a > 0 else 0)
	sb.shadow_color = shadow
	sb.shadow_size = shadow_size
	sb.shadow_offset = Vector2(0, shadow_y)
	return sb


static func _apply_button_states(type_name: String, role: String) -> void:
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		_theme.set_stylebox(state, type_name, premium_button_box(role, state))
		var key: String = "font_color" if state == "normal" else "font_" + state + "_color"
		_theme.set_color(key, type_name, _button_ink(role, state))
		var icon_key: String = "icon_normal_color" if state == "normal" else "icon_" + state + "_color"
		_theme.set_color(icon_key, type_name, _button_ink(role, state))
	_theme.set_stylebox("focus", type_name, focus_ring(RADIUS_BUTTON))
	_theme.set_color("font_focus_color", type_name, _button_ink(role, "normal"))
	_theme.set_font("font", type_name, FONT_BOLD if role == "primary" else FONT_MEDIUM)
	_theme.set_font_size("font_size", type_name, int(metrics_for_window()["section"]))


static func premium_button(b: Button, role: String) -> void:
	b.theme = get_theme()
	b.theme_type_variation = &"PremiumPrimary" if role == "primary" else (&"PremiumRail" if role == "rail" else &"")
	attach_motion(b, false)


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


## The two small and two big corners that mark panels in the wheel look.
static func _leaf(sb: StyleBoxFlat) -> void:
	sb.corner_radius_top_left = 4
	sb.corner_radius_bottom_right = 4
	sb.corner_radius_top_right = 24
	sb.corner_radius_bottom_left = 24
	sb.anti_aliasing = true


## A large window (City Hall, Settings, etc.): opaque enough for comfortable reading.
static func window_box(margin: int = WINDOW_PADDING) -> StyleBoxFlat:
	var sb: StyleBoxFlat = box(Color(WINDOW_BG, WINDOW_ALPHA), RADIUS_PANEL, margin)
	_leaf(sb)
	sb.content_margin_top = maxf(sb.content_margin_top, 18.0)
	sb.content_margin_bottom = maxf(sb.content_margin_bottom, 18.0)
	sb.shadow_color = SHADOW
	sb.shadow_size = roundi(lerpf(28.0, 24.0, dark_blend))
	sb.shadow_offset = Vector2(0.0, lerpf(10.0, 8.0, dark_blend))
	return sb


## Floating panel backing with shadow and padding (frost shader is attached separately via apply_frost).
static func dock_box(radius: int = RADIUS_PANEL, margin: float = DOCK_PADDING) -> StyleBoxFlat:
	var sb: StyleBoxFlat = box(Color(PANEL, 0.96), radius, 0)
	_leaf(sb)
	sb.set_content_margin_all(margin)
	sb.shadow_color = SHADOW
	sb.shadow_size = roundi(lerpf(28.0, 24.0, dark_blend))
	sb.shadow_offset = Vector2(0.0, lerpf(10.0, 8.0, dark_blend))
	return sb


## Attaches a full-bleed frosted-glass blur shader behind a PanelContainer.
## For flush alignment, pass a StyleBoxFlat with 0 content margins on `panel` and put padding
## on a MarginContainer inside (see `frosted_card()`).
static func apply_frost(panel: PanelContainer, radius: int = RADIUS_PANEL, is_window: bool = false) -> void:
	# The wheel look (docs/UI-PREMIUM.md) uses plain leaf-cornered surfaces with no outline, so the
	# blurred glass backing is not drawn; panels keep the solid box they were given.
	if not USE_FROST_BACKING:
		return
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
	# A PanelContainer squeezes its children inside the padding; the glass must cover the whole panel.
	panel.sort_children.connect(func() -> void:
		var b: Control = backing_ref.get_ref() as Control
		var p: Control = panel_ref.get_ref() as Control
		if b != null and p != null:
			b.position = Vector2.ZERO
			b.size = p.size)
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
	var alpha: float = WINDOW_ALPHA if is_win else BAR_ALPHA
	var base: Color = WINDOW_BG if is_win else PANEL
	mat.set_shader_parameter("panel_color", Color(base.r, base.g, base.b, alpha))
	mat.set_shader_parameter("border_color", EDGE)
	mat.set_shader_parameter("top_edge_color", EDGE)
	mat.set_shader_parameter("blur_radius", 24.0 if is_win else lerpf(24.0, 20.0, dark_blend))
	mat.set_shader_parameter("blur_strength", 1.0 if frosted_enabled else 0.0)
	mat.set_shader_parameter("saturation", 1.0)
	var sb: StyleBoxFlat = panel.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		var copy: StyleBoxFlat = sb.duplicate() as StyleBoxFlat
		copy.bg_color = Color(base.r, base.g, base.b, 0.0 if frosted_enabled else alpha)
		copy.border_color = Color.TRANSPARENT if frosted_enabled else EDGE
		copy.shadow_color = SHADOW
		copy.shadow_size = roundi(lerpf(28.0, 24.0, dark_blend))
		copy.shadow_offset = Vector2(0.0, lerpf(10.0, 8.0, dark_blend))
		panel.add_theme_stylebox_override("panel", copy)


static func _refresh_frost_materials() -> void:
	var alive: Array[Dictionary] = []
	for entry: Dictionary in _frost_materials:
		if is_instance_valid(entry["panel"]):
			_update_frost_entry(entry)
			alive.append(entry)
	_frost_materials = alive


## Floating topbar/rail surface with compact shadow.
static func bar_box() -> StyleBoxFlat:
	var sb: StyleBoxFlat = dock_box(RADIUS_RAIL, 0)
	sb.shadow_color = Color(LIGHT_BASE, 0.08).lerp(Color(0, 0, 0, 0.22), dark_blend)
	sb.shadow_size = roundi(lerpf(16, 14, dark_blend))
	sb.shadow_offset = Vector2(0, 4)
	return sb


## Active HUD tools use the approved accent tint.
static func hud_selection(hovered: bool = false) -> StyleBoxFlat:
	var sb: StyleBoxFlat = premium_button_box("rail", "hover_pressed" if hovered else "pressed")
	sb.set_content_margin_all(0)
	# Map and legacy HUD controls retain an unmistakable selection outline.
	sb.border_color = PICKED
	sb.set_border_width_all(2)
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
	over.bg_color = Color(PANEL.lerp(PICKED, 0.12), BAR_ALPHA)
	b.add_theme_stylebox_override("hover", over)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", HOVER_TEXT)
	attach_motion(b, true)


## Hover rise (3 px, 120 ms ease-out) and press scale (98%, 60 ms). Respects reduce_motion.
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
			tw.tween_property(c, "scale", Vector2(0.98, 0.98), 0.06))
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
	(b.get_child(0) as ToolIcon).follows_text = true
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


## 2 px accent focus ring, 2 px outside the control.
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
	l.theme = get_theme()
	l.add_theme_font_size_override("font_size", font_size)
	var weight: String = "Heading" if font_size >= FONT_SECTION else "Regular"
	if color.is_equal_approx(MUTED):
		l.theme_type_variation = StringName("Premium" + weight + "Secondary")
	elif color.is_equal_approx(DISABLED_TEXT):
		l.theme_type_variation = StringName("Premium" + weight + "Disabled")
	elif color.is_equal_approx(ACCENT):
		l.theme_type_variation = StringName("Premium" + weight + "Accent")
	else:
		if weight == "Heading":
			l.theme_type_variation = &"PremiumHeading"
		if color.r >= 0.0 and not color.is_equal_approx(TEXT) and not color.is_equal_approx(HEADLINE):
			l.add_theme_color_override("font_color", color)
	# Window and page titles are capitals in Barlow Condensed (docs/UI-PREMIUM.md).
	if font_size >= FONT_TITLE_SMALL and font_size <= FONT_DISPLAY and not _has_digit(text) and text.length() <= 40:
		l.add_theme_font_override("font", WheelStyle.title_font())
		l.uppercase = true
	return l


static func _has_digit(text: String) -> bool:
	for i: int in range(text.length()):
		var c: int = text.unicode_at(i)
		if (c >= 48 and c <= 57) or c == 36 or c == 8377:
			return true
	return false


static func button(text: String, action: Callable, tip: String = "") -> Button:
	var b: Button = Button.new()
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	attach_motion(b, false)
	return b


static func enable_keyboard(control: Control) -> void:
	control.focus_mode = Control.FOCUS_ALL
	control.add_theme_stylebox_override("focus", focus_ring(RADIUS_BUTTON))
	if control is Button and control.theme_type_variation == &"PremiumPrimary":
		control.add_theme_color_override("font_focus_color", ON_PICKED)
	# Premium buttons already have the right focused text colour in the theme.
	if control is Button and not String(control.theme_type_variation).begins_with("Premium"):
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
