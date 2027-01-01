class_name TestResponse
extends RefCounted
## Police, fire and health have to drive: far or jammed streets are served less, and their vehicles add traffic.

const AT: Vector2i = Vector2i(4, 8)


static func run(check: Callable) -> void:
	check.call(ResponseTimes.factor(0.5) == 1.0 and ResponseTimes.factor(9.0) == ResponseTimes.FLOOR, "Response: full within the target, never below the floor")
	_test_distance_and_jam(check)
	_test_calls(check)


static func _city() -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 256, 32)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 100000000
	world.command_bus.place_road(Vector2i(2, 10), Vector2i(250, 10), "street")
	world.command_bus.place_service(AT, "police_station")
	for n: int in range(20):
		world.command_bus.extend(AT, "police_level")
	return world


static func _test_distance_and_jam(check: Callable) -> void:
	var world: SimWorld = _city()
	var near: Vector2i = Vector2i(20, 9)
	var far: Vector2i = Vector2i(104, 9)
	world.services.recompute(world)
	var response: ResponseTimes = world.services.response
	var call: Array = response.from_station(world, Vector2i(4, 10))
	var near_minutes: float = response.to_tile(call, near.y * 256 + near.x)
	var far_minutes: float = response.to_tile(call, far.y * 256 + far.x)
	check.call(absf(near_minutes - 16.0 * 8.0 / 500.0) < 0.05 and far_minutes > 1.5, "Response: minutes follow the road (%.2f, %.2f)" % [near_minutes, far_minutes])
	var quiet: float = world.coverage_police_layer.get_value(far.x, far.y)
	var close: float = world.coverage_police_layer.get_value(near.x, near.y)
	check.call(quiet > 0.0 and quiet < close, "Response: a far home gets less")
	var eid: int = world.road_graph.get_edge_for_tile(far + Vector2i(0, 1))
	world.traffic.edge_volumes[eid] = 2400.0
	world.traffic.counted += 1
	world.services.dirty = false
	world.services.note_jams(world)
	check.call(world.services.dirty, "Response: a new jam asks for coverage again")
	world.services.recompute(world)
	check.call(world.coverage_police_layer.get_value(far.x, far.y) < quiet, "Response: a jam slows the cars and weakens the service")
	# A street of its own, not joined to the station's.
	world.command_bus.place_road(Vector2i(20, 16), Vector2i(40, 16), "street")
	world.services.recompute(world)
	call = world.services.response.from_station(world, Vector2i(4, 10))
	check.call(world.services.response.to_tile(call, 17 * 256 + 30) >= ResponseTimes.TOO_LONG, "Response: there is no way to a street that is not joined")


static func _test_calls(check: Callable) -> void:
	var world: SimWorld = _city()
	world.command_bus.zone_area(Rect2i(30, 8, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	var home: int = world.spawn_building(int(world.lot_subdivider.get_lot_at(30, 8)["id"]), world.building_registry.get_def("res_l_t1_2x2"), false)
	world.aging.set_mix(world.buildings[home], world.aging.split_residents(40))
	world.traffic.step(world)
	var eid: int = world.road_graph.get_edge_for_tile(Vector2i(10, 10))
	check.call(float(world.traffic.edge_volumes.get(eid, 0.0)) >= 22.0, "Response: police cars are on the road (%.0f)" % float(world.traffic.edge_volumes.get(eid, 0.0)))
