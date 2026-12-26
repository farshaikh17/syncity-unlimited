extends RefCounted
## Public transport must supply jobs even when cars have no path between the streets.


static func run(assert_fn: Callable) -> void:
	for mode: String in ["metro", "transfer", "ferry"]:
		_test_gap(assert_fn, mode)
	_test_capacity(assert_fn)
	_test_fare_time(assert_fn)


static func _gap(world: SimWorld) -> Array[int]:
	var ids: Array[int] = TestTransit._town(world)
	world.command_bus.bulldoze(Rect2i(10, 20, 65, 1))
	return ids


static func _test_gap(assert_fn: Callable, mode: String) -> void:
	var world: SimWorld = TestTransit._world()
	var ids: Array[int] = _gap(world)
	world.traffic.step(world)
	assert_fn.call(world.traffic.unemployed_workers == world.traffic.total_workers and world.traffic.total_workers > 0, "%s: no workers can reach jobs across the road gap without transit" % mode)
	var built: bool = false
	if mode == "metro":
		built = world.command_bus.build_transit_line("metro", [Vector2i(6, 20), Vector2i(77, 20)], 8)
	elif mode == "transfer":
		built = world.command_bus.build_transit_line("metro", [Vector2i(6, 20), Vector2i(39, 20)], 8)
		built = world.command_bus.build_transit_line("metro", [Vector2i(42, 20), Vector2i(77, 20)], 8) and built
	else:
		for x: int in range(11, 74):
			for y: int in range(65):
				world.terrain.set_corner_height(x, y, -10.0)
		var left: int = 10
		var right: int = 74
		while world.terrain.is_water_tile(left, 20):
			left -= 1
		while world.terrain.is_water_tile(right, 20):
			right += 1
		built = world.command_bus.build_transit_line("ferry", [Vector2i(left, 20), Vector2i(right, 20)], 8)
	assert_fn.call(built, "%s: the fixture has a usable transit line" % mode)
	var home: Dictionary = world.buildings[ids[0]] as Dictionary
	var job: Dictionary = world.buildings[ids[1]] as Dictionary
	var home_rt: Vector2i = world.traffic.building_road_tile(home, world)
	var job_rt: Vector2i = world.traffic.building_road_tile(job, world)
	for id: int in world.transit.lines:
		world.command_bus.set_transit_line(id, {"fare": 0.0})
	var planned: Dictionary = world.transit.consider(world, home_rt, job_rt, INF)
	assert_fn.call(not planned.is_empty(), "%s: transit planner finds the route" % mode)
	world.traffic.step(world)
	assert_fn.call(world.traffic.unemployed_workers < world.traffic.total_workers, "%s: transit connects workers to jobs across the gap" % mode)
	assert_fn.call(float(home["last_commute_minutes"]) < INF and is_equal_approx(float(home["last_commute_minutes"]), float(planned.get("minutes", INF))), "%s: commute minutes reflect the transit route" % mode)
	assert_fn.call(world.transit.total_daily_riders > 0.0 and world.traffic.trip_paths.is_empty(), "%s: commuters ride transit without inventing car paths" % mode)
	if mode == "transfer":
		assert_fn.call(is_equal_approx(float(world.transit.lines[1]["daily_riders"]), float(world.transit.lines[2]["daily_riders"])) and float(world.transit.lines[1]["daily_riders"]) > 0.0, "Both transfer legs carry the same workers")
	for id: int in world.transit.lines.keys():
		world.command_bus.remove_transit_line(id)
	world.traffic.step(world)
	assert_fn.call(world.traffic.unemployed_workers == world.traffic.total_workers, "%s: removing transit disconnects the jobs again" % mode)


static func _test_capacity(assert_fn: Callable) -> void:
	var world: SimWorld = TestTransit._world()
	var ids: Array[int] = _gap(world)
	world.aging.set_mix(world.buildings[ids[0]], world.aging.split_residents(200000))
	(world.buildings[ids[1]] as Dictionary)["jobs"] = 200000
	world.command_bus.build_transit_line("metro", [Vector2i(6, 20), Vector2i(77, 20)], 1)
	world.command_bus.set_transit_line(1, {"fare": 0.0})
	world.traffic.step(world)
	assert_fn.call(world.traffic.unemployed_workers > 0 and world.traffic.unemployed_workers < world.traffic.total_workers, "A single vehicle employs some workers but cannot carry unlimited commuters")
	assert_fn.call(float(world.transit.lines[1]["load"]) <= 1.0001, "Transit-only commutes respect the line's peak capacity")


static func _test_fare_time(assert_fn: Callable) -> void:
	var world: SimWorld = TestTransit._world()
	var ids: Array[int] = _gap(world)
	world.command_bus.build_transit_line("metro", [Vector2i(6, 20), Vector2i(77, 20)], 8)
	world.command_bus.set_transit_line(1, {"fare": 0.5})
	var home: Dictionary = world.buildings[ids[0]] as Dictionary
	var job: Dictionary = world.buildings[ids[1]] as Dictionary
	var home_rt: Vector2i = world.traffic.building_road_tile(home, world)
	var job_rt: Vector2i = world.traffic.building_road_tile(job, world)
	var ride: Dictionary = world.transit.consider(world, home_rt, job_rt, INF)
	var expected: float = float(ride["minutes"]) - 0.5 * float(world.transit.cfg.get("fare_minutes_per_money", 10.0))
	world.traffic.step(world)
	assert_fn.call(is_equal_approx(float(home["last_commute_minutes"]), expected), "Elapsed commute time excludes the fare's route-choice penalty")
