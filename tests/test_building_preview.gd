class_name TestBuildingPreview
extends RefCounted
## Verification tests for PT1-2.1: see-through copy of the real building follows the mouse,
## green where it can be built, red where it can't, with its price, and disappears when put away.


static func run(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.terrain.heights.fill(world.terrain.sea_level + 4.0)
	for cy: int in range(18, 21):
		for cx: int in range(18, 21):
			world.terrain.set_corner_height(cx, cy, world.terrain.sea_level - 3.0)
	check.call(world.terrain.is_water_tile(18, 18), "PT1-2.1: Test water tile is actually underwater")
	world.funds = 50000
	world.milestones.enforce_unlocks = false

	var tc: ToolController = ToolController.new()
	tc.setup(world, null)
	var hint: ToolHint = ToolHint.new()
	hint.setup(tc)

	# 1. Choosing a building and hovering a valid tile shows the real building mesh in green with price.
	tc.tool_state.service_id = "police_station"
	tc.tool_state.set_mode(ToolState.Mode.SERVICE)
	tc.tool_state.hovered_tile = Vector2i(10, 10)
	tc._refresh_highlight()

	var def: Dictionary = world.services.get_def("police_station")
	var sz_arr: Array = def.get("size", [1, 1]) as Array
	var sz: Vector2i = Vector2i(int(sz_arr[0]), int(sz_arr[1]))
	var expected_mesh: ArrayMesh = LandmarkBuilder.get_mesh("police_station", sz, world.terrain.tile_size, 0)
	check.call(tc._ghost != null and tc._ghost.visible, "PT1-2.1: Ghost building preview is visible when a building tool hovers a valid tile")
	check.call(tc._ghost.mesh == expected_mesh, "PT1-2.1: Ghost preview uses the real LandmarkBuilder mesh for the chosen building")
	check.call(tc._ghost_mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and tc._ghost_mat.albedo_color.a < 0.9,
		"PT1-2.1: Ghost building preview is see-through")
	check.call(tc._ghost_mat.albedo_color.g > tc._ghost_mat.albedo_color.r,
		"PT1-2.1: Ghost building preview is tinted green where it can be built")
	var ts: float = world.terrain.tile_size
	var expected_pos: Vector3 = Vector3((10.0 + float(sz.x) * 0.5) * ts, UtilityView.footprint_ground(world, Vector2i(10, 10), sz), (10.0 + float(sz.y) * 0.5) * ts)
	check.call(tc._ghost.transform.origin.distance_to(expected_pos) < 0.01,
		"PT1-2.1: Ghost building preview sits at the footprint center on the ground")
	check.call(not tc.preview_building.is_empty() and hint._cost.text.contains(UiTheme.money(int(def["cost"]))),
		"PT1-2.1: Building preview shows its price in the tool hint (%s)" % hint._cost.text)

	# 2. Moving the mouse moves the see-through building to the new tile.
	tc.tool_state.hovered_tile = Vector2i(14, 12)
	tc._refresh_highlight()
	var moved_pos: Vector3 = Vector3((14.0 + float(sz.x) * 0.5) * ts, UtilityView.footprint_ground(world, Vector2i(14, 12), sz), (12.0 + float(sz.y) * 0.5) * ts)
	check.call(tc._ghost.visible and tc._ghost.transform.origin.distance_to(moved_pos) < 0.01,
		"PT1-2.1: Ghost building preview follows the mouse to new tiles")

	# 3. Hovering an invalid spot (water) keeps the ghost visible and turns it red.
	tc.tool_state.hovered_tile = Vector2i(18, 18)
	tc._refresh_highlight()
	check.call(tc._ghost.visible, "PT1-2.1: Ghost building preview stays visible over an invalid tile")
	check.call(tc._ghost_mat.albedo_color.r > tc._ghost_mat.albedo_color.g,
		"PT1-2.1: Ghost building preview turns red where it cannot be built")

	# 4. Utility buildings also show their real mesh; line tools (power_line) do not show a building ghost.
	tc.tool_state.service_id = "wind_turbine"
	tc.tool_state.set_mode(ToolState.Mode.UTILITY)
	tc.tool_state.hovered_tile = Vector2i(8, 8)
	tc._refresh_highlight()
	check.call(tc._ghost.visible and tc._ghost.mesh == LandmarkBuilder.get_mesh("wind_turbine", Vector2i(1, 1), ts, 0),
		"PT1-2.1: Utility buildings show their real see-through mesh")

	tc.tool_state.service_id = "power_line"
	tc.tool_state.set_mode(ToolState.Mode.UTILITY)
	tc.tool_state.hovered_tile = Vector2i(8, 8)
	tc._refresh_highlight()
	check.call(not tc._ghost.visible, "PT1-2.1: Line tools do not show a building ghost")

	# 5. Putting the tool away hides the ghost and clears preview_building.
	tc.tool_state.service_id = "police_station"
	tc.tool_state.set_mode(ToolState.Mode.SERVICE)
	tc.tool_state.hovered_tile = Vector2i(10, 10)
	tc._refresh_highlight()
	check.call(tc._ghost.visible, "PT1-2.1: Ghost visible before putting tool away")
	tc.put_tool_away()
	check.call(not tc._ghost.visible and tc.preview_building.is_empty(),
		"PT1-2.1: Ghost building preview disappears when the tool is put away")

	hint.free()
	tc.free()
