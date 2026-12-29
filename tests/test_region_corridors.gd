extends RefCounted
## The preview and actual new-city placement must agree across shared borders.


class LakeLand extends RegionLand:
	func height(gx: int, gy: int) -> float:
		# A lake between the two entrances, with a dry detour to either side.
		return -4.0 if gx >= 44 and gx < 76 and gy >= 43 and gy < 87 else 4.0


class CoastLand extends RegionLand:
	func height(_gx: int, gy: int) -> float:
		return -4.0 if gy >= 104 else 4.0


static func run(check: Callable) -> void:
	var land: RegionLand = LakeLand.new(1)
	var dims: Vector2i = Vector2i(128, 128)
	var north: Dictionary = RegionCorridors.plan(land, Vector2i.ZERO, dims)
	var south: Dictionary = RegionCorridors.plan(land, Vector2i(0, 128), dims)
	var combined: Dictionary = RegionCorridors.plan(land, Vector2i.ZERO, Vector2i(128, 256))
	var valid: bool = not north["highways"].is_empty() and not north["rails"].is_empty() and not south["highways"].is_empty() and not south["rails"].is_empty()
	check.call(valid, "Both neighbouring plots have real shared route plans")
	if not valid:
		return
	var north_hw: Array[Vector2i] = north["highways"][0]
	var south_hw: Array[Vector2i] = south["highways"][0]
	var north_rail: Array[Vector2i] = north["rails"][0]
	var south_rail: Array[Vector2i] = south["rails"][0]
	check.call(north_hw.back() + Vector2i.DOWN == south_hw.front() + Vector2i(0, 128), "Region highway reaches the same tile on both sides of a boundary")
	check.call(north_rail.back() + Vector2i.DOWN == south_rail.front() + Vector2i(0, 128), "Region railway reaches the same tile on both sides of a boundary")
	var joined: bool = combined["highways"].size() == 1 and combined["rails"].size() == 1
	check.call(joined, "A two-cell plot joins its shared historic route segments")
	check.call(joined and combined["highways"][0].size() == north_hw.size() + south_hw.size() and combined["rails"][0].size() == north_rail.size() + south_rail.size(), "Changing the plot size does not alter the global routes")
	var continuous: bool = true
	var dry: bool = true
	var no_overlap: bool = true
	for path: Array[Vector2i] in [north_hw, north_rail]:
		for i: int in range(path.size()):
			var tile: Vector2i = path[i]
			dry = dry and land.height(tile.x, tile.y) > 0.0
			if i > 0:
				continuous = continuous and path[i - 1].distance_squared_to(tile) == 1
	for tile: Vector2i in north_rail:
		no_overlap = no_overlap and not north_hw.has(tile)
	check.call(continuous and no_overlap, "Planned railway and highway use continuous, non-overlapping tiles")
	check.call(dry, "The corridor planner detours around an inland lake rather than crossing it")
	var world: SimWorld = SimWorld.new(41, dims.x, dims.y)
	land.apply(world, Vector2i.ZERO)
	world.wide.land_from_region = true
	var funds: int = world.funds
	var actual: Dictionary = CityStart.setup_region(world, land, Vector2i.ZERO)
	check.call(actual == north, "Preview and new city use exactly the same planned routes")
	var placed: bool = world.road_graph.extras.historic.size() == north_hw.size() and world.transit.historic_rail.size() == north_rail.size()
	for tile: Vector2i in north_hw:
		placed = placed and CityStart.is_historic_highway(world, tile)
	for tile: Vector2i in north_rail:
		placed = placed and CityStart.is_historic_rail(world, tile)
	check.call(placed, "The shared plan is actually built, not merely drawn on the region map")
	check.call(world.transit.rail_sides().has("north") and world.transit.rail_sides().has("south"), "Both railway entrances are registered with existing border tools")
	check.call(world.neighbours.has_edge_connection(world, "highway", "north") and world.neighbours.has_edge_connection(world, "highway", "south"), "Both highway entrances are registered with existing border tools")
	check.call(world.funds == funds and not world.wide.founded and world.road_graph.total_upkeep() == 0 and world.transit.upkeep() == 0, "Through-routes preserve the free starter and do not found the city")
	check.call(CityStart.setup_region(world, land, Vector2i.ZERO).is_empty(), "Applying the region starter to an already built city changes nothing")
	var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	check.call(loaded != null and loaded.transit.historic_rail == world.transit.historic_rail and loaded.road_graph.extras.historic == world.road_graph.extras.historic, "Regional through-routes survive save and reload")
	var coast: Dictionary = RegionCorridors.plan(CoastLand.new(1), Vector2i.ZERO, dims)
	check.call(not coast["highways"].is_empty() and (coast["highways"][0] as Array).back().y < 104, "A coast without a shared dry exit ends inland rather than creating a sea-long bridge")
	var real: RegionLand = RegionLand.new(1, 2)
	var a: Dictionary = RegionCorridors.plan(real, Vector2i.ZERO, dims)
	var b: Dictionary = RegionCorridors.plan(real, Vector2i.ZERO, dims)
	check.call(a == b and not a["highways"].is_empty() and not a["rails"].is_empty(), "Real region terrain produces repeatable shared starter plans")

	var narrow_coast: Vector2i = Vector2i(128, 640)
	var coast_plan: Dictionary = RegionCorridors.plan(real, narrow_coast, dims)
	var facing: Vector2i = RegionCorridors._portal(real, narrow_coast, 0)
	check.call(facing.x >= 0 and not coast_plan["highways"].is_empty() and not coast_plan["rails"].is_empty() and coast_plan["highways"][0].front() == Vector2i(facing.x, 0) and coast_plan["rails"][0].front() == Vector2i(facing.y, 0),
		"A narrow dry coastal plot still connects to its neighbour instead of losing the shared entrance")

	var region: RegionMap = RegionMap.new()
	region.generate(7)
	var host: WorldHost = WorldHost.new()
	host.region = region
	var actual_city: SimWorld = host.new_world_on_plot(0, "Regional route test")
	check.call(actual_city != null and actual_city.wide.region_seed == 7 and actual_city.wide.land_from_region, "The actual New City plot path keeps the selected region instead of defaulting to region 1")
	if actual_city != null:
		var expected: Dictionary = RegionCorridors.preview_plot(region, 0)
		var matches: bool = not expected["highways"].is_empty() and not expected["rails"].is_empty()
		for path: Array[Vector2i] in expected["highways"]:
			for tile: Vector2i in path:
				matches = matches and CityStart.is_historic_highway(actual_city, tile)
		for path: Array[Vector2i] in expected["rails"]:
			for tile: Vector2i in path:
				matches = matches and CityStart.is_historic_rail(actual_city, tile)
		check.call(matches, "The actual New City opening path builds the selected region's preview routes")
	region.plots[0]["status"] = "player"
	var saved_plot: Dictionary = RegionCorridors.preview_plot(region, 0)
	check.call(saved_plot["highways"].is_empty() and saved_plot["rails"].is_empty(), "Existing cities are excluded from the proposed starter overlay")
	host.free()
