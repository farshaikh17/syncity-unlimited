extends RefCounted


static func run(assert_fn: Callable) -> void:
	var menu: MainMenu = MainMenu.new()
	menu.setup(GameSettings.new())
	menu.show_start(true)
	var help: Button = _button(menu, "Help")
	assert_fn.call(help != null and help.focus_mode == Control.FOCUS_ALL, "Menu buttons are keyboard-focusable")
	var focus: StyleBox = help.get_theme_stylebox("focus")
	assert_fn.call(focus is StyleBoxFlat and (focus as StyleBoxFlat).border_width_left > 0, "Menu buttons show a visible keyboard focus outline")
	var go_on: Button = menu._body.find_children("*", "Button", true, false)[0] as Button
	assert_fn.call(go_on.get_theme_color("font_focus_color") == UiTheme.ON_PICKED, "The words on the main button can be read while it has the keyboard focus")
	menu._open("settings")
	var back: Button = _button(menu, "Back")
	assert_fn.call(back != null and back.focus_mode == Control.FOCUS_ALL, "Keyboard focus is enabled on rebuilt menu pages")

	var world: SimWorld = SimWorld.new(21, 64, 64)
	TerrainTools.flatten(world)
	var guide: GuidePanel = GuidePanel.new()
	guide.setup(world, true)
	assert_fn.call(guide._progress.text.contains("0 of 8 complete"), "Guide initially counts zero completed steps")
	world.demand_model.pop_total = 150
	guide._check()
	assert_fn.call(guide._progress.text.contains("1 of 8 complete") and guide.get_step() == 0, "A later completed goal updates the count without skipping the first unfinished step")
	assert_fn.call(guide._button.focus_mode == Control.FOCUS_ALL, "The guide's tool button can be used with the keyboard")
	var hide: Button = _button(guide, "Hide Guide")
	assert_fn.call(hide != null and hide.focus_mode == Control.FOCUS_ALL, "Hide Guide can be used with the keyboard")
	hide.pressed.emit()
	assert_fn.call(not guide._panel.visible, "Hiding the guide works")
	assert_fn.call(world.history.tutorial_skipped, "Skipping is remembered by this city")
	var saved: Dictionary = SaveLoad.save_to_dict(world)
	var reloaded: SimWorld = SaveLoad.load_from_dict(saved)
	var reopened: GuidePanel = GuidePanel.new()
	reopened.setup(reloaded, true)
	assert_fn.call(reloaded.history.tutorial_skipped and not reopened._panel.visible, "A skipped tutorial stays hidden after loading")
	reopened.free()
	var history: Dictionary = (saved["runtime"] as Dictionary)["history"] as Dictionary
	history.erase("tutorial_skipped")
	var old_city: SimWorld = SaveLoad.load_from_dict(saved)
	assert_fn.call(not old_city.history.tutorial_skipped, "Old saves default to an available tutorial")
	menu._open("help")
	var resume: Button = _button(menu, "Resume Guide")
	assert_fn.call(resume != null and menu.has_signal("resume_guide_requested"), "Help offers Resume Guide for a playing city")
	if resume != null and menu.has_signal("resume_guide_requested"):
		menu.connect("resume_guide_requested", func() -> void: guide.call("resume"))
		resume.pressed.emit()
	assert_fn.call(guide._panel.visible and guide._progress.text.contains("1 of 8 complete"), "Resume Guide shows the existing progress")
	assert_fn.call(not world.history.tutorial_skipped, "Resuming clears the saved skip preference")
	world.road_graph.place_road_line(Vector2i(2, 2), Vector2i(16, 2), "street")
	guide._check()
	assert_fn.call(guide.get_step() == 1, "Building enough road automatically advances the tutorial")
	menu._open("help")
	var replay: Button = _button(menu, "Replay Guide from Step 1")
	assert_fn.call(replay != null and menu.has_signal("replay_guide_requested"), "Help offers replay from step one")
	if replay != null:
		menu.replay_guide_requested.connect(guide.replay)
		replay.pressed.emit()
	assert_fn.call(guide.get_step() == 0 and guide._next_button.visible, "Replay starts at the first step even when the road already exists")
	guide._next_button.pressed.emit()
	assert_fn.call(guide.get_step() == 1 and not guide._next_button.visible, "Replay reviews completed steps but waits for unfinished goals")
	var power_cost: int = world.utilities.place_utility(Vector2i(5, 3), "wind_turbine", world)
	guide._check()
	assert_fn.call(power_cost >= 0 and guide.get_step() == 2, "An unfinished replay step ticks off automatically after the player places power")
	guide.resume()
	menu.free()
	guide.set_obscured(true)
	assert_fn.call(not guide._panel.visible, "An overlapping adviser or map panel temporarily conceals the guide")
	guide.set_obscured(false)
	assert_fn.call(guide._panel.visible and guide.get_step() == 2, "Closing a panel restores the guide and its actual progress")
	hide.pressed.emit()
	guide.set_obscured(true)
	guide.set_obscured(false)
	assert_fn.call(not guide._panel.visible, "Closing other panels cannot reopen a guide the player dismissed")
	guide.free()


static func _button(node: Node, label: String) -> Button:
	if node is Button and ((node as Button).text == label or str(node.get_meta("label", "")) == label):
		return node as Button
	for child: Node in node.get_children():
		var b: Button = _button(child, label)
		if b != null:
			return b
	return null
