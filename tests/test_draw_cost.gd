class_name TestDrawCost
extends RefCounted
## Guards the triangle counts that keep the picture inside the Medium budget (see tools/draw_budget.gd).


static func run(assert_fn: Callable) -> void:
	var worst: Array[int] = [0, 0, 0]
	for body: int in range(VehicleModels.Body.size()):
		for detail: int in range(3):
			worst[detail] = maxi(worst[detail], MeshThinner.triangle_count(VehicleModels.get_mesh(body as VehicleModels.Body, detail)))
	assert_fn.call(worst[0] <= 400 and worst[1] <= 45 and worst[2] <= 32, "Vehicles get simpler with distance: %s triangles" % str(worst))

	for id: String in ["park", "large_park", "landfill", "elementary_school", "gas_plant"]:
		var full: int = MeshThinner.triangle_count(LandmarkBuilder.get_mesh(id, Vector2i(2, 2), 8.0))
		var far: int = MeshThinner.triangle_count(LandmarkBuilder.get_far_mesh(id, Vector2i(2, 2), 8.0))
		assert_fn.call(far > 4 and far * 2 < full, "%s has a far model under half the size (%d of %d triangles)" % [id, far, full])

	var near_box: AABB = LandmarkBuilder.get_mesh("hospital", Vector2i(4, 4), 8.0).get_aabb()
	var far_box: AABB = LandmarkBuilder.get_far_mesh("hospital", Vector2i(4, 4), 8.0).get_aabb()
	assert_fn.call(far_box.size.y > near_box.size.y * 0.7 and far_box.size.x > near_box.size.x * 0.95, "Far models keep the outline of the building")

	var terrain: TerrainMap = SimWorld.new(3, 32, 32).terrain
	terrain.heights.fill(terrain.sea_level + 4.0)
	var view: MapView = MapView.new()
	view.build(terrain)
	var ground: int = MeshThinner.triangle_count(view._build_chunk_mesh(0, 0))
	assert_fn.call(ground == 2, "Level ground is drawn as one square (%d triangles)" % ground)
	terrain.set_corner_height(5, 5, terrain.sea_level + 7.0)
	var bumpy: int = MeshThinner.triangle_count(view._build_chunk_mesh(0, 0))
	assert_fn.call(bumpy > 32 and bumpy < 2048, "Only the ground round a hill gets small squares (%d triangles)" % bumpy)
	view.free()
