class_name DockTip
extends PanelContainer
## The words that come up over a button at the bottom of the screen. The usual tip opens at the mouse and would cover the other buttons there.

const DELAY: float = 0.35
const GAP: float = 8.0

var _label: Label
var _timer: Timer
var _words: Callable


## `words` gives the text when the mouse rests on the button; an empty text shows nothing.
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
	add_theme_stylebox_override("panel", UiTheme.box(UiTheme.PANEL, 5, 9))
	_label = UiTheme.label("", 13)
	add_child(_label)
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.timeout.connect(open)
	add_child(_timer)


func open() -> void:
	var text: String = str(_words.call())
	var button: Control = get_parent() as Control
	if text.is_empty() or not button.is_visible_in_tree():
		return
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
