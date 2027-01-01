class_name TestAg2Nuclear
extends RefCounted
## Unit tests for the 7x7 nuclear plant and consolidated visual looks.


static func run(assert_fn: Callable) -> void:
	_test_nuclear_plant_specs(assert_fn)
	_test_nuclear_looks_and_picking(assert_fn)
	_test_solar_and_water_looks(assert_fn)
	_test_menu_deduplication(assert_fn)
	_test_old_save_compatibility(assert_fn)


static func _test_nuclear_plant_specs(assert_fn: Callable) -> void:
	var utilities: UtilitiesSystem = UtilitiesSystem.new(16, 16)
	var def: Dictionary = utilities.get_def("nuclear_plant")
	assert_fn.call(not def.is_empty(), "nuclear_plant definition exists")
	var sz: Array = def.get("size", []) as Array
	assert_fn.call(sz.size() == 2 and int(sz[0]) == 7 and int(sz[1]) == 7, "nuclear_plant size is 7x7")
	assert_fn.call(int(def.get("cost", 0)) == 60000, "nuclear_plant cost is 60,000")
	assert_fn.call(int(def.get("upkeep", 0)) == 1500, "nuclear_plant upkeep is 1,500")
	assert_fn.call(int(def.get("capacity", 0)) == 3200, "nuclear_plant capacity is 3,200")


static func _test_nuclear_looks_and_picking(assert_fn: Callable) -> void:
	ModelDefs.forget()
	var looks: Array[String] = ModelDefs.models_of("nuclear_plant")
	assert_fn.call(looks.size() == 3, "nuclear_plant has 3 visual looks")
	assert_fn.call(looks.has("x2_nuclear_power_station_redo") and looks.has("utility_nuclear_station") and looks.has("utility_nuclear_station_v2"), "nuclear_plant has all 3 expected looks")
	assert_fn.call(ModelDefs.pick_model("nuclear_plant", 0) == looks[0], "pick_model picks index 0")
	assert_fn.call(ModelDefs.pick_model("nuclear_plant", 1) == looks[1], "pick_model picks index 1")
	assert_fn.call(ModelDefs.pick_model("nuclear_plant", 2) == looks[2], "pick_model picks index 2")
	assert_fn.call(ModelDefs.pick_model("nuclear_plant", 3) == looks[0], "pick_model wraps around to index 0")
	for m: String in looks:
		assert_fn.call(ModelDefs.folder_of_model(m) == "services", "folder_of_model for %s is services" % m)


static func _test_solar_and_water_looks(assert_fn: Callable) -> void:
	ModelDefs.forget()
	var solar_looks: Array[String] = ModelDefs.models_of("solar_farm")
	assert_fn.call(solar_looks.size() >= 2 and solar_looks.has("utility_solar_park") and solar_looks.has("utility_solar_park_v2"), "solar_farm has utility_solar_park looks")
	assert_fn.call(ModelDefs.model_of("water_works") == "sw_04_desalination_plant", "water_works uses sw_04_desalination_plant model")
	assert_fn.call(ModelDefs.model_of("water_treatment") == "sw_02_water_treatment", "water_treatment uses sw_02_water_treatment model")


static func _test_menu_deduplication(assert_fn: Callable) -> void:
	ModelDefs.forget()
	var menu: Dictionary = ModelDefs.menu_items()
	var power_items: Array = menu.get("power", []) as Array
	var duplicate_ids: Array[String] = ["utility_nuclear_station", "x2_nuclear_power_station_redo", "utility_nuclear_station_v2", "utility_solar_park", "utility_solar_park_v2"]
	for item: Dictionary in power_items:
		assert_fn.call(not duplicate_ids.has(str(item.get("service", ""))), "power menu does not contain duplicate %s" % str(item.get("service", "")))

	var nuclear_cards: int = 0
	var solar_cards: int = 0
	for item: Dictionary in BottomToolbar.ITEMS.get("power", []) as Array:
		var s: String = str(item.get("service", ""))
		if s == "nuclear_plant":
			nuclear_cards += 1
		elif s == "solar_farm":
			solar_cards += 1
	assert_fn.call(nuclear_cards == 1, "exactly one nuclear_plant card on power menu")
	assert_fn.call(solar_cards == 1, "exactly one solar_farm card on power menu")


static func _test_old_save_compatibility(assert_fn: Callable) -> void:
	var utilities: UtilitiesSystem = UtilitiesSystem.new(16, 16)
	var preserved_ids: Array[String] = [
		"utility_nuclear_station",
		"x2_nuclear_power_station_redo",
		"utility_nuclear_station_v2",
		"utility_solar_park",
		"utility_solar_park_v2",
		"sw_02_water_treatment",
		"sw_04_desalination_plant",
	]
	for old_id: String in preserved_ids:
		assert_fn.call(utilities.has_def(old_id), "old utility definition %s is preserved for save loading" % old_id)
		var d: Dictionary = utilities.get_def(old_id)
		assert_fn.call(d.has("size") and d.has("cost") and d.has("capacity"), "old utility %s has required fields" % old_id)
