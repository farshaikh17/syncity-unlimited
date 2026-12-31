extends RefCounted


class TestMenu extends MainMenu:
	func _commit_settings() -> void:
		settings_changed.emit(settings)


static func run(check: Callable) -> void:
	var settings: GameSettings = GameSettings.new()
	check.call(settings.rebind_shortcut(KEY_SPACE, KEY_I), "Pause can be rebound to an unused key")
	check.call(not settings.rebind_shortcut(KEY_X, KEY_I), "Used keys cannot be assigned twice")
	check.call(not settings.rebind_shortcut(KEY_X, KEY_W), "Camera movement keys are reserved")
	check.call(settings.rebind_shortcut(KEY_X, KEY_K) and settings.rebind_shortcut(KEY_Q, KEY_L) and settings.rebind_shortcut(KEY_V, KEY_M), "Build, camera and map controls can be rebound")
	var path: String = "user://test_shortcut_rebinding_%s.json" % Time.get_ticks_usec()
	check.call(settings.save_to_file(path), "Key changes are saved")
	var loaded: GameSettings = GameSettings.new()
	check.call(loaded.load_from_file(path) and loaded.shortcuts == settings.shortcuts, "Key changes survive a reload")
	DirAccess.remove_absolute(path)
	loaded.apply_shortcuts()
	check.call(GameSettings.logical_shortcut(_key(KEY_I)) == KEY_SPACE and GameSettings.logical_shortcut(_key(KEY_SPACE)) == KEY_NONE, "Only the newly bound key activates pause")
	var modified: InputEventKey = _key(KEY_I)
	modified.ctrl_pressed = true
	check.call(GameSettings.logical_shortcut(modified) == KEY_NONE, "Modified key cannot accidentally pause")
	var world: SimWorld = SimWorld.new(42, 16, 16)
	var rig: CameraRig = CameraRig.new()
	var previous_yaw: float = rig._goal_yaw
	rig._unhandled_input(_key(KEY_L))
	check.call(not is_equal_approx(rig._goal_yaw, previous_yaw), "Rebound camera turn changes the real camera goal")
	rig.free()
	var top: TopBar = TopBar.new()
	top.setup(world)
	top.select_speed(1)
	top._unhandled_key_input(_key(KEY_I))
	check.call(top.get_speed() == 0, "The rebound key pauses the actual top bar")
	top._unhandled_key_input(_key(KEY_SPACE))
	check.call(top.get_speed() == 0, "Old pause key does not change speed")
	top._unhandled_key_input(_key(KEY_I))
	check.call(top.get_speed() == 1, "Rebound pause key resumes")
	var ctl: ToolController = ToolController.new()
	ctl.sim_world = world
	var toolbar: BottomToolbar = BottomToolbar.new()
	toolbar.setup(ctl)
	toolbar._unhandled_key_input(_key(KEY_K))
	check.call(ctl.tool_state.mode == ToolState.Mode.BULLDOZE, "Rebound key selects the real bulldozer")
	var views: InfoViewBar = InfoViewBar.new()
	views.setup(null)
	var seen: Array[bool] = []
	views.map_toggle = func() -> void: seen.append(true)
	views._unhandled_key_input(_key(KEY_M))
	views._unhandled_key_input(_key(KEY_V))
	check.call(seen.size() == 1, "The new map key opens the real map path, not the old key")
	var menu: TestMenu = TestMenu.new()
	menu.setup(loaded)
	menu._open("settings")
	menu._open("controls")
	var pick: OptionButton = menu._body.find_child("Shortcut_%d" % KEY_R, true, false) as OptionButton
	check.call(pick != null, "Controls page exposes the contextual rotate shortcut")
	if pick != null:
		var choice: int = pick.get_item_index(KEY_F1)
		pick.item_selected.emit(choice)
		check.call(GameSettings.logical_shortcut(_key(KEY_F1)) == KEY_R, "Changing the real dropdown applies a contextual rotate shortcut")
	for button: Node in menu._body.find_children("*", "Button", true, false):
		if (button as Button).text == "Restore default shortcuts":
			(button as Button).pressed.emit()
			break
	check.call(GameSettings.logical_shortcut(_key(KEY_SPACE)) == KEY_SPACE and GameSettings.logical_shortcut(_key(KEY_I)) == KEY_I, "Restoring defaults restores the original actions")
	menu.free()
	views.free()
	toolbar.free()
	ctl.free()
	top.free()


static func _key(code: Key) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = code
	event.pressed = true
	return event
