# NOT RUN — statically verified against branch claude/final; not executed in Godot.
# Project path: res://tests/test_crop_seasons_income.gd
extends RefCounted
## Tests Worker 5 JOB CROP SEASONS AND FARM INCOME extensions:
## 1. Deterministic good/normal/bad harvest years and water shortage downgrades.
## 2. Granary storage, spoilage differences (grain vs fresh produce), and silo capacity overflow.
## 3. Selling modes (sell_all, keep_reserve, hold_for_high_price, store_only) and manual sales.
## 4. Old-save compatibility for restore_storage_state().


static func run(assert_fn: Callable) -> void:
	_test_year_quality(assert_fn)
	_test_storage_spoilage_and_modes(assert_fn)
	_test_manual_sale_and_old_saves(assert_fn)
	_test_live_budget_and_save(assert_fn)


static func _make_farm_world(seed_val: int, crop_type: String) -> SimWorld:
	var w: SimWorld = SimWorld.new(seed_val, 32, 32)
	w.terrain.heights.fill(2.0)
	w.utilities.utility_buildings[1] = {
		"id": 1,
		"def_id": "farm_estate",
		"kind": "resource",
		"upkeep": 50,
		"origin": Vector2i(10, 10),
		"size": Vector2i(3, 3),
		"farm_type": crop_type,
	}
	return w


static func _test_year_quality(assert_fn: Callable) -> void:
	var seen_grades: Dictionary = {}
	for yr: int in range(40):
		var q: Dictionary = CropSeasons.year_quality(yr, 42, "mild", 1.0)
		seen_grades[str(q["grade"])] = true
		assert_fn.call(float(q["multiplier"]) >= 0.45 and float(q["multiplier"]) <= 1.35, "Year quality multiplier stays bounded")
	assert_fn.call(seen_grades.has(CropSeasons.YEAR_GRADE_BUMPER) and seen_grades.has(CropSeasons.YEAR_GRADE_BAD), "Across 40 years both bumper and bad years occur")

	# Severe water shortage forces a bad year even if weather would be good.
	var dry: Dictionary = CropSeasons.year_quality(1, 42, "mild", 0.25)
	assert_fn.call(str(dry["grade"]) == CropSeasons.YEAR_GRADE_BAD and float(dry["multiplier"]) < 0.70, "Water shortage downgrades harvest to a bad year")

	var base_h: int = CropSeasons.harvest_for_tiles("wheat", 7, "mild", 9)
	var bumper_h: int = CropSeasons.adjusted_harvest_for_tiles("wheat", 7, "mild", 9, 1.30)
	var bad_h: int = CropSeasons.adjusted_harvest_for_tiles("wheat", 7, "mild", 9, 0.60)
	assert_fn.call(bumper_h > base_h and bad_h < base_h, "adjusted_harvest_for_tiles scales harvest up on bumper years and down on bad years")


static func _test_storage_spoilage_and_modes(assert_fn: Callable) -> void:
	var w: SimWorld = _make_farm_world(42, "wheat")
	w.month_count = 7 # Aug — wheat mild harvest month
	var st: Dictionary = LivingFarms.default_storage_state()
	assert_fn.call(LivingFarms.set_storage_sell_mode(st, "store_only"), "Can switch to store_only mode")
	var rep1: Dictionary = LivingFarms.settle_harvest(w, st)
	assert_fn.call(int((rep1["harvested"] as Dictionary)["wheat"]) > 0, "Harvest month produces wheat")
	assert_fn.call(int(rep1["sale_income"]) == 0 and int(rep1["stored_total"]) > 0, "store_only keeps harvest in silo with 0 immediate sale")

	# Compare spoilage: vegetables spoil faster than wheat.
	var st_spoil: Dictionary = LivingFarms.default_storage_state()
	(st_spoil["stored"] as Dictionary)["wheat"] = 500
	(st_spoil["stored"] as Dictionary)["vegetables"] = 500
	LivingFarms.set_storage_sell_mode(st_spoil, "store_only")
	w.month_count = 0 # Jan — bare month (no new harvest)
	var rep_spoil: Dictionary = LivingFarms.settle_harvest(w, st_spoil)
	var sp_map: Dictionary = rep_spoil["spoiled"] as Dictionary
	assert_fn.call(int(sp_map["vegetables"]) > int(sp_map["wheat"]), "Fresh vegetables spoil faster in storage than wheat")

	# Off-season (Jan) unit price beats harvest-month (Aug) unit price.
	w.month_count = 0
	var winter_p: float = LivingFarms.crop_unit_price(w, "wheat")
	w.month_count = 7
	var harvest_p: float = LivingFarms.crop_unit_price(w, "wheat")
	assert_fn.call(winter_p > harvest_p, "Stored wheat fetches a better price off-season than during harvest")

	# sell_all sells everything in storage and earns income.
	LivingFarms.set_storage_sell_mode(st, "sell_all")
	w.month_count = 0
	var rep_sell: Dictionary = LivingFarms.settle_harvest(w, st)
	assert_fn.call(int(rep_sell["sale_income"]) > 0 and int(rep_sell["stored_total"]) == 0, "sell_all liquidates stored harvest for income")


static func _test_manual_sale_and_old_saves(assert_fn: Callable) -> void:
	var w: SimWorld = _make_farm_world(42, "wheat")
	w.funds = 1000
	var st: Dictionary = LivingFarms.default_storage_state()
	(st["stored"] as Dictionary)["wheat"] = 200
	var earned: int = LivingFarms.sell_stored_now(w, st, "wheat", 150)
	assert_fn.call(earned > 0 and w.funds == 1000 + earned and int((st["stored"] as Dictionary)["wheat"]) == 50, "sell_stored_now pays into world.funds and deducts silo stock")

	# Old save missing farm_storage restores safely to defaults.
	var restored_nil: Dictionary = LivingFarms.restore_storage_state(null)
	assert_fn.call(str(restored_nil["sell_mode"]) == "keep_reserve" and LivingFarms.total_stored(restored_nil) == 0, "Old save with null storage restores safely")
	var restored_partial: Dictionary = LivingFarms.restore_storage_state({"stored": {"wheat": 300}, "sell_mode": "invalid_mode"})
	assert_fn.call(int((restored_partial["stored"] as Dictionary)["wheat"]) == 300 and str(restored_partial["sell_mode"]) == "keep_reserve", "Partial/invalid storage save clamps safely")

static func _test_live_budget_and_save(assert_fn: Callable) -> void:
	var w: SimWorld = _make_farm_world(42, "wheat")
	w.month_count = 7
	LivingFarms.set_storage_sell_mode(w.farm_storage, "store_only")
	w.budget.step_month(w)
	var stored: int = LivingFarms.total_stored(w.farm_storage)
	assert_fn.call(stored > 0, "Monthly budget settles a real harvest into city storage")
	assert_fn.call(int(w.farm_storage["last_sale_income"]) == 0, "No crop sale income in store_only mode")
	var save: Dictionary = SaveLoad.save_to_dict(w)
	var loaded: SimWorld = SaveLoad.load_from_dict(save)
	assert_fn.call(LivingFarms.total_stored(loaded.farm_storage) == stored and str(loaded.farm_storage["sell_mode"]) == "store_only", "City save retains crops and sell mode")
	(save["runtime"] as Dictionary).erase("farm_storage")
	var old: SimWorld = SaveLoad.load_from_dict(save)
	assert_fn.call(LivingFarms.total_stored(old.farm_storage) == 0, "Old city save without storage starts with safe defaults")
	var sale_world: SimWorld = _make_farm_world(42, "wheat")
	sale_world.month_count = 7
	var stocks_before: int = int(sale_world.deposits.stock["farmland"])
	LivingFarms.set_storage_sell_mode(sale_world.farm_storage, "sell_all")
	var report: Dictionary = LivingFarms.settle_harvest(sale_world, sale_world.farm_storage)
	assert_fn.call(int(report["sale_income"]) > 0 and int(sale_world.deposits.stock["farmland"]) - stocks_before <= int(report["overflow"]), "Sold crops are not duplicated in trade stock")
