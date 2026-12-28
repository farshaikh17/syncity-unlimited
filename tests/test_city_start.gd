class_name TestCityStart
extends RefCounted
## Job 1: Every new empty map starts with one historic highway and one historic railway coming in from the edge.
## They follow the land, cross water on bridges, reach a sensible town site, and cannot be edited, removed or built over.


static func run(assert_fn: Callable) -> void:
	_test_basic_setup_and_protection(assert_fn)
	_test_water_bridge_crossing(assert_fn)
	_test_save_load_and_old_save(assert_fn)
	_test_idle_budget_and_guide(assert_fn)
	_test_lake_and_shore_avoidance(assert_fn)


static func _test_basic_setup_and_protection(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(7, 48, 48)
	world.terrain.heights.fill(2.0)
	world.milestones.enforce_unlocks = false
	var funds_before: int = world.funds
	var info: Dictionary = CityStart.setup(world)
	var hw: Array = info.get("highway", []) as Array
	var rail: Array = info.get("rail", []) as Array

	assert_fn.call(hw.size() >= 6, "CityStart: empty map gets a historic highway from the edge")
	assert_fn.call(rail.size() >= 6, "CityStart: empty map gets a historic railway from the edge")
	assert_fn.call(world.funds == funds_before, "CityStart: starting highway and railway are free")
	assert_fn.call(not world.wide.founded, "CityStart: starting highway and railway do not mark the city founded")
	assert_fn.call(world.transit.external_rails.size() == 1, "CityStart: exactly one starting railway corridor exists")
	var hw0: Vector2i = hw[0] as Vector2i
	var rail0: Vector2i = rail[0] as Vector2i
	assert_fn.call(_on_edge(hw0, world.width, world.height), "CityStart: historic highway starts on the map edge")
	assert_fn.call(_on_edge(rail0, world.width, world.height), "CityStart: historic railway starts on the map edge")
	assert_fn.call(not world.terrain.is_water_tile((hw[hw.size() - 1] as Vector2i).x, (hw[hw.size() - 1] as Vector2i).y), "CityStart: historic highway reaches dry land")
	assert_fn.call(world.neighbours.roads_out == 1, "CityStart: starting highway connects one edge to the outside world")

	# Pick a middle tile of the historic highway and historic railway.
	var hw_mid: Vector2i = hw[hw.size() / 2] as Vector2i
	var rail_mid: Vector2i = rail[rail.size() / 2] as Vector2i
	assert_fn.call(CityStart.is_historic_highway(world, hw_mid), "CityStart: highway tile is marked historic")
	assert_fn.call(CityStart.is_historic_rail(world, rail_mid), "CityStart: railway tile is marked historic")

	# Bulldozing either fails with a plain reason and leaves both intact.
	var bz_hw: bool = world.command_bus.bulldoze(Rect2i(hw_mid, Vector2i.ONE))
	assert_fn.call(not bz_hw and world.road_graph.has_road(hw_mid), "CityStart: historic highway cannot be bulldozed")
	assert_fn.call(world.last_action_error == CityStart.HISTORIC_HIGHWAY_MSG, "CityStart: bulldozing historic highway explains why")
	var bz_rail: bool = world.command_bus.bulldoze(Rect2i(rail_mid, Vector2i.ONE))
	assert_fn.call(not bz_rail and CityStart.is_historic_rail(world, rail_mid), "CityStart: historic railway cannot be bulldozed")
	assert_fn.call(world.last_action_error == CityStart.HISTORIC_RAIL_MSG, "CityStart: bulldozing historic railway explains why")

	# Overwriting/editing historic highway fails with a plain reason.
	var hw_next: Vector2i = hw[hw.size() / 2 + 1] as Vector2i
	var overwrite: bool = world.command_bus.place_road(hw_mid, hw_next, "street")
	assert_fn.call(not overwrite and world.road_graph.get_road_type(hw_mid) == "highway", "CityStart: dragging a street along historic highway is blocked")
	assert_fn.call(world.last_action_error == CityStart.HISTORIC_HIGHWAY_MSG, "CityStart: overwriting historic highway explains why")
	var toll_ok: bool = world.command_bus.toll_click(hw_mid)
	assert_fn.call(not toll_ok and world.last_action_error == CityStart.HISTORIC_HIGHWAY_MSG, "CityStart: tolls cannot be added to historic highway")
	var bus_ok: bool = world.command_bus.toggle_bus_lane(hw_mid, hw_mid)
	assert_fn.call(not bus_ok and world.last_action_error == CityStart.HISTORIC_HIGHWAY_MSG, "CityStart: bus lanes cannot be added to historic highway")

	# Building a road, zone, or service over the historic railway fails with a plain reason.
	var road_over_rail: bool = world.command_bus.place_road(rail_mid, rail_mid + Vector2i(2, 0), "street")
	assert_fn.call(not road_over_rail and world.last_action_error == CityStart.HISTORIC_RAIL_MSG, "CityStart: road cannot be built over historic railway")
	var zone_over_rail: bool = world.command_bus.zone_area(Rect2i(rail_mid, Vector2i.ONE), Zones.Type.RESIDENTIAL_LOW)
	assert_fn.call(not zone_over_rail and world.last_action_error == CityStart.HISTORIC_RAIL_MSG, "CityStart: zone cannot be painted over historic railway")
	var srv_over_rail: bool = world.command_bus.place_service(rail_mid, "park")
	assert_fn.call(not srv_over_rail and world.last_action_error == CityStart.HISTORIC_RAIL_MSG, "CityStart: service cannot be built on historic railway")

	# Connecting an ordinary street perpendicularly to the historic highway succeeds.
	var dir: Vector2i = hw_next - hw_mid
	var perp: Vector2i = Vector2i(-dir.y, dir.x)
	if not world.terrain.in_tile_bounds((hw_mid + perp * 3).x, (hw_mid + perp * 3).y) or CityStart.is_historic_rail(world, hw_mid + perp):
		perp = -perp
	var join_ok: bool = world.command_bus.place_road(hw_mid, hw_mid + perp * 3, "street")
	assert_fn.call(join_ok, "CityStart: player can connect a street to the historic highway")
	assert_fn.call(world.road_graph.get_road_type(hw_mid) == "highway" and world.road_graph.get_level(hw_mid) == RoadGraph.LEVEL_RAMP, "CityStart: joining tile stays highway with a ramp")


static func _test_water_bridge_crossing(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(13, 48, 48)
	world.terrain.heights.fill(2.0)
	# Carve a moat around the central island so any route from the edge to the town site must cross water on a bridge.
	var stride: int = world.width + 1
	for y: int in range(world.height + 1):
		for x: int in range(world.width + 1):
			var ring: int = mini(mini(x, world.width - x), mini(y, world.height - y))
			if ring >= 8 and ring <= 11:
				world.terrain.heights[y * stride + x] = -4.0
	var info: Dictionary = CityStart.setup(world)
	var hw: Array = info.get("highway", []) as Array
	var bridge_tiles: int = 0
	for t_v: Variant in hw:
		var t: Vector2i = t_v as Vector2i
		if world.terrain.is_water_tile(t.x, t.y):
			assert_fn.call(world.road_graph.get_level(t) == RoadGraph.LEVEL_BRIDGE, "CityStart: historic highway crosses water on a bridge")
			bridge_tiles += 1
	assert_fn.call(bridge_tiles > 0, "CityStart: water moat produced highway bridge tiles")


static func _test_save_load_and_old_save(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(19, 48, 48)
	world.terrain.heights.fill(2.0)
	var info: Dictionary = CityStart.setup(world)
	var hw0: Vector2i = (info["highway"] as Array)[0] as Vector2i
	var rail0: Vector2i = (info["rail"] as Array)[0] as Vector2i
	var saved: Dictionary = SaveLoad.save_to_dict(world)
	var loaded: SimWorld = SaveLoad.load_from_dict(saved)
	assert_fn.call(loaded != null and CityStart.is_historic_highway(loaded, hw0), "CityStart: historic highway survives save/load")
	assert_fn.call(loaded != null and CityStart.is_historic_rail(loaded, rail0), "CityStart: historic railway survives save/load")

	# Simulate an old save without historic/external_rails keys.
	var old_data: Dictionary = saved.duplicate(true)
	var rt: Dictionary = old_data["runtime"] as Dictionary
	(rt["road_extras"] as Dictionary).erase("historic")
	(rt["transit"] as Dictionary).erase("external_rails")
	(rt["transit"] as Dictionary).erase("historic_rail")
	var old_loaded: SimWorld = SaveLoad.load_from_dict(old_data)
	assert_fn.call(old_loaded != null, "CityStart: old saves without historic fields still load cleanly")


static func _on_edge(t: Vector2i, w: int, h: int) -> bool:
	return t.x == 0 or t.y == 0 or t.x == w - 1 or t.y == h - 1


static func _test_idle_budget_and_guide(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(7, 48, 48)
	world.terrain.heights.fill(2.0)
	var info: Dictionary = CityStart.setup(world)
	var funds: int = world.funds
	assert_fn.call(world.road_graph.total_upkeep() == 0 and world.transit.upkeep() == 0, "CityStart: historic infrastructure has no city upkeep")
	assert_fn.call(GuidePanel.first_open_step(world) == 0, "CityStart: historic highway does not complete the first guide step")
	world.tick(30 * 24)
	assert_fn.call(world.month_count >= 24 and world.funds == funds, "CityStart: 24 unattended months keep all starting money")
	var saved: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	assert_fn.call(saved != null and saved.road_graph.total_upkeep() == 0 and saved.transit.upkeep() == 0, "CityStart: historic upkeep immunity survives a save")
	# Ordinary streets still incur normal upkeep and count toward the guide.
	var placed: bool = world.command_bus.place_road(Vector2i(2, 2), Vector2i(13, 2), "street")
	assert_fn.call(placed and world.road_graph.total_upkeep() == 12, "CityStart: twelve player streets retain their normal upkeep")
	assert_fn.call(placed and GuidePanel.first_open_step(world) == 1, "CityStart: twelve player streets complete the guide's road step")
	assert_fn.call(not (info["highway"] as Array).is_empty(), "CityStart: budget test really has an inherited highway")


static func _test_lake_and_shore_avoidance(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(23, 48, 48)
	world.terrain.heights.fill(3.0)
	for y: int in range(13, 35):
		for x: int in range(17, 32):
			var inner: bool = x >= 20 and x <= 28 and y >= 16 and y <= 31
			world.terrain.set_corner_height(x, y, -3.0 if inner else 0.6)
	var highway: Array[Vector2i] = CityStart.route_corridor(world, Vector2i(0, 22), Vector2i(45, 22))
	var forbidden: Dictionary = {}
	var avoided: bool = highway.size() > 45
	for t: Vector2i in highway:
		forbidden[t] = true
		avoided = avoided and world.terrain.get_tile_height(t.x, t.y) >= world.terrain.sea_level + CityStart.SHORE_HEIGHT
	assert_fn.call(avoided, "CityStart: highway takes an inland detour around a lake and its beach")
	var rail: Array[Vector2i] = CityStart.route_corridor(world, Vector2i(0, 27), Vector2i(45, 27), forbidden)
	var rail_avoided: bool = rail.size() > 45
	for t: Vector2i in rail:
		rail_avoided = rail_avoided and not forbidden.has(t) and world.terrain.get_tile_height(t.x, t.y) >= world.terrain.sea_level + CityStart.SHORE_HEIGHT
	assert_fn.call(rail_avoided, "CityStart: railway avoids the lake, beach and highway when there is a land route")
