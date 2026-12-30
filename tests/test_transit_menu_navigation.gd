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
	hint.free()
	report.free()
	var old_blend: float = UiTheme.dark_blend
	UiTheme.set_dark_blend(1.0 - old_blend if old_blend != 0.5 else 0.0)
	UiTheme.set_dark_blend(old_blend)
	bar.free()
	tc.free()
