class_name TreeOptions
extends HBoxContainer
## The row above the cards while planting trees: single tree, dragged row, or painted small forest.

var _state: ToolState
var _buttons: Dictionary = {}


func setup(state: ToolState) -> void:
	_state = state
	if _buttons.is_empty():
		add_theme_constant_override("separation", UiTheme.SPACE_6)
		add_child(UiTheme.label("Plant trees", UiTheme.FONT_SMALL, UiTheme.MUTED))
		_add("single", "Single tree", "Click to plant one tree.")
		_add("row", "Row", "Drag a line to plant a row of trees.")
		_add("forest", "Small forest", "Hold and paint to plant a small forest.")
	_pick(_state.tree_mode)


func _add(id: String, label: String, tip: String) -> void:
	var b: Button = UiTheme.button(label, func() -> void: _pick(id), tip)
	b.toggle_mode = true
	_buttons[id] = b
	add_child(b)


func _pick(id: String) -> void:
	_state.tree_mode = id
	for key: Variant in _buttons:
		(_buttons[key] as Button).set_pressed_no_signal(str(key) == id)
