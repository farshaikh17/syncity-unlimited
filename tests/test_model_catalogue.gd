class_name TestModelCatalogue
extends RefCounted
## Building models come from their folders: broken descriptions are refused, thousands of models work, a city uses a share.

const DIR: String = "user://test_catalogue"


static func run(assert_fn: Callable) -> void:
	print("--- TestModelCatalogue ---")
	_test_real_folders(assert_fn)
	_test_broken_files(assert_fn)
	_test_many(assert_fn)
	_test_unloadable(assert_fn)
	OwnerBuildingTable.use_catalogue({})


static func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)


static func _wipe(dir: String) -> void:
	var access: DirAccess = DirAccess.open(dir)
	if access == null:
		return
	for f: String in access.get_files():
		DirAccess.remove_absolute(dir.path_join(f))
	for d: String in access.get_directories():
		_wipe(dir.path_join(d))
	DirAccess.remove_absolute(dir)


static func _test_real_folders(assert_fn: Callable) -> void:
	OwnerBuildingTable.use_catalogue({})
	var found: Dictionary = OwnerBuildingTable.catalogue()
	assert_fn.call((found["problems"] as Array).is_empty(), "Every model description in the game is accepted (%s)" % str(found["problems"]))
	assert_fn.call((found["folders"] as Dictionary).size() >= 55, "The models are found in their folders (%d)" % (found["folders"] as Dictionary).size())
	var usable: bool = true
	for id: String in (found["folders"] as Dictionary).keys():
		var pack: Dictionary = OwnerModels.street_building(id)
		usable = usable and not pack.is_empty() and OwnerBuildingTable.pack_problem(pack).is_empty()
	assert_fn.call(usable, "Every described model loads and is inside the limits")


static func _test_broken_files(assert_fn: Callable) -> void:
	_wipe(DIR)
	var good: String = '{"type": "homes", "density": 1, "wealth": 2}'
	_write(DIR + "/a/good.model.json", good)
	var bad: Dictionary = {
		"not_json": '{"type": "homes",',
		"a_list": '[1, 2]',
		"no_type": '{"density": 1}',
		"bad_type": '{"type": "castle", "density": 1}',
		"bad_density": '{"type": "homes", "density": 7}',
		"bad_wealth": '{"type": "homes", "density": 1, "wealth": [3, 1]}',
		"half_density": '{"type": "homes", "density": 1.5}',
		"bad_weight": '{"type": "homes", "density": 1, "weight": 0}',
		"typo": '{"type": "homes", "density": 1, "welth": 2}',
		"bad_size": '{"type": "homes", "density": 1, "size": 40}',
		"empty_rows": '{"rows": []}',
		"one_bad_row": '{"rows": [{"type": "homes", "density": 1}, {"type": "homes"}]}',
		"no_files": good,
	}
	for name: String in bad:
		_write("%s/b/%s.model.json" % [DIR, name], str(bad[name]))
	_write(DIR + "/z/good.model.json", good)
	var found: Dictionary = ModelCatalogue.scan(DIR, func(file: String) -> bool: return not file.contains("no_files"))
	var rows: Array = found["rows"] as Array
	assert_fn.call(rows.size() == 1 and str(rows[0]["id"]) == "good", "Only the good description is taken (%d rows)" % rows.size())
	assert_fn.call((found["problems"] as Array).size() == bad.size() + 1, "Each broken file and the repeated id is reported (%d)" % (found["problems"] as Array).size())
	var words: String = "\n".join(PackedStringArray(found["problems"] as Array))
	assert_fn.call(words.contains("welth") and words.contains("no_files_near.glb is missing") and words.contains("already used"), "The reports say what is wrong")
	_wipe(DIR)


static func _test_many(assert_fn: Callable) -> void:
	_wipe(DIR)
	var types: Array[String] = ["homes", "shops", "industry"]
	for i: int in range(3000):
		_write("%s/pack_%d/m%04d.model.json" % [DIR, i % 30, i], '{"type": "%s", "density": %d, "wealth": %d%s}' % [types[i % 3], 1 + (i / 3) % 3, 1 + (i / 9) % 3, ', "size": [2, 6]' if i % 10 == 0 else ""])
	var t0: int = Time.get_ticks_msec()
	var found: Dictionary = ModelCatalogue.scan(DIR, func(_file: String) -> bool: return true)
	var scan_ms: int = Time.get_ticks_msec() - t0
	assert_fn.call((found["rows"] as Array).size() == 3000 and (found["problems"] as Array).is_empty(), "3,000 models are read (%d ms)" % scan_ms)
	OwnerBuildingTable.set_city_seed(1)
	OwnerBuildingTable.use_catalogue(found)
	var used: Dictionary = {}
	for row: Dictionary in OwnerBuildingTable.models():
		used[row["id"]] = true
	var limit: int = int((OwnerBuildingTable.data().get("catalogue", {}) as Dictionary).get("max_models_in_a_city", 90))
	assert_fn.call(used.size() == limit, "A city uses at most the configured %d of them (%d)" % [limit, used.size()])
	var covered: bool = true
	for zone: int in range(1, 4):
		for den: int in range(1, 4):
			for tier: int in range(1, 4):
				covered = covered and not OwnerBuildingTable.pick(zone, den, tier, "", false, 5).is_empty()
	assert_fn.call(covered, "Every type, density and wealth still has a model")
	var baseline: Dictionary = ModelCatalogue.active_ids(found["rows"], limit, 1, ["m0000", "missing"])
	assert_fn.call(baseline.size() == limit and baseline.has("m0000") and not baseline.has("missing"), "A configured baseline counts toward the model cap; missing models stay excluded")
	var first: String = OwnerBuildingTable.pick(1, 2, 2, "", false, 41)
	OwnerBuildingTable.use_catalogue(found)
	assert_fn.call(first == OwnerBuildingTable.pick(1, 2, 2, "", false, 41), "The same city picks the same model again")
	var t1: int = Time.get_ticks_msec()
	for bid: int in range(20000):
		OwnerBuildingTable.pick(1 + bid % 3, 1 + bid % 3, 2, "", false, bid)
	var pick_ms: int = Time.get_ticks_msec() - t1
	assert_fn.call(pick_ms < 1500, "20,000 picks stay quick (%d ms)" % pick_ms)
	OwnerBuildingTable.set_city_seed(2)
	var other: Dictionary = {}
	for row: Dictionary in OwnerBuildingTable.models():
		other[row["id"]] = true
	assert_fn.call(other.keys() != used.keys(), "Another city gets a different share")
	OwnerBuildingTable.set_city_seed(0)
	_wipe(DIR)


static func _test_unloadable(assert_fn: Callable) -> void:
	var found: Dictionary = {"rows": [], "folders": {}, "problems": []}
	for id: String in ["no_such_model", "villa_01"]:
		(found["rows"] as Array).append({"id": id, "zone": [1], "density": [1, 1], "tier": [3, 3], "weight": 1, "corner": false})
	OwnerBuildingTable.use_catalogue(found)
	var all_good: bool = true
	for bid: int in range(20):
		all_good = all_good and OwnerBuildingTable.pick_loadable(1, 1, 3, "home", false, bid) == "villa_01"
	assert_fn.call(all_good, "A model that does not load is dropped and the plot gets another")
	assert_fn.call(OwnerBuildingTable.models().size() == 1, "The broken model is gone from the list")
