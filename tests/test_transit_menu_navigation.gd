extends RefCounted
## Selecting Lines replaces the build drawer, and reopening any build drawer
## closes the report without changing the city's transport network.


static func run(check: Callable) -> void:
	var world := SimWorld.new(42, 32, 32)
	world.milestones.unlock_all()
	var tc := ToolController.new()
	tc.setup(world, null)
	var bar := BottomToolbar.new()
	bar.setup(tc)
	var report := TransitPanel.new()
	report.setup(world, bar)
	bar.lines_panel_requested.connect(report.toggle_visible)
	bar.open_category("transit")
	check.call(bar.cards_are_open() and not report.is_open(), "Transport drawer is unobstructed when opened")
	bar._next_page.pressed.emit()
	var lines: Button
	for button: Button in bar._cards:
		if (bar._cards[button] as Dictionary).get("panel", "") == "lines":
			lines = button
			break
	check.call(lines != null and lines.visible, "Lines report is reachable on the next Transport page")
	if lines != null:
		lines.pressed.emit()
	check.call(report.is_open() and not bar.cards_are_open(), "Actual Lines button folds the drawing menu and opens the report")
	check.call(report.get_window_control().anchor_left == 1.0 and report.get_window_control().anchor_right == 1.0, "Public transport report keeps the left adviser and demand controls free")
	bar.press_category("transit")
	check.call(bar.cards_are_open() and not report.is_open(), "Reopening the Transport drawer immediately closes its report")
	report.toggle_visible()
	check.call(report.is_open() and not bar.cards_are_open(), "Direct report opening also folds the drawer")
	bar.open_category("power")
	check.call(bar.cards_are_open() and not report.is_open(), "Another build drawer also takes priority")
	var hint := ToolHint.new()
	hint.setup(tc, bar)
	tc.tool_state.update_hover(Vector2i(10, 10))
	tc._refresh_highlight()
	check.call(hint._has_preview and not hint.can_show_preview(), "Build drawer does not show a duplicate placement hint over the card details")
	bar.fold_tray()
	check.call(hint.can_show_preview(), "The same live placement hint returns after folding the drawer")
	check.call(world.transit.lines.is_empty(), "Opening and closing the report creates no transport lines")
	world.terrain.heights.fill(2.0)
	world.funds = 5000000
	world.command_bus.place_road(Vector2i(3, 10), Vector2i(28, 10), "road")
	check.call(world.command_bus.build_transit_line("bus", [Vector2i(5, 10), Vector2i(25, 10)]), "Build real bus line for ticket controls")
	report.toggle_visible()
	var row: Node = report._list.get_node_or_null("Tickets_bus")
	check.call(row != null, "Transport report shows mode ticket controls")
	if row != null:
		var slider: HSlider = row.find_child("ModeFare", true, false) as HSlider
		var preview: Label = row.find_child("FarePreview", true, false) as Label
		var original: float = world.transit.ticket_price("bus")
		slider.value = 1.5
		check.call(is_equal_approx(world.transit.ticket_price("bus"), original) and preview.text.contains("last count"), "Moving the price slider is a draft, with real last count and revenue")
		(row.find_child("EstimateFare", true, false) as Button).pressed.emit()
		var limit: int = Time.get_ticks_msec() + 15000
		while report._fare_task != null and report._fare_task.is_alive() and Time.get_ticks_msec() < limit:
			OS.delay_msec(5)
		report._poll_fare_forecast()
		check.call(preview.text.begins_with("Estimated:") and is_equal_approx(world.transit.ticket_price("bus"), original), "Actual Estimate button produces forecast without changing the current price")
		(row.find_child("ApplyFare", true, false) as Button).pressed.emit()
		check.call(is_equal_approx(world.transit.ticket_price("bus"), 1.5) and is_equal_approx(float(world.transit.lines.values()[0]["fare"]), 1.5), "Apply changes the live mode and line price through command bus")
	hint.free()
	report.free()
	var old_blend: float = UiTheme.dark_blend
	UiTheme.set_dark_blend(1.0 - old_blend if old_blend != 0.5 else 0.0)
	UiTheme.set_dark_blend(old_blend)
	bar.free()
	tc.free()
