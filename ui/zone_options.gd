class_name ZoneOptions
extends HBoxContainer
## The row above the zone cards: whether large zones get their own small streets.

var _world: SimWorld
var _streets: Button


func setup(world: SimWorld) -> void:
	_world = world
	if _streets == null:
		add_theme_constant_override("separation", UiTheme.SPACE_6)
		add_child(UiTheme.label("Small streets inside", UiTheme.FONT_SMALL, UiTheme.MUTED))
		_streets = UiTheme.button("On", _toggle, "Large zones get their own small streets. Off stays off until you switch it on again. Hold Shift to leave them out once.")
		_streets.toggle_mode = true
		add_child(_streets)
	refresh()


func refresh() -> void:
	_streets.set_pressed_no_signal(_world.options.small_streets)
	_streets.text = "On" if _world.options.small_streets else "Off"


func _toggle() -> void:
	_world.options.small_streets = not _world.options.small_streets
	refresh()
