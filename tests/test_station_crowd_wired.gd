class_name TestStationCrowdWired
extends RefCounted


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(9, 96, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 5000000
	world.command_bus.place_road(Vector2i(4, 20), Vector2i(80, 20), "road")
	var made: bool = world.command_bus.build_transit_line("bus", [Vector2i(8, 20), Vector2i(40, 20), Vector2i(70, 20)], 3)
	assert_fn.call(made, "Station crowds: a bus line is made")
	if not made:
		return
	world.command_bus.zone_area(Rect2i(4, 18, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	world.spawn_building(int(world.lot_subdivider.get_lot_at(4, 18)["id"]), world.building_registry.get_def("res_l_t1_2x2"), false)
	var line: Dictionary = world.transit.lines.values()[0] as Dictionary
	assert_fn.call(world.transit.worst_crowd(line).is_empty(), "Station crowds: an empty line has no crowded stop")
	line["daily_riders"] = 30000.0
	line["stop_riders"] = [6000.0, 20000.0, 4000.0]
	line["headway"] = 10.0
	line["load"] = 1.5
	var worst: Dictionary = world.transit.worst_crowd(line)
	assert_fn.call(not worst.is_empty() and int(worst.get("stop", -1)) == 1 and worst["tile"] == Vector2i(40, 20), "Station crowds: the busiest stop is named")
	var said: Array = Advisors.advise(world).filter(func(a: Dictionary) -> bool: return a["problem"] == "station_crowd")
	assert_fn.call(said.size() == 1 and said[0]["tile"] == Vector2i(40, 20), "Station crowds: the transport adviser points at it")
	var before: float = float(world.transit.stop_crowd(line, 1)["platform_fullness"])
	line["stop_riders"] = [6000.0, 3000.0, 4000.0]
	var quiet: float = float(world.transit.stop_crowd(line, 1)["platform_fullness"])
	line["up"] = {"station": 2}
	assert_fn.call(quiet < before and float(world.transit.stop_crowd(line, 1)["platform_fullness"]) < quiet, "Station crowds: fewer riders and a bigger station ease it")
