class_name TestArtAssets
extends RefCounted
## Verification tests for CC0 building models, assets/CREDITS.md, and 2-level LOD + distance culling.


static func run(assert_fn: Callable) -> void:
	_test_credits_and_all_model_paths(assert_fn)
	_test_lod_batches_and_culling(assert_fn)
	_test_blender_apartments(assert_fn)


static func _test_credits_and_all_model_paths(assert_fn: Callable) -> void:
	assert_fn.call(FileAccess.file_exists("res://assets/CREDITS.md"), "assets/CREDITS.md exists")
	var credits: String = FileAccess.get_file_as_string("res://assets/CREDITS.md")
	assert_fn.call(credits.contains("CC0"), "assets/CREDITS.md documents CC0 licensing")

	var reg: BuildingRegistry = BuildingRegistry.new()
	var view: BuildingView = BuildingView.new()
	view.use_owner_buildings = false
	var unique_paths: Dictionary = {}
	for def_v: Variant in reg.ordered_defs:
		var path: String = str((def_v as Dictionary).get("model_path", ""))
		if not path.is_empty():
			unique_paths[path] = true

	var all_real: bool = true
	var missing: Array[String] = []
	for path_v: Variant in unique_paths.keys():
		var path: String = str(path_v)
		if not view.has_real_mesh(path):
			all_real = false
			missing.append(path)
	assert_fn.call(unique_paths.size() == 11, "Registry references 11 distinct CC0 model paths (%d)" % unique_paths.size())
	assert_fn.call(all_real, "All building model_paths load as real meshes (missing: %s)" % str(missing))
	view.free()


static func _test_blender_apartments(assert_fn: Callable) -> void:
	var imports_ok: bool = true
	for style: String in BlenderApartment.STYLES:
		var pair: Dictionary = BlenderApartment.model_pair(style)
		if pair.is_empty():
			imports_ok = false
			continue
		var close: Mesh = pair["close"] as Mesh
		var mid: Mesh = pair["mid"] as Mesh
		imports_ok = imports_ok and close.get_surface_count() == 1 and mid.get_surface_count() == 1
		imports_ok = imports_ok and close.surface_get_array_index_len(0) <= 90000
		imports_ok = imports_ok and mid.surface_get_array_index_len(0) <= 7500
	assert_fn.call(imports_ok, "Four Blender apartment pairs import as single-surface meshes within their triangle limits")
	var view := BuildingView.new()
	view.use_owner_buildings = false
	view.set_apartment_maps(false)
	view.setup(ShowcaseBlock.build("european"))
	var near_batches: int = 0
	var middle_batches: int = 0
	var plain_materials: bool = true
	for child: Node in view.get_children():
		var batch: MultiMeshInstance3D = child as MultiMeshInstance3D
		if batch == null or not batch.has_meta("blender_apartment"):
			continue
		if str(batch.name).begins_with("BldMid_"):
			middle_batches += 1
		else:
			near_batches += 1
		var mat: ShaderMaterial = batch.material_override as ShaderMaterial
		plain_materials = plain_materials and not bool(mat.get_shader_parameter("use_maps"))
	assert_fn.call(near_batches > 0 and near_batches == middle_batches, "Normal building render batches use both Blender apartment distances")
	assert_fn.call(plain_materials, "Low renders the apartments without surface maps")
	view.free()


static func _test_lod_batches_and_culling(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(7, 64, 64)
	world.terrain.heights.fill(2.0)
	var view: BuildingView = BuildingView.new()
	view.use_owner_buildings = false
	view.setup(world)

	var def_r: Dictionary = world.building_registry.get_def("res_l_t1_2x2")
	var def_c: Dictionary = world.building_registry.get_def("com_h_t1_2x2")
	world.lot_subdivider.lots[1] = {"id": 1, "origin": Vector2i(4, 4), "size": Vector2i(2, 2), "zone_type": Zones.Type.RESIDENTIAL_LOW, "road_tile": Vector2i(4, 6), "facing": Vector2i(0, 1), "building_id": -1}
	world.lot_subdivider.lots[2] = {"id": 2, "origin": Vector2i(8, 4), "size": Vector2i(2, 2), "zone_type": Zones.Type.COMMERCIAL_HIGH, "road_tile": Vector2i(8, 6), "facing": Vector2i(0, 1), "building_id": -1}
	world.spawn_building(1, def_r, false)
	world.spawn_building(2, def_c, false)
	view.flush_dirty_chunks()

	assert_fn.call(view.get_rendered_instance_count() == 2, "BuildingView tracks 2 unique rendered buildings with LOD")
	assert_fn.call(view.get_multimesh_batch_count() == 2, "Full LOD builds 2 model batches")
	assert_fn.call(view.get_lod_box_batch_count() == 2, "Far box LOD builds 2 matching batches")

	view.set_lod_distances(300.0, 1200.0)
	assert_fn.call(view.get_lod_level_for_distance(150.0) == "full", "Distance 150m uses full mesh LOD")
	assert_fn.call(view.get_lod_level_for_distance(600.0) == "box", "Distance 600m uses box LOD")
	assert_fn.call(view.get_lod_level_for_distance(1500.0) == "culled", "Distance 1500m is culled")
	view.free()
