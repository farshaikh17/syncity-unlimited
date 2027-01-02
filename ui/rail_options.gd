class_name RailOptions
extends HBoxContainer
## The row above the transit cards when a train line is being drawn: where the track runs. The middle of the road is picked first.

const PLACES: Array[Dictionary] = [
	{"id": "middle", "label": "On the ground", "tip": "Cheapest. Along a road of four lanes or more it takes the middle lanes"},
	{"id": "raised", "label": "Raised", "tip": "Above the street, which keeps all its lanes. The track costs two and a half times as much"},
	{"id": "under", "label": "Underground", "tip": "Out of sight, the street keeps all its lanes. The track costs three times as much"},
]

var _state: ToolState
var _buttons: Dictionary = {}


func setup(state: ToolState) -> void:
	_state = state
	if _buttons.is_empty():
		add_theme_constant_override("separation", UiTheme.SPACE_6)
		add_child(UiTheme.label("Track", UiTheme.FONT_SMALL, UiTheme.MUTED))
		for item: Dictionary in PLACES:
			var id: String = str(item["id"])
			var b: Button = UiTheme.button(str(item["label"]), func() -> void: _pick(id), str(item["tip"]))
			b.toggle_mode = true
			_buttons[id] = b
			add_child(b)
	_pick(_state.rail_place)


func _pick(id: String) -> void:
	_state.rail_place = id
	for key: Variant in _buttons:
		(_buttons[key] as Button).set_pressed_no_signal(str(key) == id)
