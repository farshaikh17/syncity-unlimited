class_name TestTransportCarry
extends RefCounted
## Homes and shops get only as dense as the roads and public transport at that spot can carry.


static func run(assert_fn: Callable) -> void:
	print("--- TestTransportCarry ---")
	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.terrain.heights.fill(2.0)
	for x: int in range(4, 40):
		world.road_graph.road_tiles[Vector2i(x, 10)] = "street"
		world.road_graph.road_tiles[Vector2i(x, 30)] = "avenue"
	world.road_graph.rebuild_graph()
	var on_street: Dictionary = {"origin": Vector2i(10, 11), "size": Vector2i(2, 2)}
	var on_avenue: Dictionary = {"origin": Vector2i(10, 31), "size": Vector2i(2, 2)}
	var behind_avenue: Dictionary = {"origin": Vector2i(10, 33), "size": Vector2i(2, 2)}
	var far_off: Dictionary = {"origin": Vector2i(10, 40), "size": Vector2i(2, 2)}
	assert_fn.call(TransportCarry.max_density(world, on_street) == 2, "A plain street carries medium density, not towers")
	assert_fn.call(TransportCarry.max_density(world, on_avenue) == 3 and TransportCarry.max_density(world, behind_avenue) == 3, "An avenue close by carries towers")
	assert_fn.call(TransportCarry.max_density(world, far_off) == 2, "An avenue too far away does not count")

	_fill_road(world, Vector2i(10, 10), 1.0)
	_fill_road(world, Vector2i(10, 30), 1.0)
	assert_fn.call(TransportCarry.max_density(world, on_avenue) == 2 and TransportCarry.max_density(world, on_street) == 2, "A nearly full road takes no more towers")
	_fill_road(world, Vector2i(10, 10), 1.4)
	assert_fn.call(TransportCarry.max_density(world, on_street) == 1, "A jammed street takes only houses")

	world.transit.lines[1] = {"id": 1, "mode": "bus", "stops": [Vector2i(12, 10), Vector2i(30, 10)], "broken": false}
	world.transit._access_cache.clear()
	assert_fn.call(TransportCarry.max_density(world, on_street) == 3, "A stop within walking distance carries towers, jam or not")
	world.transit.lines.clear()
	world.transit._access_cache.clear()
	world.tuning["growth"]["density_needs_transport"] = false
	assert_fn.call(TransportCarry.max_density(world, on_street) == 3, "The rule can be switched off")
	world.tuning["growth"]["density_needs_transport"] = true


static func _fill_road(world: SimWorld, tile: Vector2i, how_full: float) -> void:
	var eid: int = int(world.road_graph._tile_to_edge[tile])
	var cap: float = float((world.road_graph.edges[eid] as Dictionary)["capacity"]) * world.road_graph.capacity_mult
	world.traffic.edge_volumes[eid] = cap * how_full
