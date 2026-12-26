class_name NewsTicker
extends CanvasLayer
## A quiet line along the bottom edge, under the build buttons. One line of news at a time scrolls across it.

const SPEED: float = 70.0
const HEIGHT: float = 22.0

var _world: SimWorld
var _day_night: DayNightController
var _engine: NewsEngine = NewsEngine.new()
var _strip: PanelContainer
var _clip: Control
var _label: Label
var current_line: String = ""


func setup(p_world: SimWorld, p_day_night: DayNightController) -> void:
	_world = p_world
	_day_night = p_day_night
	_build_ui()
	_next()


func _process(delta: float) -> void:
	if _label == null or not visible:
		return
	_label.position.x -= SPEED * delta
	if _label.position.x + _label.size.x < 0.0:
		_next()


func _next() -> void:
	if _world == null:
		return
	current_line = _engine.next_line(_world, _day_night != null and _day_night.is_night())
	_label.text = current_line
	_label.reset_size()
	_label.position.x = maxf(_clip.size.x, 600.0)
	_center_line()


func _build_ui() -> void:
	if _strip != null:
		return
	layer = 1
	_strip = PanelContainer.new()
	_strip.theme = UiTheme.get_theme()
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.visible = false
	_strip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_strip.offset_left = BottomToolbar.LEFT_ROOM
	_strip.offset_right = -BottomToolbar.RIGHT_ROOM
	_strip.offset_top = -HEIGHT
	_strip.offset_bottom = 0.0
	_strip.add_theme_stylebox_override("panel", _backing())
	add_child(_strip)
	_clip = Control.new()
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.custom_minimum_size = Vector2(0, HEIGHT - 4.0)
	_strip.add_child(_clip)
	_label = UiTheme.label("", 12)
	_label.add_theme_constant_override("outline_size", 0)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.add_child(_label)
	_clip.resized.connect(_center_line)


func _center_line() -> void:
	if _label != null:
		_label.position.y = maxf(0.0, floorf((_clip.size.y - _label.size.y) * 0.5))


## Dark glass behind the words, so that they can be read over grass, snow and roofs.
func _backing() -> StyleBoxFlat:
	var glass: StyleBoxFlat = UiTheme.box(Color(UiTheme.PANEL, 0.88), 4, 8)
	glass.corner_radius_bottom_left = 0
	glass.corner_radius_bottom_right = 0
	glass.content_margin_top = 2
	glass.content_margin_bottom = 2
	return glass
