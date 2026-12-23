extends RefCounted
## Relaxed-play controls remain available without giving cheats a prominent HUD caption.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(9, 64, 64)
	var panel: CheatPanel = CheatPanel.new()
	panel.setup(world, null, null)
	var button: Button = panel._button
	assert_fn.call(button.get_child(0) is ToolIcon and button.text.is_empty(), "Cheats entry is icon-only, with no persistent caption")
	assert_fn.call(button.offset_right - button.offset_left <= 32.0 and button.offset_bottom - button.offset_top <= 32.0, "Cheats entry is at most 32 by 32 pixels")
	assert_fn.call(str(button.get_meta("label")) == "Cheats" and not panel.is_open(), "Cheats entry has an identifiable label and starts closed")
	button.pressed.emit()
	assert_fn.call(panel.is_open() and not world.cheats.used and not world.cheats.any_on(), "Opening the cheats does not activate any cheat")
	button.pressed.emit()
	assert_fn.call(not panel.is_open(), "The same small entry closes the cheats")
	panel.free()
