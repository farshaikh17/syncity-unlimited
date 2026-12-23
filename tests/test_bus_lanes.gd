extends SceneTree
## Bus lanes: which roads can have one, what buses gain and cars lose, dragging along several stretches, undo, saves and network rebuilds.


func _init() -> void:
	var failed: Array[bool] = [false]
	run(func(ok: bool, text: String) -> void:
		if not ok:
			failed[0] = true
			printerr("[FAIL] ", text)
	)
	quit(1 if failed[0] else 0)


static func _town() -> SimWorld:
	var world: SimWorld = SimWorld.new(7, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	world.milestones.enforce_unlocks = false
	world.command_bus.place_road(Vector2i(6, 20), Vector2i(36, 20), "avenue")
	for x: int in [16, 26]:
		world.command_bus.place_road(Vector2i(x, 14), Vector2i(x, 26), "street")
	return world


static func run(assert_fn: Callable) -> void:
	_test_tool(assert_fn)
	_test_buses_pass_the_queue(assert_fn)
	_test_kept(assert_fn)


static func _test_tool(assert_fn: Callable) -> void:
	var world: SimWorld = _town()
	var rg: RoadGraph = world.road_graph
	assert_fn.call(rg.get_road_type(Vector2i(16, 20)) == "avenue", "An avenue stays an avenue where a street crosses it")
	assert_fn.call(not world.command_bus.toggle_bus_lane(Vector2i(16, 16), Vector2i(16, 16)) and world.last_action_error.contains("narrow"), "A street is too narrow for a bus lane, and the game says so")
	assert_fn.call(not world.command_bus.toggle_bus_lane(Vector2i(2, 2), Vector2i(2, 2)), "Empty land takes no bus lane")
	assert_fn.call(world.command_bus.toggle_bus_lane(Vector2i(10, 20), Vector2i(10, 20)), "One click gives an avenue a bus lane")
	assert_fn.call(rg.has_bus_lane(Vector2i(8, 20)) and rg.has_bus_lane(Vector2i(15, 20)) and not rg.has_bus_lane(Vector2i(20, 20)), "One click covers the stretch between two junctions")
	assert_fn.call(world.command_bus.toggle_bus_lane(Vector2i(10, 20), Vector2i(10, 20)) and rg.extras.bus_lane.is_empty(), "A second click gives the lane back")
	assert_fn.call(world.command_bus.toggle_bus_lane(Vector2i(30, 20), Vector2i(10, 20)), "Dragging along an avenue works")
	assert_fn.call(rg.has_bus_lane(Vector2i(10, 20)) and rg.has_bus_lane(Vector2i(20, 20)) and rg.has_bus_lane(Vector2i(30, 20)), "A drag covers every stretch it passes")
	assert_fn.call(not rg.has_bus_lane(Vector2i(16, 18)), "The side streets stay as they were")
	world.command_bus.place_shaped_road(Vector2i(6, 32), Vector2i(20, 32), "road", "straight", true)
	assert_fn.call(world.command_bus.toggle_bus_lane(Vector2i(10, 32), Vector2i(10, 32)), "A one-way road has a lane to spare")
	world.command_bus.place_road(Vector2i(6, 40), Vector2i(20, 40), "road")
	assert_fn.call(not world.command_bus.toggle_bus_lane(Vector2i(10, 40), Vector2i(10, 40)), "A two-way road has none")


static func _test_buses_pass_the_queue(assert_fn: Callable) -> void:
	var world: SimWorld = _town()
	var rg: RoadGraph = world.road_graph
	assert_fn.call(world.command_bus.build_transit_line("bus", [Vector2i(8, 20), Vector2i(34, 20)]), "The bus line is built")
	for x: int in [10, 20, 30]:
		world.traffic.edge_volumes[rg.get_edge_for_tile(Vector2i(x, 20))] = 4800.0
	rg.node_volumes = {Vector2i(16, 20): 9000.0, Vector2i(26, 20): 9000.0}
	world.transit.step_month(world)
	var line: Dictionary = world.transit.lines.values()[0] as Dictionary
	var stuck: float = float((line["legs"] as Array)[0])
	var eid: int = rg.get_edge_for_tile(Vector2i(20, 20))
	var room: float = float(rg.edges[eid]["capacity"])
	var cars: float = rg.get_edge_minutes(eid, 4800.0)
	world.command_bus.toggle_bus_lane(Vector2i(8, 20), Vector2i(34, 20))
	var free: float = float((line["legs"] as Array)[0])
	assert_fn.call(free < stuck * 0.6, "A bus lane takes the bus past the queue at once (%.2f min, was %.2f)" % [free, stuck])
	assert_fn.call(float(rg.edges[eid]["capacity"]) < room * 0.6, "Cars lose a lane")
	assert_fn.call(rg.get_edge_minutes(eid, 4800.0) > cars, "So the same cars are slower")
	var rows: Array = Query.road(world, Vector2i(20, 20))["rows"] as Array
	assert_fn.call(str(rows).contains("Bus lane"), "The road's page shows the bus lane")


static func _test_kept(assert_fn: Callable) -> void:
	var world: SimWorld = _town()
	var rg: RoadGraph = world.road_graph
	world.command_bus.toggle_bus_lane(Vector2i(10, 20), Vector2i(30, 20))
	var room: float = float(rg.edges[rg.get_edge_for_tile(Vector2i(20, 20))]["capacity"])
	rg.rebuild_graph()
	assert_fn.call(rg.has_bus_lane(Vector2i(20, 20)) and is_equal_approx(float(rg.edges[rg.get_edge_for_tile(Vector2i(20, 20))]["capacity"]), room), "Rebuilding the network keeps the bus lane")
	var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	assert_fn.call(loaded.road_graph.has_bus_lane(Vector2i(20, 20)), "A bus lane survives a save")
	world.command_bus.place_road(Vector2i(21, 14), Vector2i(21, 26), "street")
	assert_fn.call(rg.has_bus_lane(Vector2i(18, 20)) and rg.has_bus_lane(Vector2i(24, 20)), "A new crossing leaves the bus lane on both sides")
	world.command_bus.bulldoze(Rect2i(20, 20, 1, 1))
	assert_fn.call(not rg.extras.bus_lane.has(Vector2i(20, 20)), "Bulldozing a road takes its bus lane too")
