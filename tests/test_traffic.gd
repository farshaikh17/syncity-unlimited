class_name TestTraffic
extends RefCounted
## Unit tests for TrafficSystem commute routing, blocked-road detour, out-of-range unemployment, and abandonment (§8).


static func run(assert_fn: Callable) -> void:
	_test_blocked_road_increases_commute(assert_fn)
	_test_disconnected_or_out_of_range_causes_unemployment_and_abandonment(assert_fn)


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
