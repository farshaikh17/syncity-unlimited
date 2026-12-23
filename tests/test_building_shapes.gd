class_name TestBuildingShapes
extends RefCounted
## Neighbours look different, windows fit their walls, and the far models keep the outline of the near ones.


static func run(assert_fn: Callable) -> void:
	print("--- TestBuildingShapes ---")
	var twins: int = 0
	for id: int in range(1, 400):
		for next: int in range(1, 4):
			if _choices(BuildingView.own_look(id, "")) == _choices(BuildingView.own_look(id + next, "")):
				twins += 1
	assert_fn.call(twins == 0, "Buildings with ids close together never get the same colour, roof and windows (%d do)" % twins)
	assert_fn.call(is_zero_approx(BuildingView.own_look(5, "mono#b07a5a").a), "A single-colour city keeps its one colour")
	assert_fn.call(BuildingView.own_look(5, "european").a > 0.0, "European houses vary a little")
	var shop: Color = BuildingView.own_look(5, "european", Zones.Category.COMMERCIAL)
	assert_fn.call(floori(shop.a * 0.5) == Zones.Category.COMMERCIAL and is_equal_approx(fposmod(shop.a, 2.0), BuildingView.own_look(5, "european").a), "The use of a building is told to the shader without changing its own look")

	var gen: BuildingGenerator = BuildingGenerator.new()
	for style: String in ["walkup", "office_1930s", "office_glass"]:
		var outlines: Dictionary = {}
		for variant: int in range(4):
			var pack: Dictionary = gen.get_or_build(style, Vector2i(3, 3), 8.0, 9, 2, variant, false)
			var near: AABB = (pack["full"] as Mesh).get_aabb()
			var far: AABB = (pack["far"] as Mesh).get_aabb()
			assert_fn.call(far.size.y >= near.size.y * 0.72 and far.size.y <= near.size.y + 0.1, "%s %d keeps its height from far away" % [style, variant])
			outlines[(pack["far"] as Mesh).get_faces().size() * 1000 + int(far.size.y)] = true
			var tris: int = MeshThinner.triangle_count(pack["full"] as Mesh)
			assert_fn.call(tris <= 1100, "%s %d is cheap enough to draw (%d triangles)" % [style, variant, tris])
		assert_fn.call(outlines.size() >= 2, "%s comes in different outlines (%d)" % [style, outlines.size()])
	assert_fn.call(is_equal_approx(fmod(BuildingMeshOps._wall_u(17.3, BuildingMeshOps.MAT_BRICK, 0.0), BuildingMeshOps.WINDOW_STEP_HOME), 0.0) or is_equal_approx(fmod(BuildingMeshOps._wall_u(17.3, BuildingMeshOps.MAT_BRICK, 0.0), BuildingMeshOps.WINDOW_STEP_HOME), BuildingMeshOps.WINDOW_STEP_HOME), "Walls are measured in whole windows")
	assert_fn.call(BuildingMeshOps._wall_uv2(9.0, 0.4, BuildingMeshOps.MAT_STONE, Vector2(0.0, 0.5)).x > 0.98, "A ledge has no windows")

	# V3-165: exact reported mid-rise meshes and all their variants.
	for style: String in ["walkup", "office_1930s"]:
		for variant: int in range(8):
			var pack: Dictionary = gen.get_or_build(style, Vector2i(2, 2), 8.0, 10 if style == "walkup" else 13, 1 if style == "walkup" else 2, variant, false)
			var bounds: AABB = (pack["full"] as Mesh).get_aabb()
			assert_fn.call(bounds.position.x >= -9.2 and bounds.end.x <= 9.2 and bounds.position.z >= -9.2 and bounds.end.z <= 9.2, "%s %d stays within the lot plus 1.2 m" % [style, variant])
			assert_fn.call(_all_elevated_parts_supported(pack["full"] as Mesh), "%s %d has no isolated elevated geometry" % [style, variant])
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	BuildingShapes.balcony(st, Vector3(0.0, 6.0, 4.0), 2.0, 1.2, Color(0.35, 0.38, 0.39), 0.4)
	var balcony: Array = st.commit().surface_get_arrays(0)
	var verts: PackedVector3Array = balcony[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = balcony[Mesh.ARRAY_NORMAL]
	var underside: bool = false
	var anchored: bool = false
	for i: int in range(verts.size()):
		if normals[i].y < -0.99 and absf(verts[i].y - 5.925) < 0.001:
			underside = true
			if verts[i].z < 4.0:
				anchored = true
	assert_fn.call(underside and anchored, "A balcony has a 15 cm solid slab with underside and wall overlap")
	assert_fn.call(_all_elevated_parts_supported_mesh(balcony, AABB(Vector3(-2.0, 0.0, 0.0), Vector3(4.0, 9.0, 4.0))), "Balcony slab, rail and door connect to its wall")

# Group triangles by shared vertices, then check elevated pieces against adjacent
# geometry. AABB contact is conservative (not a proof of rendered appearance).
static func _all_elevated_parts_supported(mesh: Mesh) -> bool:
	return _all_elevated_parts_supported_mesh(mesh.surface_get_arrays(0))

static func _all_elevated_parts_supported_mesh(arrays: Array, support: AABB = AABB()) -> bool:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if order.is_empty():
		order.resize(verts.size())
		for i: int in range(order.size()):
			order[i] = i
	var parents: Array[int] = []
	var by_corner: Dictionary = {}
	for i: int in range(order.size() / 3):
		parents.append(i)
		for j: int in range(3):
			var corner := Vector3i((verts[order[i * 3 + j]] * 1000.0).round())
			if by_corner.has(corner):
				parents[_part_root(parents, i)] = _part_root(parents, by_corner[corner])
			else:
				by_corner[corner] = i
	var bounds: Dictionary = {}
	for i: int in range(parents.size()):
		var root: int = _part_root(parents, i)
		for j: int in range(3):
			var p: Vector3 = verts[order[i * 3 + j]]
			bounds[root] = (bounds[root] as AABB).expand(p) if bounds.has(root) else AABB(p, Vector3.ZERO)
	# Follow contacts back to a ground/body support, not merely to another
	# floating part. Touching AABBs can still be conservative on roof shapes.
	var grounded: Dictionary = {}
	var queue: Array[int] = []
	for root: int in bounds:
		var box: AABB = bounds[root]
		if box.position.y < 0.5 or (support.has_volume() and box.grow(0.025).intersects(support)):
			grounded[root] = true
			queue.append(root)
	while not queue.is_empty():
		var root: int = queue.pop_back()
		for other: int in bounds:
			if not grounded.has(other) and (bounds[root] as AABB).grow(0.025).intersects(bounds[other]):
				grounded[other] = true
				queue.append(other)
	for root: int in bounds:
		if not grounded.has(root):
			print("Unsupported model part: ", bounds[root])
			return false
	return true

static func _part_root(parents: Array[int], a: int) -> int:
	while parents[a] != a:
		a = parents[a]
	return a


static func _choices(c: Color) -> Vector3i:
	return Vector3i(int(c.r * 5.0), int(c.g * 5.0), int(c.b * 5.0))
