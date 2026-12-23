class_name TestRoadRail
extends RefCounted
## Railways along wide roads: down the middle (which takes a lane each way), raised or underground (which do not), and after loading.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 48, 48)
	world.terrain.heights.fill(2.0)
	world.milestones.enforce_unlocks = false
	world.funds = 500000
	var rg: RoadGraph = world.road_graph
	world.command_bus.place_road(Vector2i(5, 10), Vector2i(35, 10), "avenue")
	world.command_bus.place_road(Vector2i(35, 10), Vector2i(35, 30), "avenue")
	world.command_bus.place_road(Vector2i(5, 40), Vector2i(35, 40), "road")
	var full: float = float(rg.edges[rg.get_edge_for_tile(Vector2i(20, 10))]["capacity"])
	var stops: Array = [Vector2i(6, 10), Vector2i(35, 28)]

	assert_fn.call(not world.command_bus.build_transit_line("train", [Vector2i(6, 40), Vector2i(30, 40)]), "A two lane road has no room for a station")
	assert_fn.call(world.command_bus.build_transit_line("train", stops), "Stations go in the middle of a wide road")
	var line: Dictionary = world.transit.lines.values()[0] as Dictionary
	assert_fn.call((line["path"] as Array).has(Vector2i(35, 10)) and (line["path"] as Array).has(Vector2i(20, 10)), "The track follows the road round its corner")
	assert_fn.call(rg.extras.rail.has(Vector2i(20, 10)), "The road carries the rails")
	var with_rail: float = float(rg.edges[rg.get_edge_for_tile(Vector2i(20, 10))]["capacity"])
	assert_fn.call(is_equal_approx(with_rail, full * 0.5), "An avenue keeps one lane each way beside the rails")

	rg.rebuild_graph()
	assert_fn.call(is_equal_approx(float(rg.edges[rg.get_edge_for_tile(Vector2i(20, 10))]["capacity"]), with_rail), "It stays that way when roads are built")

	var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	var eid: int = loaded.road_graph.get_edge_for_tile(Vector2i(20, 10))
	assert_fn.call(loaded.road_graph.extras.rail.has(Vector2i(20, 10)) and is_equal_approx(float(loaded.road_graph.edges[eid]["capacity"]), with_rail), "And after loading")

	world.command_bus.remove_transit_line(int(line["id"]))
	assert_fn.call(rg.extras.rail.is_empty() and is_equal_approx(float(rg.edges[rg.get_edge_for_tile(Vector2i(20, 10))]["capacity"]), full), "Removing the line gives the lanes back")

	var on_ground: int = int(world.transit.plan(world, "train", stops)["cost"])
	var raised: int = int(world.transit.plan(world, "train", stops, -1, "raised")["cost"])
	var under: int = int(world.transit.plan(world, "train", stops, -1, "under")["cost"])
	assert_fn.call(on_ground < raised and raised < under, "Raising or burying the track costs more")
	assert_fn.call(world.command_bus.build_transit_line("train", stops, 2, "", "raised"), "A raised line is built")
	assert_fn.call(rg.extras.rail.is_empty(), "A raised line leaves the road its lanes")
