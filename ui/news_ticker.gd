class_name NewsTicker
extends CanvasLayer
## A thin strip under the top bar. One line of news at a time scrolls across it.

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
	_label.position = Vector2(maxf(_clip.size.x, 600.0), 0.0)


func _build_ui() -> void:
	if _strip != null:
		return
	layer = 1
	_strip = PanelContainer.new()
	_strip.theme = UiTheme.get_theme()
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_strip.offset_left = 10
	_strip.offset_right = -10
	_strip.offset_top = 64
	_strip.offset_bottom = 64.0 + HEIGHT
	var sb: StyleBoxFlat = UiTheme.box(Color(0.05, 0.07, 0.09, 0.78), 6, 6)
	sb.content_margin_top = 1.0
	sb.content_margin_bottom = 1.0
	_strip.add_theme_stylebox_override("panel", sb)
	add_child(_strip)
	_clip = Control.new()
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.custom_minimum_size = Vector2(0, HEIGHT - 4.0)
	_strip.add_child(_clip)
	_label = UiTheme.label("", 13, UiTheme.MUTED.lightened(0.15))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.add_child(_label)
