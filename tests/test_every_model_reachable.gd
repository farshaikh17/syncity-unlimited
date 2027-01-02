## Every connected model can be met in play, and however many a city uses, only so many hold their detail meshes at once.
extends RefCounted


static func run(assert_fn: Callable) -> void:
	OwnerBuildingTable.use_catalogue({})
	OwnerBuildingTable.set_city_seed(1)
	_test_zone_models(assert_fn)
	_test_placed_models(assert_fn)
	_test_detail_cap(assert_fn)
	_test_invalid_detail_request(assert_fn)
	OwnerBuildingTable.set_city_seed(0)


static func _test_zone_models(assert_fn: Callable) -> void:
	var rows: Array = OwnerBuildingTable.catalogue()["rows"] as Array
	assert_fn.call(OwnerBuildingTable.models().size() == rows.size(), "All %d zone models are in use in a city (%d)" % [rows.size(), OwnerBuildingTable.models().size()])
	# Ask for a model the way a city does, for every building definition, plot size and corner.
	var zones: Dictionary = {"residential": 1, "commercial": 2, "industrial": 3}
	var met: Dictionary = {}
	for def: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/buildings.json")) as Array:
		for plot: int in range(1, 5):
			for corner: bool in [false, true]:
				var q: Array = [zones[def["zone"]], int(def["density"]), int(def["tier"]), str(def.get("kind", "")), corner]
				var found: Array[Dictionary] = OwnerBuildingTable.candidates(q[0], q[1], q[2], q[3], q[4], float(def["height_m"]), plot)
				if found.is_empty():
					found = OwnerBuildingTable.candidates(q[0], q[1], q[2], q[3], q[4], float(def["height_m"]))
				if found.is_empty():
					found = OwnerBuildingTable.candidates(q[0], q[1], q[2], q[3], q[4])
				for row: Dictionary in found:
					met[row["id"]] = true
	var never: Array[String] = []
	var no_files: Array[String] = []
	for row: Dictionary in rows:
		var id: String = str(row["id"])
		if not met.has(id) and not bool(row.get("rare", false)):
			never.append(id)
		if OwnerModels.building_info(id).is_empty():
			no_files.append(id)
	assert_fn.call(never.is_empty(), "Every zone model can be picked for some building (never picked: %s)" % str(never.slice(0, 10)))
	assert_fn.call(no_files.is_empty(), "Every zone model has files that load (broken: %s)" % str(no_files.slice(0, 10)))
	var reload_id: String = ""
	for row: Dictionary in rows:
		var candidate: String = str(row["id"])
		if not OwnerModels.building_info(candidate).is_empty():
			reload_id = candidate
			break
	OwnerModels.clear_caches()
	var reloaded: bool = not reload_id.is_empty() and not OwnerModels.building_info(reload_id).is_empty()
	assert_fn.call(reloaded, "A cleared model cache repopulates a real model")
	OwnerModels.clear_caches()


static func _test_placed_models(assert_fn: Callable) -> void:
	var broken: Array[String] = []
	for def_id: String in ModelDefs.ids():
		var id: String = ModelDefs.model_of(def_id)
		if not id.is_empty() and OwnerModels.building_info(id).is_empty():
			broken.append(id)
	assert_fn.call(broken.is_empty(), "Every service, utility and park model loads (broken: %s)" % str(broken.slice(0, 10)))


static func _test_detail_cap(assert_fn: Callable) -> void:
	var cfg: Dictionary = OwnerBuildingTable.data()["catalogue"] as Dictionary
	var usual: Variant = cfg["max_detail_models"]
	cfg["max_detail_models"] = 3
	var ids: Array[String] = []
	for row: Dictionary in OwnerBuildingTable.models():
		if ids.size() < 8 and not OwnerModels.building_info(str(row["id"])).is_empty():
			ids.append(str(row["id"]))
	var layer: OwnerBuildingLayer = OwnerBuildingLayer.new()
	var parts: Array = []
	for i: int in range(ids.size()):
		parts.append({"id": ids[i], "bid": i, "xf": Transform3D(Basis.IDENTITY, Vector3(float(i) * 40.0, 0.0, 0.0)), "col": Color.WHITE})
	layer.set_chunk_parts(Vector2i.ZERO, parts)
	layer.commit()
	assert_fn.call(layer.detail_count() == 0, "No detail meshes are loaded before the camera comes near")
	layer.refresh(Vector3(0.0, 30.0, 40.0), Vector3(0.0, -0.6, -0.8))
	assert_fn.call(layer.detail_count() > 0 and layer.detail_count() <= 3, "Only the nearest models are loaded in detail (%d)" % layer.detail_count())
	assert_fn.call(int(layer.stats["near"]) + int(layer.stats["mid"]) + int(layer.stats["far"]) == ids.size(), "Every building is still drawn")
	layer.refresh(Vector3(280.0, 30.0, 40.0), Vector3(0.0, -0.6, -0.8))
	var far_end: Dictionary = layer._slots[ids[ids.size() - 1]] as Dictionary
	assert_fn.call(far_end.has("detail") and layer.detail_count() <= 3, "Moving on loads the new neighbours and lets the old ones go (%d)" % layer.detail_count())
	assert_fn.call(not (layer._slots[ids[0]] as Dictionary).has("detail"), "The model left behind is freed")
	layer.free()
	cfg["max_detail_models"] = usual


static func _test_invalid_detail_request(assert_fn: Callable) -> void:
	var layer: OwnerBuildingLayer = OwnerBuildingLayer.new()
	var missing: String = "res://__missing_owner_model_for_test__.glb"
	layer._slots["missing"] = {"id": "missing"}
	layer._pending["missing"] = [missing] as Array[String]
	layer._active_detail_path = missing
	layer._finish_one_load()
	assert_fn.call(layer._pending.is_empty() and layer._held.is_empty() and layer._active_detail_path.is_empty() and bool(layer._slots["missing"].get("broken", false)), "Invalid threaded model clears the queue and marks only its slot broken")
	layer.free()
