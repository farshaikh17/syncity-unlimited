class_name TestOcSaveRoadsTraffic
extends RefCounted
## Saving test: flyovers, slip ramps, bus lanes and one-way roads survive a
## save -> load round trip (built through the command bus).

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.milestones.enforce_unlocks = false
	world.terrain.heights.fill(2.0)
	world.funds = 300000

	# Avenue A east-west with a flyover deck over it.
	assert_fn.call(world.command_bus.place_road(Vector2i(2, 10), Vector2i(14, 10), "avenue"), "SaveTest: avenue A placed")
	assert_fn.call(world.command_bus.build_flyover(Vector2i(2, 10), Vector2i(14, 10)), "SaveTest: flyover built over avenue A")
	# Avenue B with a junction and a bus lane (separate from the flyover).
	assert_fn.call(world.command_bus.place_road(Vector2i(2, 16), Vector2i(14, 16), "avenue"), "SaveTest: avenue B placed")
	assert_fn.call(world.command_bus.place_road(Vector2i(8, 12), Vector2i(8, 20), "street"), "SaveTest: crossing street for avenue B junction")
	assert_fn.call(world.command_bus.toggle_bus_lane(Vector2i(6, 16), Vector2i(10, 16)), "SaveTest: bus lane built on avenue B")
	# One-way road north-south.
	assert_fn.call(world.command_bus.place_shaped_road(Vector2i(20, 4), Vector2i(20, 16), "road", "straight", true, "ground"), "SaveTest: one-way road placed")
	# Slip ramp on a ground road tile.
	assert_fn.call(world.command_bus.place_ramp(Vector2i(20, 10)), "SaveTest: slip ramp placed")
	world.tick(30)

	var path: String = "user://test_oc_save_roads_traffic.city"
	assert_fn.call(SaveLoad.save_to_file(world, path), "SaveTest: city saved to file")

	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "SaveTest: city loaded back from file")
	if loaded != null:
		assert_fn.call(loaded.road_graph.has_road(Vector2i(8, 10)), "SaveTest: avenue A road survived the load")
		assert_fn.call(loaded.road_graph.extras.flyover.has(Vector2i(8, 10)), "SaveTest: flyover deck survived the load")
		assert_fn.call(loaded.road_graph.extras.one_way.has(Vector2i(20, 10)), "SaveTest: one-way road survived the load")
		assert_fn.call(int(loaded.road_graph.get_level(Vector2i(20, 10))) == RoadGraph.LEVEL_RAMP, "SaveTest: slip ramp survived the load")
		assert_fn.call(loaded.road_graph.extras.bus_lane.has(Vector2i(7, 16)) or loaded.road_graph.extras.bus_lane.has(Vector2i(9, 16)), "SaveTest: bus lane survived the load")
		assert_fn.call(loaded.state_hash() == world.state_hash(), "SaveTest: loaded city keeps the same state hash")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
