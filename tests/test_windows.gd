class_name TestWindows
extends RefCounted
## One window at a time, Esc closes it, messages step aside, and the build cards fold away while drawing.


static func run(assert_fn: Callable) -> void:
	_test_keeper(assert_fn)
	_test_messages(assert_fn)
	_test_folding(assert_fn)
	_test_back_key(assert_fn)


static func _test_keeper(assert_fn: Callable) -> void:
	var keeper: WindowKeeper = WindowKeeper.new()
	var a: Control = Control.new()
	var b: Control = Control.new()
	a.visible = false
	b.visible = false
	for w: Control in [a, b] as Array[Control]:
		keeper.add_child(w)
		keeper.watch(w, func() -> void: w.visible = false)
	assert_fn.call(not keeper.close_open(), "With no window open, Esc is free for the menu")
	a.visible = true
	b.visible = true
	assert_fn.call(b.visible and not a.visible, "Opening a window closes the one that was open")
	assert_fn.call(keeper.close_open() and not b.visible, "Esc closes the open window")
	assert_fn.call(keeper.open_window() == null, "No window is left open")
	keeper.free()


static func _test_messages(assert_fn: Callable) -> void:
	assert_fn.call(is_equal_approx(Notices.distance_from_right(Rect2(830.0, 146.0, 430.0, 470.0), 1280.0), 450.0 + Notices.EDGE), "Messages move left of a window on the right")
	assert_fn.call(is_equal_approx(Notices.distance_from_right(Rect2(210.0, 80.0, 850.0, 550.0), 1280.0), Notices.EDGE), "A window in the middle leaves them where they are")

	var graph_left: Rect2 = Rect2(14.0, 150.0, 1473.0, 765.0)
	var edge: float = Notices.notice_right(1920.0, 298.0, true, false, [graph_left])
	assert_fn.call(edge >= graph_left.end.x + Notices.EDGE + 298.0 and edge <= 1920.0 - UiTheme.SCREEN_EDGE - BottomToolbar.RAIL_WIDTH, "Notice fits between a left report and right rail")
	var graph_small: Rect2 = Rect2(14.0, 100.0, 1044.0, 505.0)
	assert_fn.call(Notices.notice_right(1280.0, 298.0, true, false, [graph_small]) < 0.0, "A notice waits if the graph leaves no readable strip")
	assert_fn.call(Notices.notice_right(1280.0, 298.0, true, true, []) <= 1280.0 - UiTheme.SCREEN_EDGE - BottomToolbar.RAIL_WIDTH - BottomToolbar.DRAWER_WIDTH, "Notice avoids an open right drawer")
	var guide: Rect2 = Rect2(946.0, 230.0, 320.0, 220.0)
	assert_fn.call(Notices.notice_right(1280.0, 298.0, false, false, [guide]) <= guide.position.x - Notices.EDGE, "Notices stay clear of the first-city guide")


static func _test_folding(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(7, 32, 32)
	var tc: ToolController = ToolController.new()
	tc.sim_world = world
	var bar: BottomToolbar = BottomToolbar.new()
	bar.setup(tc)
	bar.open_tool("roads", "Road")
	assert_fn.call(bar.is_folded() and not bar._tray.visible and tc.tool_state.mode == ToolState.Mode.ROAD, "Cards fold away once a tool is picked and the tool stays in hand")
	bar.press_category("roads")
	assert_fn.call(bar._tray.visible and tc.tool_state.road_type == "road", "The same button brings the cards back with the same road picked")
	bar.fold_tray()
	bar.press_category("homes")
	assert_fn.call(bar._tray.visible and bar.get_open_category() == "homes", "Another button opens its own cards")
	bar.free()
	tc.free()

## Use the actual game's key path without creating a showcase or touching a saved city.
class BackHarness extends "res://scripts/main.gd":
	func _ready() -> void:
		pass

	func _process(_delta: float) -> void:
		pass


static func _test_back_key(check: Callable) -> void:
	var app: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	app.set_script(BackHarness)
	var main: BackHarness = app as BackHarness
	(Engine.get_main_loop() as SceneTree).root.add_child(main)
	main.add_child(main.windows)
	main.main_menu.setup(GameSettings.new())
	main.tool_controller.sim_world = SimWorld.new(42, 32, 32)
	main.toolbar.setup(main.tool_controller)
	var report := Control.new()
	main.add_child(report)
	main.windows.watch(report, report.hide)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	main._unhandled_key_input(escape)
	check.call(not report.visible and not main.main_menu.is_open(), "Escape dismisses the top report without opening the pause menu")
	# No dependency on the build controller receiving a second input event.
	main.tool_controller.set_process_unhandled_input(false)
	main._unhandled_key_input(escape)
	check.call(main.main_menu.is_open(), "Next Escape opens the actual pause menu even if build input is disabled")
	main.main_menu.close()
	main.set_ui_hidden(true)
	main._unhandled_key_input(escape)
	check.call(not main._ui_hidden and not main.main_menu.is_open(), "Escape restores the controls from a hidden interface before opening a menu")
	main.toolbar.open_category("roads")
	check.call(main.toolbar.cards_are_open() and main.tool_controller.tool_state.mode == ToolState.Mode.ROAD, "Road drawer has a selected tool before Escape")
	main._unhandled_key_input(escape)
	check.call(not main.toolbar.cards_are_open() and main.tool_controller.tool_state.mode == ToolState.Mode.NONE and not main.main_menu.is_open(), "Escape puts away the selected road and drawer without opening pause")
	main._unhandled_key_input(escape)
	check.call(main.main_menu.is_open(), "After the drawer is dismissed Escape opens pause")
	main.main_menu.close()
	main.world_host = WorldHost.new()
	main.add_child(main.world_host)
	main.world_host.tools = WorldTools.new()
	main.add_child(main.world_host.tools)
	main.world_host.tools.setup(main.tool_controller.sim_world, null)
	main.world_host.tools.use_sanctuary(true)
	main._unhandled_key_input(escape)
	check.call(not main.world_host.tools.is_active() and not main.main_menu.is_open(), "Escape safely cancels an active landscape brush first")
	main._unhandled_key_input(escape)
	check.call(main.main_menu.is_open(), "After a landscape brush Escape opens pause")
	main.free()
