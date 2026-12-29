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
	bar.free()
	tc.free()
