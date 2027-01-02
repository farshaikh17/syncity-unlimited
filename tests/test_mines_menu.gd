extends RefCounted
## Mines and oil wells are placed utilities, not zone brushes.

static func run(check: Callable) -> void:
	var world := SimWorld.new(42, 32, 32)
	var tc := ToolController.new()
	tc.setup(world, null)
	tc.tool_state.update_hover(Vector2i(10, 10))
	var bar := BottomToolbar.new()
	bar.setup(tc)
	var expected: Array[String] = ["coal_mine", "oil_well", "ore_mine"]
	(bar._category_buttons["zones"] as Button).pressed.emit()
	(bar._subtab_buttons["industry"] as Button).pressed.emit()
	var industry_ids: Array[String] = []
	for item: Dictionary in bar._cards.values():
		industry_ids.append(str(item.get("service", "")))
	check.call(not industry_ids.has("coal_mine") and not industry_ids.has("oil_well") and not industry_ids.has("ore_mine"), "Industrial zones no longer list mines and wells")
	check.call(industry_ids.has("farm_estate") and industry_ids.has("steel_mill"), "Farm and processing cards remain available")
	(bar._category_buttons["utilities"] as Button).pressed.emit()
	check.call(bar._subtab_buttons.has("mines") and (bar._subtab_buttons["mines"] as Button).text == "Mines & Wells", "Utilities has a visible Mines & Wells tab")
	(bar._subtab_buttons["mines"] as Button).pressed.emit()
	check.call(bar.get_open_category() == "mines" and bar._cards.size() == 3, "Mines & Wells shows all three extractors in their own tab")
	# Respect the existing unlock rules; this checks the selection path once available.
	world.milestones.unlock_all()
	bar.open_category("mines")
	check.call(str(tc.preview_building.get("id", "")) == "coal_mine", "Changing from Power to Mines refreshes the building hint without waiting for the mouse")
	for service: String in expected:
		var found: bool = false
		for btn: Button in bar._cards:
			if str((bar._cards[btn] as Dictionary).get("service", "")) == service:
				found = not btn.disabled
				btn.pressed.emit()
				check.call(tc.tool_state.mode == ToolState.Mode.UTILITY and tc.tool_state.service_id == service, "%s selects its actual extractor tool" % service)
				break
		check.call(found, "%s remains a selectable card" % service)
	(bar._category_buttons["utilities"] as Button).pressed.emit()
	check.call(bar.get_open_category() == "mines" and not bar.is_folded(), "Utilities remembers and reopens the Mines & Wells tab")
	bar.open_tool("industry", "Coal Mine")
	check.call(bar.get_open_category() == "mines" and tc.tool_state.service_id == "coal_mine", "Existing guide links resolve Coal Mine to the new tab")
	# Sewage is visible immediately in the same Utilities drawer, not on Water page 2.
	bar.open_category("power")
	check.call(bar._subtab_buttons.has("sewage") and (bar._subtab_buttons["sewage"] as Button).text == "Sewage", "Utilities has a clearly named Sewage tab")
	(bar._subtab_buttons["sewage"] as Button).pressed.emit()
	check.call(bar.get_open_category() == "sewage" and bar._page == 0 and bar._cards.size() >= 2 and not bar._page_row.visible, "Both sewage choices are on one page")
	for b: Button in bar._cards:
		var service_id: String = str((bar._cards[b] as Dictionary).get("service", ""))
		check.call(b.visible and not b.disabled and service_id in ["sewage_outlet", "sewage_plant", "sw_03_sewage_works"], "Sewage card is visible and selectable: " + service_id)
		b.pressed.emit()
		check.call(tc.tool_state.mode == ToolState.Mode.UTILITY and tc.tool_state.service_id == service_id, "Sewage card selects the actual utility: " + service_id)
	bar.open_tool("water", "Sewage Treatment Plant")
	check.call(bar.get_open_category() == "sewage" and tc.tool_state.service_id == "sewage_plant", "Existing Water deep link resolves to Sewage")
	bar.open_category("water")
	# Connected approved models add more water cards after the original six, on later pages.
	var water_ids: Array[String] = []
	for b: Button in bar._cards:
		water_ids.append(str((bar._cards[b] as Dictionary).get("service", "")))
	var original_six: bool = (BottomToolbar.ITEMS["water"] as Array).size() >= 6
	for item: Dictionary in (BottomToolbar.ITEMS["water"] as Array).slice(0, 6):
		original_six = original_six and water_ids.has(str(item.get("service", "")))
	check.call(original_six, "All six original water tools remain on the first page")
	# Keep the same terminology in the visible map, service tray, warnings and tool help.
	var garbage_view: bool = InfoViewBar.VIEWS.any(func(view: Dictionary) -> bool: return view.get("mode") == InfoViewOverlay.ViewMode.RUBBISH and view.get("label") == "Garbage")
	check.call(garbage_view and BottomToolbar.SERVICE_TABS.has("Garbage"), "Garbage is named consistently in map and service menus")
	world.civics.garbage_stress = 0.5
	var warning: bool = Notices.find_warnings(world).any(func(row: Dictionary) -> bool: return row.get("id") == "rubbish" and row.get("title") == "Garbage is piling up")
	check.call(warning, "Garbage warning uses the new wording and preserves its internal ID")
	var tool_help: String = FileAccess.get_file_as_string("res://mcp/ai_tools.json")
	check.call(tool_help.contains("sends garbage away (40)") and not tool_help.contains("sends rubbish away"), "Trade tool help calls it garbage")
	bar.free()
	tc.free()
