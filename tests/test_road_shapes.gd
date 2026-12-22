class_name TestRoadShapes
extends RefCounted
## Curves, free angles, roundabouts, one-way streets, bridges, tunnels, ramps and highways.

const BOUNDS: Rect2i = Rect2i(0, 0, 64, 64)


static func run(assert_fn: Callable) -> void:
	_test_shapes(assert_fn)
	_test_curved_roads_face_up(assert_fn)
	_test_one_way(assert_fn)
	_test_roundabout(assert_fn)
	_test_bridge_tunnel_ramp(assert_fn)
	_test_highway(assert_fn)
	_test_save(assert_fn)


static func _joined(tiles: Array[Vector2i]) -> bool:
	var seen: Dictionary = {}
	for i: int in range(tiles.size()):
		if seen.has(tiles[i]):
			return false
		seen[tiles[i]] = true
		if i > 0 and absi(tiles[i].x - tiles[i - 1].x) + absi(tiles[i].y - tiles[i - 1].y) != 1:
			return false
	return true


static func _world() -> SimWorld:
	var world: SimWorld = SimWorld.new(5, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 10000000
	return world


static func _test_shapes(assert_fn: Callable) -> void:
	var a: Vector2i = Vector2i(5, 5)
	var b: Vector2i = Vector2i(25, 17)
	for flip: bool in [false, true]:
		var c: Array[Vector2i] = RoadShapes.curve(a, b, flip, BOUNDS)
		assert_fn.call(_joined(c) and c[0] == a and c[c.size() - 1] == b, "Curve (flip %s) is joined tile to tile from start to end" % str(flip))
	var straight_len: int = 20 + 12 + 1
	var cl: Array[Vector2i] = RoadShapes.curve(a, b, false, BOUNDS)
	assert_fn.call(cl.size() >= straight_len - 6 and cl.size() <= straight_len, "A quarter-turn curve is not longer than the two-sided path")
	var cx: Array[Vector2i] = RoadShapes.curve(a, b, false, BOUNDS)
	var cy: Array[Vector2i] = RoadShapes.curve(a, b, true, BOUNDS)
	assert_fn.call(cx != cy, "Flipping a curve bends it the other way")
	var f: Array[Vector2i] = RoadShapes.free_line(Vector2i(3, 3), Vector2i(23, 11), BOUNDS)
	assert_fn.call(_joined(f) and f[0] == Vector2i(3, 3) and f[f.size() - 1] == Vector2i(23, 11), "Free-angle line is joined and ends where it was drawn")
	assert_fn.call(f.size() <= 20 + 8 + 1, "Free-angle line is the smallest staircase")
	var ring: Array[Vector2i] = RoadShapes.ring(Vector2i(20, 20), 3, BOUNDS)
	assert_fn.call(ring.size() >= 12 and _joined(ring), "Roundabout ring is joined")
	var closed: bool = absi(ring[0].x - ring[ring.size() - 1].x) + absi(ring[0].y - ring[ring.size() - 1].y) == 1
	assert_fn.call(closed, "Roundabout ring closes on itself")
	assert_fn.call(not ring.has(Vector2i(20, 20)), "Roundabout centre stays free")


## A surface drawn with its corners in the wrong order can only be seen from below, so the road looks missing.
static func _test_curved_roads_face_up(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	for i: int in range(3):
		var kind: String = ["road", "avenue", "highway"][i]
		world.command_bus.place_shaped_road(Vector2i(5, 5 + i * 18), Vector2i(25, 15 + i * 18), kind, "curve", false)
	var builder: RoadMeshBuilder = RoadMeshBuilder.new()
	builder.sim_world = world
	var curved: int = 0
	var facing_down: int = 0
	for t: Vector2i in world.road_graph.road_tiles:
		var piece: Dictionary = builder._curvy_piece(t)
		if piece.is_empty():
			continue
		curved += 1
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		builder._emit_curvy_tile(st, t, world.terrain.tile_size, piece, world.road_graph.get_road_type(t))
		var v: PackedVector3Array = st.commit_to_arrays()[Mesh.ARRAY_VERTEX]
		for k: int in range(0, v.size(), 3):
			if (v[k + 2] - v[k]).cross(v[k + 1] - v[k]).y < -0.0001:
				facing_down += 1
	builder.free()
	assert_fn.call(curved > 20, "Curved roads are drawn with smooth pieces (%d)" % curved)
	assert_fn.call(facing_down == 0, "Every curved road surface can be seen from above (%d face down)" % facing_down)


static func _test_one_way(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	var ok: bool = world.command_bus.place_shaped_road(Vector2i(5, 5), Vector2i(15, 5), "street", "straight", true)
	assert_fn.call(ok, "A one-way street can be built")
	var rg: RoadGraph = world.road_graph
	var fwd: Dictionary = rg.find_shortest_path(Vector2i(5, 5), Vector2i(15, 5))
	var back: Dictionary = rg.find_shortest_path(Vector2i(15, 5), Vector2i(5, 5))
	assert_fn.call(bool(fwd["reachable"]), "Traffic can go the way a one-way street points")
	assert_fn.call(not bool(back["reachable"]), "Traffic cannot go against a one-way street")
	var mid: Dictionary = rg.find_shortest_path(Vector2i(8, 5), Vector2i(12, 5))
	var mid_back: Dictionary = rg.find_shortest_path(Vector2i(12, 5), Vector2i(8, 5))
	assert_fn.call(bool(mid["reachable"]) and not bool(mid_back["reachable"]), "One-way also holds between two tiles on the same stretch")
	# Drawing a plain street over it makes it two-way again.
	world.command_bus.place_shaped_road(Vector2i(5, 5), Vector2i(15, 5), "road", "straight", false)
	assert_fn.call(bool(rg.find_shortest_path(Vector2i(15, 5), Vector2i(5, 5))["reachable"]), "Redrawing a one-way street as a normal road makes it two-way")


static func _test_roundabout(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	var c: Vector2i = Vector2i(30, 30)
	assert_fn.call(world.command_bus.place_roundabout(c, 3, "road"), "A roundabout can be built")
	world.command_bus.place_shaped_road(Vector2i(10, 30), Vector2i(27, 30), "road", "straight")
	world.command_bus.place_shaped_road(Vector2i(33, 30), Vector2i(50, 30), "road", "straight")
	world.command_bus.place_shaped_road(Vector2i(30, 10), Vector2i(30, 27), "road", "straight")
	var rg: RoadGraph = world.road_graph
	assert_fn.call(rg.is_roundabout(Vector2i(33, 30)) or rg.is_roundabout(Vector2i(27, 30)) or rg.is_roundabout(Vector2i(30, 33)), "Ring tiles are marked as a roundabout")
	var east: Dictionary = rg.find_shortest_path(Vector2i(10, 30), Vector2i(50, 30))
	assert_fn.call(bool(east["reachable"]), "Traffic crosses the city through the roundabout")
	var north: Dictionary = rg.find_shortest_path(Vector2i(30, 10), Vector2i(50, 30))
	var north_back: Dictionary = rg.find_shortest_path(Vector2i(50, 30), Vector2i(30, 10))
	assert_fn.call(bool(north["reachable"]) and bool(north_back["reachable"]), "Every leg of the roundabout can be left and reached")
	var minutes_there: float = float(north["minutes"])
	var minutes_back: float = float(north_back["minutes"])
	assert_fn.call(absf(minutes_there - minutes_back) > 0.001, "Going round one way is longer than the other, so the ring turns one way")


static func _test_bridge_tunnel_ramp(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	for x: int in range(20, 24):
		for y: int in range(0, 65):
			world.terrain.set_corner_height(x, y, -10.0)
	var rg: RoadGraph = world.road_graph
	var before: int = world.funds
	var plain: bool = world.command_bus.place_shaped_road(Vector2i(14, 10), Vector2i(30, 10), "road", "straight")
	assert_fn.call(not plain, "A plain road cannot cross water")
	var ok: bool = world.command_bus.place_shaped_road(Vector2i(14, 10), Vector2i(30, 10), "road", "straight", false, "bridge")
	assert_fn.call(ok, "A bridge can cross water")
	assert_fn.call(rg.get_level(Vector2i(14, 10)) == RoadGraph.LEVEL_RAMP and rg.get_level(Vector2i(22, 10)) == RoadGraph.LEVEL_BRIDGE, "Bridge ends are ramps and the middle is raised")
	assert_fn.call(before - world.funds > 17 * 25 * 2, "A bridge costs several times a plain road")
	assert_fn.call(bool(rg.find_shortest_path(Vector2i(14, 10), Vector2i(30, 10))["reachable"]), "Traffic drives over the bridge")
	var cross: bool = world.command_bus.place_shaped_road(Vector2i(22, 5), Vector2i(22, 15), "road", "straight", false, "bridge")
	assert_fn.call(not cross, "A bridge cannot be built across another road")
	# A road touching the side of a raised tile does not join it.
	world.terrain.heights.fill(2.0)
	var w2: SimWorld = _world()
	w2.command_bus.place_shaped_road(Vector2i(10, 20), Vector2i(20, 20), "road", "straight", false, "tunnel")
	w2.command_bus.place_shaped_road(Vector2i(15, 14), Vector2i(15, 19), "road", "straight")
	assert_fn.call(not bool(w2.road_graph.find_shortest_path(Vector2i(15, 14), Vector2i(10, 20))["reachable"]), "A side road does not join a tunnel mid-way")
	assert_fn.call(w2.command_bus.place_ramp(Vector2i(15, 20)), "A ramp can be added to the tunnel")
	assert_fn.call(bool(w2.road_graph.find_shortest_path(Vector2i(15, 14), Vector2i(10, 20))["reachable"]), "A ramp joins the side road to the tunnel")
	assert_fn.call(not w2.command_bus.place_shaped_road(Vector2i(10, 21), Vector2i(11, 21), "road", "straight", false, "bridge"), "A bridge of two tiles is refused")


static func _test_highway(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	world.command_bus.place_shaped_road(Vector2i(5, 10), Vector2i(40, 10), "highway", "straight")
	world.command_bus.place_shaped_road(Vector2i(20, 11), Vector2i(20, 25), "road", "straight")
	var rg: RoadGraph = world.road_graph
	assert_fn.call(not bool(rg.find_shortest_path(Vector2i(20, 25), Vector2i(5, 10))["reachable"]), "A highway cannot be joined by a side road without a ramp")
	assert_fn.call(world.command_bus.place_ramp(Vector2i(20, 10)), "An interchange ramp can be built")
	assert_fn.call(bool(rg.find_shortest_path(Vector2i(20, 25), Vector2i(5, 10))["reachable"]), "With a ramp the road reaches the highway")
	var hwy: Dictionary = rg.find_shortest_path(Vector2i(5, 10), Vector2i(40, 10))
	var rd: SimWorld = _world()
	rd.command_bus.place_shaped_road(Vector2i(5, 10), Vector2i(40, 10), "road", "straight")
	var slow: Dictionary = rd.road_graph.find_shortest_path(Vector2i(5, 10), Vector2i(40, 10))
	assert_fn.call(float(hwy["minutes"]) < float(slow["minutes"]) * 0.7, "A highway is much quicker than a road")


static func _test_save(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	world.command_bus.place_shaped_road(Vector2i(5, 5), Vector2i(15, 5), "street", "straight", true)
	world.command_bus.place_roundabout(Vector2i(30, 30), 3, "road")
	world.command_bus.place_shaped_road(Vector2i(5, 20), Vector2i(15, 20), "road", "straight", false, "tunnel")
	world.tick(5)
	var path: String = "user://test_roads_v2.save"
	assert_fn.call(SaveLoad.save_to_file(world, path), "A city with one-way streets, tunnels and roundabouts saves")
	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null and loaded.road_graph.extras.one_way.size() == world.road_graph.extras.one_way.size(), "One-way streets survive a save")
	if loaded != null:
		assert_fn.call(loaded.road_graph.get_level(Vector2i(5, 20)) == RoadGraph.LEVEL_RAMP and loaded.road_graph.get_level(Vector2i(10, 20)) == RoadGraph.LEVEL_TUNNEL, "Tunnels and ramps survive a save")
		assert_fn.call(not bool(loaded.road_graph.find_shortest_path(Vector2i(15, 5), Vector2i(5, 5))["reachable"]), "A loaded one-way street is still one-way")
		assert_fn.call(loaded.road_graph.edges.size() == world.road_graph.edges.size(), "The loaded road network has the same pieces")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
