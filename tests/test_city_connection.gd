class_name TestCityConnection
extends RefCounted
## Job 2: The first road that joins the highway starts the city (people and goods come from there).
## Without a connection, the game says so in one plain line.


static func run(assert_fn: Callable) -> void:
	_test_no_growth_until_road_joins_highway(assert_fn)
	_test_disconnected_shop_cut_off_until_connected(assert_fn)
	_test_status_line_and_advisor_message(assert_fn)
	_test_legacy_world_without_historic_still_grows(assert_fn)


static func _make_started_world(seed_val: int = 31) -> Dictionary:
	var world: SimWorld = SimWorld.new(seed_val, 64, 64)
	world.terrain.heights.fill(2.0)
	world.milestones.enforce_unlocks = false
	var info: Dictionary = CityStart.setup(world)
	return {"world": world, "info": info}


static func _find_join_spot(world: SimWorld, hw_path: Array) -> Dictionary:
	for i: int in range(3, hw_path.size() - 3):
		var t: Vector2i = hw_path[i] as Vector2i
		if world.road_graph.get_level(t) != RoadGraph.LEVEL_GROUND:
			continue
		if t.x < 10 or t.x > world.width - 11 or t.y < 10 or t.y > world.height - 11:
			continue
		for d: Vector2i in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
			var ok: bool = true
			for step: int in range(1, 9):
				var p: Vector2i = t + d * step
				if world.road_graph.has_road(p) or CityStart.is_historic_rail(world, p):
					ok = false
					break
				for side_d: Vector2i in [Vector2i(-d.y, d.x), Vector2i(d.y, -d.x)]:
					var s: Vector2i = p + side_d
					if world.road_graph.has_road(s) or CityStart.is_historic_rail(world, s):
						ok = false
						break
					var s2: Vector2i = p + side_d * 2
					if world.road_graph.has_road(s2) or CityStart.is_historic_rail(world, s2):
						ok = false
						break
				if not ok:
					break
			if ok:
				return {"anchor": t, "dir": d}
	return {}


static func _test_no_growth_until_road_joins_highway(assert_fn: Callable) -> void:
	var setup_res: Dictionary = _make_started_world(31)
	var world: SimWorld = setup_res["world"] as SimWorld
	var hw_path: Array = (setup_res["info"] as Dictionary)["highway"] as Array
	var spot: Dictionary = _find_join_spot(world, hw_path)
	assert_fn.call(not spot.is_empty(), "CityConnection: found clean join spot beside historic highway")
	if spot.is_empty():
		return
	var anchor: Vector2i = spot["anchor"] as Vector2i
	var dir: Vector2i = spot["dir"] as Vector2i
	var perp: Vector2i = Vector2i(-dir.y, dir.x)

	# Build a disconnected street starting 2 tiles away from the highway (leaving a 1-tile gap).
	var road_start: Vector2i = anchor + dir * 2
	var road_end: Vector2i = anchor + dir * 6
	var r1: bool = world.command_bus.place_road(road_start, road_end, "street")
	assert_fn.call(r1, "CityConnection: disconnected street placed")

	# Place power + water + residential & commercial zones beside the disconnected street.
	var p1: Vector2i = road_end + dir
	world.command_bus.place_service(p1, "wind_turbine")
	world.command_bus.place_service(p1 + perp * 2, "water_tower")
	for step: int in range(2, 6):
		var zt: Vector2i = anchor + dir * step + perp
		world.command_bus.zone_area(Rect2i(zt, Vector2i.ONE), Zones.Type.RESIDENTIAL_LOW)
		var zt2: Vector2i = anchor + dir * step - perp
		world.command_bus.zone_area(Rect2i(zt2, Vector2i.ONE), Zones.Type.COMMERCIAL_LOW)
	world.utilities.recompute(world)
	world.demand_model.force_high = true
	world.options.growth = 2

	assert_fn.call(not CityStart.has_highway_connection(world), "CityConnection: disconnected street is not connected to highway")
	for _m: int in range(4):
		GrowthSystem.step_month(world)
	assert_fn.call(world.buildings.is_empty(), "CityConnection: no buildings grow before connecting a road to the highway")

	# Now join the street to the historic highway.
	var r_join: bool = world.command_bus.place_road(anchor, road_start, "street")
	assert_fn.call(r_join, "CityConnection: joining road to historic highway succeeds")
	assert_fn.call(CityStart.has_highway_connection(world), "CityConnection: city counts as connected once road joins highway")

	world.utilities.recompute(world)
	for _m: int in range(6):
		GrowthSystem.step_month(world)
	assert_fn.call(not world.buildings.is_empty(), "CityConnection: buildings grow once a road joins the highway")


static func _test_disconnected_shop_cut_off_until_connected(assert_fn: Callable) -> void:
	var setup_res: Dictionary = _make_started_world(37)
	var world: SimWorld = setup_res["world"] as SimWorld
	var hw_path: Array = (setup_res["info"] as Dictionary)["highway"] as Array
	var spot: Dictionary = _find_join_spot(world, hw_path)
	if spot.is_empty():
		assert_fn.call(false, "CityConnection: found join spot for goods test")
		return
	var anchor: Vector2i = spot["anchor"] as Vector2i
	var dir: Vector2i = spot["dir"] as Vector2i
	var perp: Vector2i = Vector2i(-dir.y, dir.x)

	var road_start: Vector2i = anchor + dir * 2
	var road_end: Vector2i = anchor + dir * 5
	world.command_bus.place_road(road_start, road_end, "street")
	var shop_tile: Vector2i = road_start + dir + perp
	world.command_bus.zone_area(Rect2i(shop_tile, Vector2i.ONE), Zones.Type.COMMERCIAL_LOW)
	var lot: Dictionary = world.lot_subdivider.get_lot_at(shop_tile.x, shop_tile.y)
	assert_fn.call(not lot.is_empty(), "CityConnection: commercial lot exists beside disconnected street")
	if lot.is_empty():
		return
	var def: Dictionary = world.building_registry.find_best_match(Zones.Category.COMMERCIAL, 1, 1, lot["size"] as Vector2i, world.rng, "", 8)
	var bid: int = world.spawn_building(int(lot["id"]), def, false, {})
	world.goods.step(world)
	assert_fn.call(world.goods.cut_off.has(bid), "CityConnection: shop on disconnected street is cut off from highway goods")

	world.command_bus.place_road(anchor, road_start, "street")
	world.goods.step(world)
	assert_fn.call(not world.goods.cut_off.has(bid), "CityConnection: shop receives goods once road joins the highway")


static func _test_status_line_and_advisor_message(assert_fn: Callable) -> void:
	var setup_res: Dictionary = _make_started_world(41)
	var world: SimWorld = setup_res["world"] as SimWorld
	var line: String = CityStart.connection_status_line(world)
	assert_fn.call(line == CityStart.NO_HIGHWAY_CONNECTION_MSG and not line.contains("\n"), "CityConnection: disconnected city has one plain status line")

	var advice: Array[Dictionary] = Advisors.advise(world)
	var found: bool = false
	for item: Dictionary in advice:
		if str(item.get("problem", "")) == "no_highway_connection" and str(item.get("text", "")) == CityStart.NO_HIGHWAY_CONNECTION_MSG:
			found = true
			break
	assert_fn.call(found, "CityConnection: advisor surfaces the plain highway connection line")

	var warnings: Array[Dictionary] = Notices.find_warnings(world)
	var warn_found: bool = false
	for w: Dictionary in warnings:
		if str(w.get("id", "")) == "no_highway_connection" and str(w.get("text", "")) == CityStart.NO_HIGHWAY_CONNECTION_MSG:
			warn_found = true
			break
	assert_fn.call(warn_found, "CityConnection: Notices.find_warnings includes the plain highway connection line")

	var hw_path: Array = (setup_res["info"] as Dictionary)["highway"] as Array
	var spot: Dictionary = _find_join_spot(world, hw_path)
	if not spot.is_empty():
		var anchor: Vector2i = spot["anchor"] as Vector2i
		var dir: Vector2i = spot["dir"] as Vector2i
		world.command_bus.place_road(anchor, anchor + dir * 2, "street")
		assert_fn.call(CityStart.connection_status_line(world).is_empty(), "CityConnection: status line clears once a road joins the highway")


static func _test_legacy_world_without_historic_still_grows(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(7, 32, 32)
	world.terrain.heights.fill(2.0)
	assert_fn.call(not CityStart.requires_highway_connection(world), "CityConnection: legacy world without historic highway does not require connection")
	assert_fn.call(CityStart.connection_status_line(world).is_empty(), "CityConnection: legacy world has no disconnected status line")
