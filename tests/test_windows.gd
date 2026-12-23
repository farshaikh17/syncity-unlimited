class_name TestWindows
extends RefCounted
## One window at a time, Esc closes it, messages step aside, and the build cards fold away while drawing.


static func run(assert_fn: Callable) -> void:
	_test_keeper(assert_fn)
	_test_messages(assert_fn)
	_test_folding(assert_fn)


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
