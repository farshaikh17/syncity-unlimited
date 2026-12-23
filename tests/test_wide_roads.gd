class_name TestWideRoads
extends RefCounted
## Six and eight lane roads: they carry more, grow out of narrower ones when dragged over, and keep the manners of their kind.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 48, 48)
	world.terrain.heights.fill(2.0)
	world.milestones.enforce_unlocks = false
	world.funds = 100000
	var rg: RoadGraph = world.road_graph

	assert_fn.call(world.command_bus.place_road(Vector2i(5, 10), Vector2i(30, 10), "avenue"), "An avenue is laid")
	assert_fn.call(world.command_bus.place_road(Vector2i(5, 10), Vector2i(30, 10), "grand_boulevard"), "Dragging eight lanes over it widens it")
	assert_fn.call(rg.get_road_type(Vector2i(20, 10)) == "grand_boulevard" and rg.edges.size() == 1, "The same road, only wider")
	var eid: int = rg.get_edge_for_tile(Vector2i(20, 10))
	assert_fn.call(LaneControl.lane_count(rg, eid) == 4 and float(rg.edges[eid]["capacity"]) > float(rg.get_road_def("avenue")["capacity"]), "It has four lanes each way and carries more")

	world.command_bus.place_road(Vector2i(5, 20), Vector2i(30, 20), "expressway")
	world.command_bus.place_road(Vector2i(15, 14), Vector2i(15, 26), "street")
	assert_fn.call(rg.get_road_type(Vector2i(15, 20)) == "expressway", "A street does not cut an expressway")
	assert_fn.call(rg.get_level(Vector2i(15, 20)) == RoadGraph.LEVEL_RAMP, "Cars come off an expressway by a slip road, as off a highway")

	var saved: PackedByteArray = rg.tile_layer.to_bytes()
	rg.load_from_bytes(saved)
	assert_fn.call(rg.get_road_type(Vector2i(20, 10)) == "grand_boulevard" and rg.get_road_type(Vector2i(8, 20)) == "expressway", "Both are kept in a saved city")

	world.milestones.enforce_unlocks = true
	assert_fn.call(not world.command_bus.place_road(Vector2i(5, 40), Vector2i(20, 40), "grand_boulevard"), "A new hamlet cannot build eight lanes yet")
