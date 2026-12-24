class_name TestStreetEdges
extends RefCounted
## Kerbs join up from tile to tile, every road surface can be seen from above, and cars keep to the circle of a roundabout.


static func run(assert_fn: Callable) -> void:
	print("--- TestStreetEdges ---")
	_test_kerbs_meet_the_tile_edge(assert_fn)
	_test_faces(assert_fn)
	_test_roundabout_circle(assert_fn)
	_test_realistic_road_materials(assert_fn)


static func _test_kerbs_meet_the_tile_edge(assert_fn: Callable) -> void:
	var wrong: int = 0
	for mask: int in range(16):
		var widths: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
		for i: int in range(4):
			if (mask & (1 << i)) != 0:
				widths[i] = 2.4 if i % 2 == 0 or mask == 3 or mask == 6 or mask == 9 or mask == 12 else 3.2
		var own: float = 2.4
		var ends: Array[Vector2] = []
		for line: Array in StreetEdges.lines(widths, own, 8.0):
			var kerb: PackedVector2Array = line[0] as PackedVector2Array
			if kerb.size() != (line[1] as PackedVector2Array).size():
				wrong += 1
			ends.append(kerb[0])
			ends.append(kerb[kerb.size() - 1])
		for i: int in range(4):
			if widths[i] <= 0.0:
				continue
			var d: Vector2 = Vector2(RoadGraph.DIRS[i])
			for s: float in [-1.0, 1.0]:
				var want: Vector2 = d * 4.0 + Vector2(-d.y, d.x) * widths[i] * s
				if not ends.any(func(e: Vector2) -> bool: return e.distance_to(want) < 0.01):
					wrong += 1
	assert_fn.call(wrong == 0, "On every kind of tile the kerbs reach both sides of every arm (%d missing)" % wrong)


static func _world() -> SimWorld:
	var world: SimWorld = SimWorld.new(5, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 10000000
	return world


static func _test_faces(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	for i: int in range(4):
		var kind: String = ["street", "road", "avenue", "highway"][i]
		world.command_bus.place_shaped_road(Vector2i(4, 5 + i * 5), Vector2i(20, 5 + i * 5), kind, "straight", false)
	world.command_bus.place_shaped_road(Vector2i(8, 5), Vector2i(8, 15), "road", "straight", false)
	assert_fn.call(world.command_bus.place_roundabout(Vector2i(40, 40), 3, "road"), "A roundabout can be built")
	world.command_bus.place_shaped_road(Vector2i(20, 40), Vector2i(37, 40), "road", "straight", false)
	var builder: RoadMeshBuilder = RoadMeshBuilder.new()
	builder.sim_world = world
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv(Vector2.ZERO)
	for t: Vector2i in world.road_graph.road_tiles:
		if RoundaboutMesh.circle_at(world.road_graph.extras, t).z == 0:
			builder._emit_road_tile(st, t, world.terrain.tile_size)
	RoundaboutMesh.emit(builder, st, Vector2i(40, 40), 3, world.terrain.tile_size)
	var v: PackedVector3Array = st.commit_to_arrays()[Mesh.ARRAY_VERTEX]
	var down: int = 0
	for k: int in range(0, v.size(), 3):
		if (v[k + 2] - v[k]).cross(v[k + 1] - v[k]).y < -0.0001:
			down += 1
	builder.free()
	assert_fn.call(v.size() > 1000 and down == 0, "Every road surface can be seen from above (%d of %d face down)" % [down, v.size() / 3])


static func _test_roundabout_circle(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	world.command_bus.place_roundabout(Vector2i(30, 30), 3, "road")
	var ring: Array[Vector2i] = RoadShapes.ring(Vector2i(30, 30), 3, Rect2i(0, 0, 64, 64))
	var ts: float = world.terrain.tile_size
	var middle: Vector2 = Vector2(30.5, 30.5) * ts
	var found: int = 0
	for t: Vector2i in ring:
		var circle: Vector3i = RoundaboutMesh.circle_at(world.road_graph.extras, t)
		if circle == Vector3i(30, 30, 3) and absf(RoundaboutMesh.on_circle(circle, t, ts).distance_to(middle) - 3.0 * ts) < 0.01:
			found += 1
	assert_fn.call(found == ring.size(), "Every tile of the ring knows its circle (%d of %d)" % [found, ring.size()])
	var sampler: CarSampler = CarSampler.new()
	sampler.sim_world = world
	var part: Array[Vector2i] = ring.slice(0, 6)
	var worst: float = 0.0
	for p: Vector3 in sampler._tiles_to_lane_points(part, 1):
		worst = maxf(worst, absf(Vector2(p.x, p.z).distance_to(middle) - 3.0 * ts))
	if sampler is Node:
		(sampler as Object).call("free")
	assert_fn.call(worst < 0.05, "Cars keep to the circle (%.2f m off at most)" % worst)

## Check the emitted mesh, not just the palette constants: cast-iron grates must be present
## on appropriately spaced straight tiles without adding a separate draw surface.
static func _test_realistic_road_materials(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	world.command_bus.place_shaped_road(Vector2i(4, 8), Vector2i(20, 8), "road", "straight", false)
	var builder: RoadMeshBuilder = RoadMeshBuilder.new()
	builder.sim_world = world
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv(Vector2.ZERO)
	builder._emit_road_tile(st, Vector2i(8, 8), world.terrain.tile_size)
	var mesh: ArrayMesh = st.commit()
	var cols: PackedColorArray = mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var coordinates: PackedVector2Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var marked_kerb_vertices: int = 0
	for i: int in cols.size():
		if absf(cols[i].a - RoadMeshBuilder.KERB.a) < 0.005 and is_equal_approx(coordinates[i].length(), 1.0):
			marked_kerb_vertices += 1
	assert_fn.call(marked_kerb_vertices >= 36, "Straight road kerb faces, bevels and tops carry a unit heading for the joints")
	var asphalt: Color = cols[0]
	assert_fn.call(asphalt.r >= 0.23 and asphalt.r <= 0.34 and asphalt.b >= asphalt.r and asphalt.b <= 0.36 and asphalt.a < 0.01, "Road: actual asphalt uses the muted mineral-grey palette")
	var frame_vertices: int = 0
	var slot_vertices: int = 0
	for c: Color in cols:
		if _road_color_matches(c, Color(0.24, 0.245, 0.25, 0.96)):
			frame_vertices += 1
		if _road_color_matches(c, Color(0.09, 0.095, 0.10, 0.96)):
			slot_vertices += 1
	assert_fn.call(frame_vertices == 6 and slot_vertices == 30 and mesh.get_surface_count() == 1, "Road: gutter grate and five slots use twelve triangles in the existing road surface")
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv(Vector2.ZERO)
	builder._emit_road_tile(st, Vector2i(9, 8), world.terrain.tile_size)
	var next: PackedColorArray = st.commit_to_arrays()[Mesh.ARRAY_COLOR]
	var no_drain: bool = true
	for c: Color in next:
		if _road_color_matches(c, Color(0.24, 0.245, 0.25, 0.96)):
			no_drain = false
	assert_fn.call(no_drain, "Road: adjacent straight tile has no repeated grate")
	builder.free()

## Surface storage may quantize vertex colors to 8 bits.
static func _road_color_matches(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.005 and absf(a.g - b.g) < 0.005 and absf(a.b - b.b) < 0.005 and absf(a.a - b.a) < 0.005
