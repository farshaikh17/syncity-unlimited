extends RefCounted


static func run(check: Callable) -> void:
	var controller := ToolController.new()
	controller.sim_world = SimWorld.new(42, 16, 16)
	controller.sim_world.options.beginner = false
	var toolbar := BottomToolbar.new()
	toolbar.setup(controller)
	toolbar.open_category("services")
	var first_page: Array[String] = _visible_labels(toolbar)
	check.call(first_page.size() == 6 and first_page.has("Fire Station"), "The service tray shows up to six cards")
	var selected_mode: ToolState.Mode = controller.tool_state.mode
	toolbar._next_page.pressed.emit()
	var next_page: Array[String] = _visible_labels(toolbar)
	check.call(not next_page.is_empty() and not next_page.has("Fire Station"), "Next page reveals the remaining safety and health cards")
	check.call(controller.tool_state.mode == selected_mode, "Browsing pages keeps the active placement tool")
	toolbar._previous_page.pressed.emit()
	check.call(_visible_labels(toolbar) == first_page, "Previous page returns to the original cards")
	toolbar._open_service_tab("Rubbish")
	check.call(_visible_labels(toolbar) == ["Landfill", "Recycling Centre"], "Rubbish has its own service tab")
	toolbar._open_service_tab("Housing")
	check.call(_visible_labels(toolbar) == ["Night Shelter", "Council Homes"], "Housing has its own service tab")
	toolbar._open_service_tab("Safety and health")
	for card: Button in toolbar._cards:
		if str(card.get_meta("label")) == "Fire Station":
			card.mouse_entered.emit()
	check.call(toolbar._info_name.text == "Fire Station" and toolbar._info_stats.text.contains("24 tiles"),
		"The selected preview uses the fire station's real service radius")
	toolbar.free()
	controller.free()


static func _visible_labels(toolbar: BottomToolbar) -> Array[String]:
	var labels: Array[String] = []
	for card: Button in toolbar._cards:
		if card.visible:
			labels.append(str(card.get_meta("label")))
	return labels
