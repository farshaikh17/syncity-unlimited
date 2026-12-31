extends RefCounted
## World page release audit: actual page buttons and both closing paths.


static func run(check: Callable) -> void:
	var world := SimWorld.new(42, 32, 32)
	var tools := WorldTools.new()
	tools.setup(world, null)
	var districts := DistrictView.new()
	var weather := WeatherView.new()
	var resources := ResourceView.new()
	resources.setup(world)
	var panel := WorldPanel.new()
	panel.resource_view = resources
	panel.setup(world, tools, districts, weather)
	panel.toggle()
	check.call(panel.get_window_control().visible, "World opens from the HUD toggle")
	for i: int in range(WorldPanel.TABS.size()):
		var page: String = WorldPanel.TABS[i]
		panel._page_buttons[i].pressed.emit()
		check.call(panel._page_title.text == page and panel._tabs.current_tab == i and panel._tab_boxes[page].get_child_count() > 0, "World / %s opens a populated page from the actual button" % page)
		check.call(resources.forced_on == (page == "Resources"), "World / %s shows deposits only on the Resources page" % page)
	world.deposits.sold_last["coal"] = 37
	panel.show_page("Trade")
	var trade_copy: String = ""
	for child: Node in panel._tab_boxes["Trade"].get_children():
		if child is Label:
			trade_copy += child.text + "\n"
	check.call(trade_copy.contains("Coal: 37 sold") and trade_copy.contains("Rail delivery delay is not measured"), "Trade shows recorded transactions and explicitly identifies unmeasured rail data")
	check.call(WorldPanel.freight_bottleneck(world).is_empty(), "Trade does not invent a bottleneck on an empty map")
	panel.show_page("Resources")
	check.call(resources.forced_on, "Resources opens the real deposit overlay")
	var copy: String = (panel._tab_boxes["Resources"].get_child(0) as Label).text
	check.call(copy.contains("Utilities → Mines & Wells") and copy.contains("Zones → Industry"), "Resources directs players to the actual separate mine and farm menus")
	var close_button: Button
	for button: Node in panel.get_window_control().find_children("*", "Button", true, false):
		if str(button.get_meta("label", "")) == "Close" or (button as Button).tooltip_text == "Close (Esc)":
			close_button = button as Button
			break
	check.call(close_button != null, "World exposes its close button")
	if close_button != null:
		close_button.pressed.emit()
		check.call(not panel.get_window_control().visible and not resources.forced_on, "World X closes the Resources overlay, too")
	panel.show_page("Resources")
	panel.toggle()
	check.call(not panel.get_window_control().visible and not resources.forced_on, "World HUD toggle also closes its deposit overlay")
	panel.show_page("Land")
	tools.use_sanctuary(true)
	panel.close()
	check.call(not tools.is_active() and not resources.forced_on, "WindowKeeper or Escape closes both the window and a live brush")
	panel.free()
	var old_blend: float = UiTheme.dark_blend
	UiTheme.set_dark_blend(1.0 - old_blend if old_blend != 0.5 else 0.0)
	UiTheme.set_dark_blend(old_blend)
	resources.free()
	weather.free()
	districts.free()
	tools.free()
