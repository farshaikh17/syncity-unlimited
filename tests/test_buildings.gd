class_name TestBuildings
extends RefCounted
## Unit tests for BuildingRegistry, SimWorld building spawn/removal, and 10,000-building MultiMesh batching.


static func run(assert_fn: Callable) -> void:
	_test_registry_loading_and_matching(assert_fn)
	_test_spawn_remove_and_10k_multimesh(assert_fn)


static func _test_registry_loading_and_matching(assert_fn: Callable) -> void:
	var reg: BuildingRegistry = BuildingRegistry.new()
	assert_fn.call(reg.ordered_defs.size() >= 18, "BuildingRegistry loads definitions from data/buildings.json")
	var match_r: Dictionary = reg.find_best_match(Zones.Category.RESIDENTIAL, 1, 2, Vector2i(2, 2))
	assert_fn.call(str(match_r.get("id", "")) == "res_l_t2_2x2", "Matches 2x2 residential low tier 2")
	var fallback: Dictionary = reg.find_best_match(Zones.Category.COMMERCIAL, 3, 3, Vector2i(1, 1))
	assert_fn.call(not fallback.is_empty(), "Falls back cleanly for 1x1 lot when high-density 4x4 doesn't fit")


static func _test_spawn_remove_and_10k_multimesh(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 256, 256)
	world.terrain.heights.fill(2.0)
	var view: BuildingView = BuildingView.new()
	view.use_owner_buildings = false
	view.setup(world)

	var def_r: Dictionary = world.building_registry.get_def("res_l_t1_1x1")
	var def_c: Dictionary = world.building_registry.get_def("com_l_t1_1x1")
	var count: int = 0
	for y: int in range(0, 200, 2):
		for x: int in range(0, 200):
			if count >= 10000:
				break
			var lid: int = count + 1
			world.lot_subdivider.lots[lid] = {
				"id": lid,
				"origin": Vector2i(x, y),
				"size": Vector2i(1, 1),
				"zone_type": Zones.Type.RESIDENTIAL_LOW,
				"road_tile": Vector2i(x, y + 1),
				"facing": Vector2i(0, 1),
				"building_id": -1,
			}
			world.spawn_building(lid, def_r if (count % 2 == 0) else def_c)
			count += 1

	var t0: int = Time.get_ticks_usec()
	view.flush_dirty_chunks()
	var elapsed_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	print("  [PERF] 10,000 buildings MultiMesh build: %.2f ms (%d batches)" % [elapsed_ms, view.get_multimesh_batch_count()])
	assert_fn.call(view.get_rendered_instance_count() == 10000, "BuildingView renders 10,000 MultiMesh instances")
	assert_fn.call(view.get_multimesh_batch_count() < 200, "10,000 buildings batched per model/chunk (<200 draw batches)")

	_check_far_blocks(assert_fn, view)

	world.remove_building(1)
	view.flush_dirty_chunks()
	assert_fn.call(view.get_rendered_instance_count() == 9999, "Removing building updates MultiMesh count")
	view.free()


## Far blocks hold every building exactly once, and the models up close hang on them so both never show together.
static func _check_far_blocks(assert_fn: Callable, view: BuildingView) -> void:
	var far: int = 0
	var far_nodes: int = 0
	var hung: bool = true
	for node: Node in view.get_children():
		var mmi: MultiMeshInstance3D = node as MultiMeshInstance3D
		if mmi == null:
			continue
		if mmi.name.begins_with("BldFar_"):
			far += mmi.multimesh.instance_count
			far_nodes += 1
		elif mmi.name.begins_with("Bld_") or mmi.name.begins_with("BldMid_"):
			var parent: Node = mmi.get_node_or_null(mmi.visibility_parent)
			hung = hung and parent != null and parent.name.begins_with("BldFar_")
	assert_fn.call(far == view.get_rendered_instance_count(), "Every building is in exactly one far block (%d)" % far)
	assert_fn.call(far_nodes < view.get_multimesh_batch_count(), "Far blocks need fewer draw calls than near models (%d)" % far_nodes)
	assert_fn.call(hung, "Near and middle models hang on their far block")
