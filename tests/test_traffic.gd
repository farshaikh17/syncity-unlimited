class_name TestTraffic
extends RefCounted
## Unit tests for TrafficSystem commute routing, blocked-road detour, out-of-range unemployment, and abandonment (§8).


static func run(assert_fn: Callable) -> void:
	_test_blocked_road_increases_commute(assert_fn)
	_test_disconnected_or_out_of_range_causes_unemployment_and_abandonment(assert_fn)
	_test_drivers_share_two_roads(assert_fn)
	_test_jams_cost_time(assert_fn)


## Homes on the left, jobs on the right, the short road at y=10 and one a little longer at y=14.
static func _two_roads(residents: int, second: bool, kind: String = "street") -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	world.milestones.enforce_unlocks = false
	world.command_bus.place_road(Vector2i(2, 10), Vector2i(40, 10), kind)
	if second:
		world.command_bus.place_road(Vector2i(4, 10), Vector2i(4, 14), kind)
		world.command_bus.place_road(Vector2i(4, 14), Vector2i(36, 14), kind)
		world.command_bus.place_road(Vector2i(36, 10), Vector2i(36, 14), kind)
		world.command_bus.set_junction(Vector2i(4, 10), "lights")
		world.command_bus.set_junction(Vector2i(36, 10), "lights")
	world.command_bus.zone_area(Rect2i(2, 8, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(38, 8, 2, 2), Zones.Type.INDUSTRIAL_LOW)
	var home: int = world.spawn_building(int(world.lot_subdivider.get_lot_at(2, 8)["id"]), world.building_registry.get_def("res_l_t1_2x2"), false)
	var work: int = world.spawn_building(int(world.lot_subdivider.get_lot_at(38, 8)["id"]), world.building_registry.get_def("ind_l_t1_2x2"), false)
	world.buildings[home]["residents"] = residents
	world.buildings[work]["jobs"] = residents
	world.traffic.step(world)
	return world


static func _load_at(world: SimWorld, tile: Vector2i) -> float:
	return float(world.traffic.edge_volumes.get(world.road_graph.get_edge_for_tile(tile), 0.0))


static func _journey(world: SimWorld) -> float:
	for b_v: Variant in world.buildings.values():
		if int((b_v as Dictionary)["zone_cat"]) == Zones.Category.RESIDENTIAL:
			return float((b_v as Dictionary)["last_commute_minutes"])
	return INF


static func _test_drivers_share_two_roads(assert_fn: Callable) -> void:
	var quiet: SimWorld = _two_roads(60, true)
	assert_fn.call(_load_at(quiet, Vector2i(20, 14)) == 0.0, "With few cars everyone takes the shorter road")
	var busy: SimWorld = _two_roads(1600, true)
	var short: float = _load_at(busy, Vector2i(20, 10))
	var long: float = _load_at(busy, Vector2i(20, 14))
	assert_fn.call(long > short * 0.3 and short > long * 0.3, "When the short road fills up, drivers use both (%.0f and %.0f)" % [short, long])


static func _test_jams_cost_time(assert_fn: Callable) -> void:
	var quiet: float = _journey(_two_roads(60, false))
	var jammed: float = _journey(_two_roads(1600, false))
	assert_fn.call(jammed > quiet * 2.0, "A jam makes the journey longer (%.2f against %.2f minutes)" % [jammed, quiet])
	assert_fn.call(_journey(_two_roads(1600, true)) < jammed * 0.92, "A second road shortens the journey")
	assert_fn.call(_journey(_two_roads(1600, false, "avenue")) < jammed * 0.6, "A wider road shortens the journey")


static func _test_blocked_road_increases_commute(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.terrain.heights.fill(2.0)
	# Direct road y=10 from x=2..20, plus longer detour loop y=10->y=20->x=20->y=10.
	world.command_bus.place_road(Vector2i(2, 10), Vector2i(20, 10), "street")
	world.command_bus.place_road(Vector2i(2, 10), Vector2i(2, 22), "street")
	world.command_bus.place_road(Vector2i(2, 22), Vector2i(20, 22), "street")
	world.command_bus.place_road(Vector2i(20, 10), Vector2i(20, 22), "street")

	world.command_bus.zone_area(Rect2i(2, 8, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(18, 8, 2, 2), Zones.Type.INDUSTRIAL_LOW)
	var bid_r: int = world.spawn_building(int(world.lot_subdivider.get_lot_at(2, 8)["id"]), world.building_registry.get_def("res_l_t1_2x2"), false)
	world.spawn_building(int(world.lot_subdivider.get_lot_at(18, 8)["id"]), world.building_registry.get_def("ind_l_t1_2x2"), false)

	world.traffic.step(world)
	var direct_min: float = float(world.buildings[bid_r]["last_commute_minutes"])
	assert_fn.call(direct_min > 0.0 and is_equal_approx(float(world.buildings[bid_r]["unemployed_ratio"]), 0.0), "Direct road connects workers with 0 unemployment")

	# Block direct road in the middle (x=10, y=10).
	world.command_bus.bulldoze(Rect2i(10, 10, 2, 1))
	world.traffic.step(world)
	var detour_min: float = float(world.buildings[bid_r]["last_commute_minutes"])
	assert_fn.call(detour_min > direct_min, "Blocked direct road forces detour and increases commute (%.3f > %.3f)" % [detour_min, direct_min])


static func _test_disconnected_or_out_of_range_causes_unemployment_and_abandonment(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(2, 10), Vector2i(6, 10), "street")
	world.command_bus.place_road(Vector2i(14, 10), Vector2i(18, 10), "street") # disconnected from R
	world.command_bus.place_service(Vector2i(2, 13), "wind_turbine")
	for px: int in range(2, 16):
		world.command_bus.place_service(Vector2i(px, 13), "power_line")
	world.command_bus.zone_area(Rect2i(2, 11, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(15, 11, 2, 2), Zones.Type.INDUSTRIAL_LOW)
	var bid_r: int = world.spawn_building(int(world.lot_subdivider.get_lot_at(2, 11)["id"]), world.building_registry.get_def("res_l_t1_2x2"), false)
	world.spawn_building(int(world.lot_subdivider.get_lot_at(15, 11)["id"]), world.building_registry.get_def("ind_l_t1_2x2"), false)
	world.utilities.recompute(world)

	world.tick(30) # Month 1
	assert_fn.call(is_equal_approx(float(world.buildings[bid_r]["unemployed_ratio"]), 1.0), "Unreachable jobs produce 100% unemployment")
	world.tick(60) # Months 2 and 3
	assert_fn.call(bool(world.buildings[bid_r]["abandoned"]), "3 consecutive months of >50% unemployment abandons building")
