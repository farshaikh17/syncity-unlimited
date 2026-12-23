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


static func _choices(c: Color) -> Vector3i:
	return Vector3i(int(c.r * 5.0), int(c.g * 5.0), int(c.b * 5.0))
