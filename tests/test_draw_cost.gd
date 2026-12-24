class_name TestDrawCost
extends RefCounted
## Guards the triangle counts that keep the picture inside the Medium budget (see tools/draw_budget.gd).


static func run(assert_fn: Callable) -> void:
	var worst: Array[int] = [0, 0, 0]
	for body: int in range(VehicleModels.Body.size()):
		for detail: int in range(3):
			worst[detail] = maxi(worst[detail], MeshThinner.triangle_count(VehicleModels.get_mesh(body as VehicleModels.Body, detail)))
	assert_fn.call(worst[0] <= 400 and worst[1] <= 45 and worst[2] <= 32, "Vehicles get simpler with distance: %s triangles" % str(worst))

	for body: int in VehicleModels.BLENDER_BODIES:
		var vehicle: ArrayMesh = VehicleModels.get_mesh(body as VehicleModels.Body)
		var geometry: Array = vehicle.surface_get_arrays(0)
		var uv_parts: PackedVector2Array = geometry[Mesh.ARRAY_TEX_UV2]
		var has_glass: bool = false
		var has_front_light: bool = false
		var has_rear_light: bool = false
		for part: Vector2 in uv_parts:
			has_glass = has_glass or roundi(part.x) == VehicleModels.Part.GLASS
			has_front_light = has_front_light or roundi(part.x) == VehicleModels.Part.HEADLIGHT
			has_rear_light = has_rear_light or roundi(part.x) == VehicleModels.Part.TAILLIGHT
		var imported: bool = geometry[Mesh.ARRAY_INDEX] is PackedInt32Array and not (geometry[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty()
		assert_fn.call(imported and has_glass and has_front_light and has_rear_light,
			"Imported vehicle %d retains its glass and both light channels" % body)
		var bounds: AABB = vehicle.get_aabb()
		assert_fn.call(absf(bounds.position.y) < 0.025 and absf(bounds.size.z - VehicleModels.body_length(body as VehicleModels.Body)) < 0.03,
			"Vehicle %d sits on its tyres and matches its simulator length" % body)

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
