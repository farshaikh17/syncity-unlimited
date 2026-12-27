extends RefCounted
## Free-angle and bent roads follow their true line, and the roundabout tool builds a small one (playtest 2.5 and 2.7).


static func run(assert_fn: Callable) -> void:
	var none: Vector2i = Vector2i(-1, -1)
	var bounds: Rect2i = Rect2i(0, 0, 96, 96)

	for end: Vector2i in [Vector2i(30, 30), Vector2i(34, 18), Vector2i(17, 33)]:
		var a: Vector2i = Vector2i(10, 12)
		var tiles: Array[Vector2i] = RoadShapes.tiles_for(RoadShapes.Shape.FREE, a, end, bounds)
		var offsets: Dictionary = RoadShapes.true_offsets(RoadShapes.Shape.FREE, a, end, none, tiles)
		var straight: bool = offsets.size() == tiles.size()
		for t: Vector2i in tiles:
			var p: Vector2 = Vector2(t) + (offsets.get(t, Vector2.ZERO) as Vector2)
			straight = straight and absf((p - Vector2(a)).cross(Vector2(end - a).normalized())) < 0.001
		assert_fn.call(straight, "Every piece of a free road to %s lies on one straight line" % end)

	assert_fn.call(RoadShapes.true_offsets(RoadShapes.Shape.FREE, Vector2i(5, 5), Vector2i(20, 5), none, [] as Array[Vector2i]).is_empty(), "A road along the grid needs no offsets")
	var curve: Array[Vector2i] = RoadShapes.tiles_for(RoadShapes.Shape.CURVE, Vector2i(5, 5), Vector2i(20, 12), bounds)
	assert_fn.call(RoadShapes.true_offsets(RoadShapes.Shape.CURVE, Vector2i(5, 5), Vector2i(20, 12), none, curve).is_empty(), "The curve tool is left as it was")

	var start: Vector2i = Vector2i(20, 40)
	var via: Vector2i = Vector2i(40, 40)
	var finish: Vector2i = Vector2i(40, 60)
	var bent: Array[Vector2i] = RoadShapes.tiles_for(RoadShapes.Shape.BEND, start, finish, bounds, via)
	assert_fn.call(bent.has(start) and bent.has(finish) and not bent.has(via), "A bent road runs from start to end and rounds the bend point")
	var joined: bool = true
	for i: int in range(1, bent.size()):
		joined = joined and absi(bent[i].x - bent[i - 1].x) + absi(bent[i].y - bent[i - 1].y) == 1
	assert_fn.call(joined, "A bent road is joined edge to edge")

	var world: SimWorld = _flat_world()
	assert_fn.call(world.command_bus.place_shaped_road(Vector2i(20, 20), Vector2i(36, 29), "street", "free"), "A free-angle road can be built")
	assert_fn.call(not world.road_graph.extras.line.is_empty(), "It remembers its true line")
	var saved: Dictionary = SaveLoad._dump_object(world.road_graph.extras)
	var loaded: RoadExtras = RoadExtras.new()
	SaveLoad._restore_object(loaded, saved)
	assert_fn.call(loaded.line == world.road_graph.extras.line, "The line is saved with the city")
	var copied: RoadExtras = world.road_graph.extras.copy()
	assert_fn.call(copied.line == world.road_graph.extras.line, "A copy keeps the line")
	world.command_bus.bulldoze(Rect2i(0, 0, 96, 96))
	assert_fn.call(world.road_graph.extras.line.is_empty(), "Bulldozing takes the line away with the road")

	world = _flat_world()
	var centre: Vector2i = Vector2i(48, 48)
	world.command_bus.place_road(Vector2i(40, 48), Vector2i(56, 48), "road")
	world.command_bus.place_road(Vector2i(48, 40), Vector2i(48, 56), "road")
	assert_fn.call(world.command_bus.place_roundabout(centre), "The small roundabout fits on a crossroads")
	var ring: Array[Vector2i] = RoadShapes.ring(centre, 1, bounds)
	assert_fn.call(ring.size() == 8 and ring.all(func(t: Vector2i) -> bool: return world.road_graph.extras.roundabout.has(t)), "It is eight tiles round one")
	assert_fn.call(not world.road_graph.has_road(centre), "The middle is an island")
	var one_way: bool = true
	var round_trip: Vector2i = ring[0]
	for i: int in range(8):
		var flow: int = world.road_graph.get_one_way(round_trip)
		one_way = one_way and flow >= 0
		if flow >= 0:
			round_trip += RoadGraph.DIRS[flow]
	assert_fn.call(one_way and round_trip == ring[0], "Traffic goes once round and gets back")
	assert_fn.call(world.road_graph.extras.centers.size() == 1, "The roundabout is remembered")


static func _flat_world() -> SimWorld:
	var world: SimWorld = SimWorld.new(5, 96, 96)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 10000000
	return world
