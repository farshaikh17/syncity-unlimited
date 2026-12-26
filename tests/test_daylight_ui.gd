extends RefCounted
## Tests for V3-880 step 1: Daylight dual-mode theme, automatic dusk/dawn switching,
## settings persistence, and 9-group dock coverage.


static func run(assert_fn: Callable) -> void:
	_test_auto_mode_dusk_dawn(assert_fn)
	_test_cooldown_and_blocking(assert_fn)
	_test_fixed_time_and_settings(assert_fn)
	_test_colour_blind_both_modes(assert_fn)
	_test_nine_dock_groups_reach_all_categories(assert_fn)
	UiTheme.set_colour_blind(false)
	UiTheme.set_dark_mode(false)


static func _test_auto_mode_dusk_dawn(assert_fn: Callable) -> void:
	assert_fn.call(not UiMode.desired_dark_for_time(0.27, true), "Dawn (0.27) switches to light")
	assert_fn.call(not UiMode.desired_dark_for_time(0.50, false), "Noon (0.50) stays light")
	assert_fn.call(not UiMode.desired_dark_for_time(0.75, false), "Just before dusk (0.75) stays light")
	assert_fn.call(UiMode.desired_dark_for_time(0.76, false), "Dusk (0.76) switches to dark")
	assert_fn.call(UiMode.desired_dark_for_time(0.95, true), "Night (0.95) stays dark")
	assert_fn.call(UiMode.desired_dark_for_time(0.05, true), "After midnight (0.05) stays dark")
	assert_fn.call(UiMode.desired_dark_for_time(0.26, true), "Just before dawn (0.26) stays dark")

	# Full day loop: switches exactly once to dark and once to light.
	var dn: DayNightController = DayNightController.new()
	dn.time_of_day_mode = "cycle"
	dn.time_of_day = 0.30
	var s: GameSettings = GameSettings.new()
	s.menu_colours = "auto"
	s.reduce_motion = true
	var mode: UiMode = UiMode.new()
	mode.setup(dn, s)
	var changes: int = 0
	var prev: bool = UiTheme.is_dark
	for i: int in range(1, 101):
		dn.time_of_day = fposmod(0.30 + float(i) * 0.01, 1.0)
		mode.step(10.0) # 10s per step -> 1000s total day
		if UiTheme.is_dark != prev:
			changes += 1
			prev = UiTheme.is_dark
	assert_fn.call(changes == 2, "Automatic mode switches once at dusk and once at dawn (%d)" % changes)
	mode.free()
	dn.free()


static func _test_cooldown_and_blocking(assert_fn: Callable) -> void:
	var dn: DayNightController = DayNightController.new()
	dn.time_of_day_mode = "cycle"
	dn.time_of_day = 0.50
	var s: GameSettings = GameSettings.new()
	s.menu_colours = "auto"
	s.reduce_motion = true
	var blocked: Array[bool] = [true]
	var mode: UiMode = UiMode.new()
	mode.setup(dn, s, func() -> bool: return blocked[0])
	assert_fn.call(not UiTheme.is_dark, "Starts light at noon")
	dn.time_of_day = 0.80
	mode.step(5.0)
	assert_fn.call(not UiTheme.is_dark, "Waits to switch while a window or tray is open")
	blocked[0] = false
	mode.step(5.0)
	assert_fn.call(UiTheme.is_dark, "Switches to dark once the window or tray closes")
	# Try flipping back to light before 60 s cooldown passes.
	dn.time_of_day = 0.40
	mode.step(10.0)
	assert_fn.call(UiTheme.is_dark, "Cooldown prevents switching twice within 60 s")
	mode.step(55.0)
	assert_fn.call(not UiTheme.is_dark, "Switches back to light after 60 s cooldown")
	mode.free()
	dn.free()


static func _test_fixed_time_and_settings(assert_fn: Callable) -> void:
	var dn: DayNightController = DayNightController.new()
	var s: GameSettings = GameSettings.new()
	s.menu_colours = "auto"
	var mode: UiMode = UiMode.new()
	for entry: Array in [["morning", false], ["noon", false], ["sunset", false], ["night", true]] as Array[Array]:
		dn.time_of_day_mode = str(entry[0])
		mode.setup(dn, s)
		assert_fn.call(UiTheme.is_dark == bool(entry[1]), "Fixed time '%s' sets dark=%s" % [str(entry[0]), str(entry[1])])
	mode.free()
	dn.free()

	var path: String = "user://test_daylight_settings.json"
	s.menu_colours = "dark"
	s.frosted_panels = false
	s.reduce_motion = true
	assert_fn.call(s.save_to_file(path), "Settings save succeeds")
	var loaded: GameSettings = GameSettings.new()
	loaded.load_from_file(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	assert_fn.call(loaded.menu_colours == "dark", "menu_colours persists")
	assert_fn.call(not loaded.frosted_panels, "frosted_panels persists")
	assert_fn.call(loaded.reduce_motion, "reduce_motion persists")


static func _test_colour_blind_both_modes(assert_fn: Callable) -> void:
	for dark: bool in [false, true] as Array[bool]:
		UiTheme.set_colour_blind(false)
		UiTheme.set_dark_mode(dark)
		var normal_good: Color = UiTheme.GOOD
		UiTheme.set_colour_blind(true)
		var safe_good: Color = UiTheme.GOOD
		assert_fn.call(normal_good != safe_good, "Colour-blind mode swaps good/problem in %s mode" % ("dark" if dark else "light"))


static func _test_nine_dock_groups_reach_all_categories(assert_fn: Callable) -> void:
	assert_fn.call(BottomToolbar.DOCK_GROUPS.size() == 9, "Dock has exactly 9 top-level groups (%d)" % BottomToolbar.DOCK_GROUPS.size())
	var covered: Dictionary = {}
	for g: Dictionary in BottomToolbar.DOCK_GROUPS:
		for cid: Variant in (g["cats"] as Array):
			covered[str(cid)] = true
	for cat: Dictionary in BottomToolbar.CATEGORIES:
		var id: String = str(cat["id"])
		assert_fn.call(covered.has(id), "Category '%s' is reachable from a dock group" % id)
