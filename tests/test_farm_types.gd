extends RefCounted
## The actual Farm Estate tool, inspector and save format all share the type.

static func run(check: Callable) -> void:
	var w := SimWorld.new(42, 32, 32)
	w.terrain.heights.fill(3.0)
	w.milestones.unlock_all()
	w.funds = 100000
	w.deposits.paint("farmland", Vector2i(12, 12), 5, 255.0)
	var tile := Vector2i(12, 12)
	var tool := ToolController.new()
	tool.setup(w, null)
	var bar := BottomToolbar.new()
	bar.setup(tool)
	bar.open_tool("industry", "Farm Estate")
	check.call(bar._farm_options.visible and bar._farm_type_choice.item_count == 6, "Farm Estate exposes all six types before placement")
	var rice: int = -1
	for index: int in range(bar._farm_type_choice.item_count):
		if bar._farm_type_choice.get_item_metadata(index) == "rice":
			rice = index
	bar._farm_type_choice.select(rice)
	bar._farm_type_choice.item_selected.emit(rice)
	check.call(tool.tool_state.farm_type == "rice", "Selecting Rice paddy updates the placement tool")
	check.call(not w.command_bus.place_service(tile, "farm_estate", "invented") and LivingFarms.farm_at(w, tile).is_empty(), "Invalid type cannot place or charge for a farm")
	check.call(tool._place_building("farm_estate", tile), "The normal tool places the typed farm")
	var farm: Dictionary = LivingFarms.farm_at(w, tile)
	check.call(farm.get("farm_type") == "rice", "The placed estate records rice on its actual site")
	var panel := BuildingInfoPanel.new()
	panel.setup(w, tool)
	panel.inspect_tile(tile + Vector2i.ONE)
	check.call(panel._farm_options.visible and panel._farm_choice.get_item_metadata(panel._farm_choice.selected) == "rice", "Inspecting any tile of the estate shows its current type")
	var funds: int = w.funds
	var vineyard: int = -1
	for index: int in range(panel._farm_choice.item_count):
		if panel._farm_choice.get_item_metadata(index) == "vineyard":
			vineyard = index
	panel._farm_choice.select(vineyard)
	panel._farm_choice.item_selected.emit(vineyard)
	check.call(farm.get("farm_type") == "vineyard" and w.funds == funds, "Changing type updates the same building without charging for a new farm")
	check.call(not w.command_bus.set_farm_type(Vector2i(0, 0), "rice") and not w.command_bus.set_farm_type(tile, "unknown"), "Cannot change non-farms or choose invalid types")
	var saved: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(w))
	check.call(saved != null and LivingFarms.farm_at(saved, tile).get("farm_type") == "vineyard", "Type survives the normal save round trip")
	w.month_count = 2
	check.call(LivingFarms.stage_for_type(w, "wheat") == LivingFarms.Stage.SOWN and LivingFarms.stage_for_type(w, "rice") == LivingFarms.Stage.BARE, "Existing crop calendars distinguish wheat from rice in March")
	check.call(LivingFarms.stage_for_type(w, "") == LivingFarms.stage_for_world(w), "Old untyped farms retain the original seasonal rules")
	check.call(w.command_bus.set_farm_type(tile, "wheat"), "Change the type again through CommandBus")
	var wheat_income: int = LivingFarms.monthly_income(w)
	check.call(w.command_bus.set_farm_type(tile, "rice") and LivingFarms.monthly_income(w) < wheat_income, "Actual monthly farm income follows the existing crop stage multipliers")
	bar.open_category("industry")
	check.call(not bar._farm_options.visible, "Returning to industrial zoning hides farm-specific controls")
	panel.inspect_tile(Vector2i(0, 0))
	check.call(not panel._panel.visible or not panel._farm_options.visible, "Farm controls do not appear on empty land")
	panel.free()
	bar.free()
	tool.free()
