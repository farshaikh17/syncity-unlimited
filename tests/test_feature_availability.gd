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
	check.call(HelpTopics.search("waterfront").size() > HelpTopics.player_search("waterfront").size(), "Full help search keeps unreleased documentation accessible to developers")
	check.call(BottomToolbar.ITEMS["waterfront"].size() == 7 and WaterfrontSystem.KIND_DEF.size() == 7, "All seven underlying waterfront definitions remain for future rendering and old saves")
	bar.free()
	tc.free()
