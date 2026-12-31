class_name DockTip
extends PanelContainer
## Floating pill tooltip above a bottom-dock button, following Daylight light/dark colours.

const DELAY: float = 0.35
const GAP: float = 10.0

var _label: Label
var _timer: Timer
var _words: Callable


static func attach(button: Button, words: Callable) -> DockTip:
	var tip: DockTip = DockTip.new()
	tip._words = words
	button.add_child(tip)
	button.mouse_entered.connect(tip._wait)
	button.mouse_exited.connect(tip._put_away)
	button.pressed.connect(tip._put_away)
	return tip


func _init() -> void:
	top_level = true
	visible = false
	z_index = 20
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = UiTheme.label("", UiTheme.FONT_SMALL)
	add_child(_label)
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.timeout.connect(open)
	add_child(_timer)
	_restyle()
	UiTheme.add_listener(_restyle)


func _restyle() -> void:
	if not is_instance_valid(self):
		return
	var sb: StyleBoxFlat = UiTheme.dock_box(12, UiTheme.SPACE_0)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	add_theme_stylebox_override("panel", sb)
	if _label != null:
		_label.add_theme_color_override("font_color", UiTheme.TEXT)


func open() -> void:
	var text: String = str(_words.call())
	var button: Control = get_parent() as Control
	if text.is_empty() or not button.is_visible_in_tree():
		return
	_restyle()
	_label.text = text
	size = get_combined_minimum_size()
	var room: float = get_viewport_rect().size.x - size.x - GAP
	var place: Rect2 = button.get_global_rect()
	global_position = Vector2(clampf(place.get_center().x - size.x * 0.5, GAP, maxf(GAP, room)), place.position.y - size.y - GAP - 4.0)
	visible = true


func _wait() -> void:
	_timer.start(DELAY)


func _put_away() -> void:
	_timer.stop()
	visible = false
