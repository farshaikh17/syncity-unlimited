class_name NewsTicker
extends CanvasLayer
## A quiet line along the bottom edge, under the build buttons. One line of news at a time scrolls across it.

const SPEED: float = 70.0
const HEIGHT: float = 40.0
signal history_requested()
signal warnings_requested()

var _world: SimWorld
var _day_night: DayNightController
var _engine: NewsEngine = NewsEngine.new()
var _strip: PanelContainer
var _clip: Control
var _label: Label
var current_line: String = ""
var _tucked: bool = false
var _recorded: bool = false
var _hold: float = 0.0


func setup(p_world: SimWorld, p_day_night: DayNightController) -> void:
	_world = p_world
	_day_night = p_day_night
	_build_ui()
	_engine = NewsEngine.new()
	_next()


func _process(delta: float) -> void:
	if _label == null or not visible or (not _strip.visible and not _tucked):
		return
	if not _recorded:
		_world.history.record_news(_world.month_count, current_line)
		_recorded = true
	_hold += delta
	if UiTheme.reduce_motion or _label.size.x <= _clip.size.x:
		_label.position.x = 0.0
		if _hold >= 12.0:
			_next()
	elif _hold >= 3.0:
		_label.position.x -= SPEED * delta
		if _label.position.x + _label.size.x < 0.0:
			_next()


func set_obscured(on: bool) -> void:
	if _strip != null:
		_strip.visible = not on and not _tucked


## Off the screen (the wheel look reads news from the menu); the city's news is still written down.
func tuck_away() -> void:
	_tucked = true
	if _strip != null:
		_strip.visible = false


func _next() -> void:
	if _world == null:
		return
	current_line = _engine.next_line(_world, _day_night != null and _day_night.is_night())
	_label.text = current_line
	_label.reset_size()
	_label.position.x = 0.0
	_recorded = false
	_hold = 0.0
	_center_line()


func _build_ui() -> void:
	if _strip != null:
		return
	layer = 1
	_strip = PanelContainer.new()
	_strip.theme = UiTheme.get_theme()
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.visible = true
	_strip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_strip.offset_left = BottomToolbar.LEFT_ROOM
	_strip.offset_right = -BottomToolbar.RIGHT_ROOM
	_strip.offset_top = -HEIGHT
	_strip.offset_bottom = 0.0
	_strip.add_theme_stylebox_override("panel", _backing())
	add_child(_strip)
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", UiTheme.SPACE_8)
	_strip.add_child(row)
	var history: Button = UiTheme.button("News", func() -> void: history_requested.emit(), "Open city news and the timeline")
	history.custom_minimum_size = Vector2(64, 32)
	UiTheme.enable_keyboard(history)
	row.add_child(history)
	var warnings: Button = UiTheme.button("Warnings", func() -> void: warnings_requested.emit(), "Review warnings and jump to their location")
	warnings.name = "Warnings"
	warnings.custom_minimum_size.y = 32
	UiTheme.enable_keyboard(warnings)
	row.add_child(warnings)
	_clip = Control.new()
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clip.custom_minimum_size = Vector2(0, HEIGHT - 4.0)
	row.add_child(_clip)
	_label = UiTheme.label("", UiTheme.FONT_CAPTION)
	_label.add_theme_constant_override("outline_size", 0)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.add_child(_label)
	_clip.resized.connect(_center_line)
	UiTheme.add_listener(_restyle)
	tree_exiting.connect(func() -> void: UiTheme.remove_listener(_restyle))
	_restyle()


func _center_line() -> void:
	if _label != null:
		_label.position.y = maxf(0.0, floorf((_clip.size.y - _label.size.y) * 0.5))


## The backing is a per-control override, so refresh it as well as the shared font
## and foreground whenever the player changes the palette.
func _restyle() -> void:
	_strip.add_theme_stylebox_override("panel", _backing())
	_label.theme_type_variation = &"PremiumMedium"
	_label.add_theme_font_size_override("font_size", UiTheme.FONT_TINY)
	_label.reset_size()
	_center_line()


## The same premium surface as the other floating HUD panels.
func _backing() -> StyleBoxFlat:
	var glass: StyleBoxFlat = UiTheme.bar_box()
	glass.content_margin_left = UiTheme.ICON_LABEL_GAP
	glass.content_margin_right = UiTheme.ICON_LABEL_GAP
	glass.corner_radius_bottom_left = 0
	glass.corner_radius_bottom_right = 0
	glass.content_margin_top = 2
	glass.content_margin_bottom = 2
	return glass
