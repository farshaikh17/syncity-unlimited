extends RefCounted
## The unfinished shore tool cannot charge a player from any menu path.
## Its definitions, simulation and saved tiles are intentionally untouched.


static func run(check: Callable) -> void:
	var world := SimWorld.new(42, 32, 32)
	var tc := ToolController.new()
	tc.setup(world, null)
	var bar := BottomToolbar.new()
	bar.setup(tc)
	bar.open_category("parks")
	check.call(bar.get_open_category() == "parks" and not bar._subtab_buttons.has("waterfront"), "Parks stays visible but the undrawn waterfront tab does not")
	var mode: int = tc.tool_state.mode
	bar.press_category("waterfront")
	check.call(bar.get_open_category() == "parks" and tc.tool_state.mode == mode, "Hidden category cannot be opened from a shortcut")
	bar.open_tool("waterfront", "Pier")
	check.call(bar.get_open_category() == "parks" and tc.tool_state.mode == mode, "Hidden category cannot be opened from a guide link")
	bar.open_category("waterfront")
	check.call(bar.get_open_category() == "parks" and tc.tool_state.mode == mode, "Hidden category cannot be opened directly")
	for item: Dictionary in bar._cards.values():
		check.call(not item.has("waterfront"), "Every shown park card has a working placement path")
	for topic: Dictionary in HelpTopics.player_search(""):
		check.call(not FeatureAvailability.WATERFRONT_HELP.has(str(topic["title"])), "Player help does not promise an unfinished waterfront tool")
	check.call(HelpTopics.player_search("ai player").is_empty(), "Player help does not advertise the hidden AI player")
	check.call(not HelpTopics.search("ai player").is_empty(), "Developer help retains the underlying AI player topic")
	check.call(HelpTopics.search("waterfront").size() > HelpTopics.player_search("waterfront").size(), "Full help search keeps unreleased documentation accessible to developers")
	check.call(BottomToolbar.ITEMS["waterfront"].size() == 7 and WaterfrontSystem.KIND_DEF.size() == 7, "All seven underlying waterfront definitions remain for future rendering and old saves")
	bar.free()
	tc.free()
	_released_card_actions(check)


## Exercise the real pressed signal for every released build card, including
## later pages and the service sub-tabs. A listed card must resolve to an
## existing simulation definition or an explicit tool/panel, not a fallback.
static func _released_card_actions(check: Callable) -> void:
	var world := SimWorld.new(42, 32, 32)
	world.options.future = "now"
	world.milestones.unlock_all()
	var tc := ToolController.new()
	tc.setup(world, null)
	var bar := BottomToolbar.new()
	bar.setup(tc)
	var panels: Dictionary = {"jams": 0, "lines": 0}
	bar.jams_panel_requested.connect(func() -> void: panels["jams"] += 1)
	bar.lines_panel_requested.connect(func() -> void: panels["lines"] += 1)
	var state: ToolState = tc.tool_state
	var tool_modes: Dictionary = {
		"roundabout": ToolState.Mode.ROUNDABOUT, "footbridge": ToolState.Mode.FOOTBRIDGE,
		"flyover": ToolState.Mode.FLYOVER, "reshape": ToolState.Mode.RESHAPE,
		"trees": ToolState.Mode.PLANT_TREES, "bus_lane": ToolState.Mode.BUS_LANE,
		"lanes": ToolState.Mode.LANES, "trucks": ToolState.Mode.TRUCKS,
		"toll": ToolState.Mode.TOLL, "interchange": ToolState.Mode.INTERCHANGE,
		"cloverleaf": ToolState.Mode.INTERCHANGE, "trumpet": ToolState.Mode.INTERCHANGE,
		"flip": ToolState.Mode.FLIP, "junction_lights": ToolState.Mode.JUNCTION,
		"junction_stop": ToolState.Mode.JUNCTION, "ramp": ToolState.Mode.RAMP,
	}
	for cat: String in BottomToolbar.ITEMS:
		if not FeatureAvailability.category_visible(cat):
			continue
		bar.open_category(cat)
		check.call(bar.get_open_category() == cat and bar._cards.values() == BottomToolbar.ITEMS[cat], "%s contains exactly the released cards" % cat)
		var seen: Array[Dictionary] = []
		var tabs: Array = BottomToolbar.SERVICE_TABS if cat == "services" else [""]
		for tab: String in tabs:
			if cat == "services":
				bar._service_tab = tab
			var pages: int = ceili(float(bar._page_cards().size()) / BottomToolbar.CARDS_PER_PAGE)
			for page: int in range(pages):
				bar._page = page
				bar._show_page()
				for btn: Button in bar._page_cards():
					if not btn.visible:
						continue
					var item: Dictionary = bar._cards[btn]
					var label: String = "%s / %s" % [cat, item["label"]]
					check.call(not seen.has(item), "%s appears only once" % label)
					seen.append(item)
					check.call(not btn.disabled, "%s can be selected after its milestones are unlocked" % label)
					var panels_before: Dictionary = panels.duplicate()
					if not btn.disabled:
						btn.pressed.emit()
					var correct: bool = false
					if item.has("panel"):
						var id: String = str(item["panel"])
						correct = panels.has(id) and int(panels[id]) == int(panels_before[id]) + 1
					elif item.has("tool"):
						var id: String = str(item["tool"])
						correct = tool_modes.has(id) and state.mode == tool_modes.get(id)
						if id in ["interchange", "cloverleaf", "trumpet"]:
							correct = correct and state.interchange_kind == ("diamond" if id == "interchange" else id)
						elif id.begins_with("junction_"):
							correct = correct and state.junction_control == id.trim_prefix("junction_")
					elif item.has("road"):
						var id: String = str(item["road"])
						correct = world.road_graph.road_defs.has(id) and state.mode == ToolState.Mode.ROAD and state.road_type == id
					elif item.has("zone"):
						correct = Zones.is_valid(int(item["zone"])) and state.mode == ToolState.Mode.ZONE and state.zone_type == int(item["zone"])
					elif item.has("transit"):
						var id: String = str(item["transit"])
						correct = (id == "railway" or TransitSystem.MODES.has(id)) and state.mode == ToolState.Mode.TRANSIT and state.transit_mode == id
					elif item.has("service"):
						var id: String = str(item["service"])
						if WalkPaths.KINDS.has(id):
							correct = state.mode == ToolState.Mode.PATH and state.path_kind == id
						elif world.utilities.has_def(id):
							correct = state.mode == ToolState.Mode.UTILITY and state.service_id == id
						elif world.services.has_def(id):
							correct = state.mode == ToolState.Mode.SERVICE and state.service_id == id
					check.call(correct and not btn.disabled, "%s selects a defined action" % label)
					if item.get("tool", "") == "roundabout":
						var empty_ring: Array[Vector2i] = state.get_preview_tiles(Rect2i(0, 0, world.width, world.height))
						check.call(empty_ring.is_empty() and empty_ring.is_typed(), "Roundabout selection with no hovered tile returns a typed empty footprint")
		check.call(seen.size() == bar._cards.size(), "%s exposes every card through its pages and tabs" % cat)
	bar.free()
	tc.free()
