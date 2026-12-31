class_name ReshapeOptions
extends HBoxContainer
## The row above the cards while reshaping a road: what goes where the lanes were.

var _state: ToolState
var _buttons: Dictionary = {}


func setup(state: ToolState) -> void:
	_state = state
	if _buttons.is_empty():
		add_theme_constant_override("separation", UiTheme.SPACE_6)
		add_child(UiTheme.label("In the middle", UiTheme.FONT_SMALL, UiTheme.MUTED))
		for id: String in RoadReshape.USES:
			var use: Dictionary = RoadReshape.USES[id] as Dictionary
			_add(id, str(use["label"]), "%s a tile. Takes a lane from each side, except under a flyover" % UiTheme.money(int(use["cost"])))
		_add("open", "Lanes back", "Gives the middle back to cars. Free")
	_pick(_state.middle_use)


func _add(id: String, label: String, tip: String) -> void:
	var b: Button = UiTheme.button(label, func() -> void: _pick(id), tip)
	b.toggle_mode = true
	_buttons[id] = b
	add_child(b)


func _pick(id: String) -> void:
	_state.middle_use = id
	for key: Variant in _buttons:
		(_buttons[key] as Button).set_pressed_no_signal(str(key) == id)
