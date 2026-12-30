class_name TestBuildingLifeLive
extends RefCounted
## Headless verification for Job 5: Building life: ageing, wear, repair and its cost.
## Tests lifecycle registration, age tracking, wear progression, inspection reporting,
## manual/command repair, automatic city maintenance, budget integration, and save/load persistence.


static func _make_world(seed_val: int = 42) -> SimWorld:
	var w: SimWorld = SimWorld.new(seed_val, 32, 32)
	w.terrain.heights.fill(2.0)
	w.funds = 100000
	return w


static func _add_sample_building(w: SimWorld, pos: Vector2i, cat: int = Zones.Category.RESIDENTIAL, tier: int = 1) -> int:
	var lot_id: int = w.lot_subdivider.lots.size() + 1
	w.lot_subdivider.lots[lot_id] = {
		"id": lot_id,
		"origin": pos,
		"size": Vector2i(2, 2),
		"zone_type": Zones.Type.RESIDENTIAL_LOW if cat == Zones.Category.RESIDENTIAL else (Zones.Type.COMMERCIAL_LOW if cat == Zones.Category.COMMERCIAL else Zones.Type.INDUSTRIAL_HEAVY),
		"settled": false,
		"building_id": -1,
	}
	var def: Dictionary = {
		"id": "sample_home_%d" % lot_id,
		"name": "Sample Home",
		"zone_cat": cat,
		"density": 1,
		"tier": tier,
		"residents": 10 if cat == Zones.Category.RESIDENTIAL else 0,
		"jobs": 0 if cat == Zones.Category.RESIDENTIAL else 15,
		"power_use": 1,
		"water_use": 1,
		"height_m": 8.0,
		"stage": 2,
	}
	return w.spawn_building(lot_id, def)


static func run(assert_fn: Callable) -> void:
	print("--- TestBuildingLifeLive ---")
	_test_registration_and_initial_state(assert_fn)
	_test_ageing_and_wear_progression(assert_fn)
	_test_inspection_and_problems(assert_fn)
	_test_manual_and_command_repair(assert_fn)
	_test_automatic_maintenance_and_budget(assert_fn)
	_test_desirability_wear_effect(assert_fn)
	_test_save_load_roundtrip_and_legacy(assert_fn)


static func _test_registration_and_initial_state(assert_fn: Callable) -> void:
	var w: SimWorld = _make_world()
	var bid: int = _add_sample_building(w, Vector2i(10, 10), Zones.Category.RESIDENTIAL, 1)

	assert_fn.call(w.building_life.has_building(bid), "Building registered in building_life on spawn")
	var life: BuildingLife = w.building_life.get_life(bid)
	assert_fn.call(life != null, "get_life returns BuildingLife instance")
	assert_fn.call(life.stage == BuildingLife.STAGE_FINISHED, "Spawned building starts in STAGE_FINISHED")
	assert_fn.call(life.total_age_months == 0, "Initial age is 0 months")
	assert_fn.call(life.months_in_stage == 0, "Initial months_in_stage is 0")
	assert_fn.call(is_equal_approx(life.wear(), 0.0), "Initial wear is 0.0")
	assert_fn.call(not life.is_worn(), "New building is not worn")

	w.remove_building(bid)
	assert_fn.call(not w.building_life.has_building(bid), "Removed building is erased from building_life")


static func _test_ageing_and_wear_progression(assert_fn: Callable) -> void:
	var w: SimWorld = _make_world()
	var bid: int = _add_sample_building(w, Vector2i(8, 8), Zones.Category.RESIDENTIAL, 1)
	var life: BuildingLife = w.building_life.get_life(bid)
	var dur: int = life.stage_duration(BuildingLife.STAGE_FINISHED, life.tier, life.wealth)

	# Step months halfway through finished duration
	for m: int in range(dur / 2):
		w.month_count += 1
		w.building_life.step_month(w)

	assert_fn.call(life.total_age_months == dur / 2, "total_age_months tracks monthly aging")
	assert_fn.call(life.stage == BuildingLife.STAGE_FINISHED, "Still in finished stage halfway through lifespan")
	assert_fn.call(life.wear() > 0.0 and life.wear() < 0.40, "Wear increases gradually during finished stage (%.2f)" % life.wear())
	assert_fn.call(not life.is_worn(), "Not yet worn halfway through finished stage")

	# Step remaining months to trigger transition to STAGE_WORN
	for m: int in range(dur - (dur / 2) + 1):
		w.month_count += 1
		w.building_life.step_month(w)

	assert_fn.call(life.stage == BuildingLife.STAGE_WORN, "Building transitions to STAGE_WORN when finished duration elapses")
	assert_fn.call(life.is_worn(), "is_worn() returns true for worn building")
	assert_fn.call(life.wear() >= 0.40, "Worn building wear is at least 0.40 (got %.2f)" % life.wear())


static func _test_inspection_and_problems(assert_fn: Callable) -> void:
	var w: SimWorld = _make_world()
	var bid: int = _add_sample_building(w, Vector2i(12, 12), Zones.Category.COMMERCIAL, 2)
	var insp_new: Dictionary = w.get_building_inspection(12, 12)

	assert_fn.call(insp_new.has("age_months") and insp_new.has("age_years"), "Inspection includes age_months and age_years")
	assert_fn.call(insp_new.has("life_stage") and insp_new.has("wear"), "Inspection includes life_stage and wear")
	assert_fn.call(insp_new.has("repair_cost"), "Inspection includes repair_cost")
	assert_fn.call(int(insp_new["repair_cost"]) > 0, "Repair cost is a positive amount ($%d)" % int(insp_new["repair_cost"]))
	assert_fn.call(not (insp_new["problems"] as Array).has("Needs Maintenance"), "Fresh building does not need maintenance")

	# Age building until worn
	var life: BuildingLife = w.building_life.get_life(bid)
	life.stage = BuildingLife.STAGE_WORN
	life.months_in_stage = 5
	w.buildings[bid]["life_stage"] = BuildingLife.STAGE_WORN

	var insp_worn: Dictionary = w.get_building_inspection(12, 12)
	assert_fn.call(str(insp_worn["life_stage"]) == BuildingLife.STAGE_WORN, "Inspection reflects STAGE_WORN")
	assert_fn.call(float(insp_worn["wear"]) >= 0.40, "Inspection reports wear >= 0.40")
	assert_fn.call((insp_worn["problems"] as Array).has("Needs Maintenance"), "Inspection lists 'Needs Maintenance' problem")


static func _test_manual_and_command_repair(assert_fn: Callable) -> void:
	var w: SimWorld = _make_world()
	var bid: int = _add_sample_building(w, Vector2i(14, 14), Zones.Category.RESIDENTIAL, 1)
	var life: BuildingLife = w.building_life.get_life(bid)
	life.stage = BuildingLife.STAGE_WORN
	life.months_in_stage = 10
	w.buildings[bid]["life_stage"] = BuildingLife.STAGE_WORN

	var funds_before: int = w.funds
	var cost: int = w.building_life.compute_repair_cost(bid, w.buildings[bid])
	assert_fn.call(cost > 0, "Repair cost is positive (%d)" % cost)

	# Direct world repair
	var rep_result: Dictionary = w.repair_building(bid)
	assert_fn.call(bool(rep_result["ok"]), "Repair succeeds on worn building")
	assert_fn.call(w.funds == funds_before - cost, "Repair deducts cost from city funds (%d -> %d)" % [funds_before, w.funds])
	assert_fn.call(life.stage == BuildingLife.STAGE_FINISHED, "Repaired building returns to STAGE_FINISHED")
	assert_fn.call(life.months_in_stage == 0, "Repaired building resets months_in_stage to 0")
	assert_fn.call(life.renovation_count == 1, "Renovation count increments to 1")
	assert_fn.call(not life.is_worn(), "Repaired building is no longer worn")

	# Second repair on already repaired building should fail
	var rep_again: Dictionary = w.repair_building(bid)
	assert_fn.call(not bool(rep_again["ok"]) and str(rep_again["reason"]) == "not_worn", "Repair fails on building that is not worn")

	# Repair via CommandBus
	life.stage = BuildingLife.STAGE_WORN
	var cmd_ok: bool = w.command_bus.repair_building(bid)
	assert_fn.call(cmd_ok, "CommandBus.repair_building successfully repairs worn building")
	assert_fn.call(life.stage == BuildingLife.STAGE_FINISHED, "Building returned to STAGE_FINISHED via CommandBus")
	assert_fn.call(life.renovation_count == 2, "Renovation count increments to 2")


static func _test_automatic_maintenance_and_budget(assert_fn: Callable) -> void:
	var w: SimWorld = _make_world()
	var bid1: int = _add_sample_building(w, Vector2i(6, 6), Zones.Category.RESIDENTIAL, 1)
	var bid2: int = _add_sample_building(w, Vector2i(6, 10), Zones.Category.COMMERCIAL, 2)

	var l1: BuildingLife = w.building_life.get_life(bid1)
	var l2: BuildingLife = w.building_life.get_life(bid2)
	l1.stage = BuildingLife.STAGE_WORN
	l1.months_in_stage = 8
	l2.stage = BuildingLife.STAGE_WORN
	l2.months_in_stage = 12

	var report: Dictionary = w.building_life.step_month(w)
	assert_fn.call(int(report["worn_count"]) >= 2, "BuildingLifeSystem reports worn_count >= 2")
	assert_fn.call(int(report["repairs_count"]) >= 1, "Automatic maintenance repairs worn buildings")
	assert_fn.call(int(report["repair_cost"]) > 0, "Automatic maintenance incurred repair_cost")
	assert_fn.call(w.building_life.last_repair_cost == int(report["repair_cost"]), "last_repair_cost matches report")

	# Step budget to verify integration
	var b_report: Dictionary = w.budget.step_month(w, true)
	assert_fn.call(w.budget.last_building_repair_cost == int(report["repair_cost"]), "Budget stores last_building_repair_cost")
	assert_fn.call(int(b_report.get("building_repairs", 0)) == int(report["repair_cost"]), "Budget step_month reports building_repairs")


static func _test_desirability_wear_effect(assert_fn: Callable) -> void:
	var w: SimWorld = _make_world()
	var bid: int = _add_sample_building(w, Vector2i(16, 16), Zones.Category.RESIDENTIAL, 1)
	var life: BuildingLife = w.building_life.get_life(bid)

	# Fresh building has 0 wear
	assert_fn.call(is_equal_approx(w.building_life.get_wear(bid), 0.0), "Fresh building has 0 wear")

	# Worn building has high wear
	life.stage = BuildingLife.STAGE_WORN
	life.months_in_stage = 15
	var wear_val: float = w.building_life.get_wear(bid)
	assert_fn.call(wear_val >= 0.50, "Worn building has wear >= 0.50 (%.2f)" % wear_val)


static func _test_save_load_roundtrip_and_legacy(assert_fn: Callable) -> void:
	var w: SimWorld = _make_world()
	var bid1: int = _add_sample_building(w, Vector2i(10, 10), Zones.Category.RESIDENTIAL, 1)
	var bid2: int = _add_sample_building(w, Vector2i(14, 14), Zones.Category.COMMERCIAL, 2)

	var l1: BuildingLife = w.building_life.get_life(bid1)
	l1.total_age_months = 45
	l1.months_in_stage = 12
	l1.renovation_count = 3
	l1.stage = BuildingLife.STAGE_WORN

	var l2: BuildingLife = w.building_life.get_life(bid2)
	l2.total_age_months = 10
	l2.months_in_stage = 10
	l2.stage = BuildingLife.STAGE_FINISHED

	# Save to dict
	var data: Dictionary = SaveLoad.save_to_dict(w)
	assert_fn.call((data.get("runtime", {}) as Dictionary).has("building_life"), "Saved runtime includes building_life")

	# Load into fresh world
	var loaded: SimWorld = SaveLoad.load_from_dict(data)
	assert_fn.call(loaded.building_life.has_building(bid1), "Loaded world has building 1 in building_life")
	assert_fn.call(loaded.building_life.has_building(bid2), "Loaded world has building 2 in building_life")

	var rl1: BuildingLife = loaded.building_life.get_life(bid1)
	assert_fn.call(rl1.total_age_months == 45, "Loaded building 1 preserves total_age_months (45)")
	assert_fn.call(rl1.months_in_stage == 12, "Loaded building 1 preserves months_in_stage (12)")
	assert_fn.call(rl1.renovation_count == 3, "Loaded building 1 preserves renovation_count (3)")
	assert_fn.call(rl1.stage == BuildingLife.STAGE_WORN, "Loaded building 1 preserves stage STAGE_WORN")

	# Legacy save test (no building_life in runtime)
	var legacy_data: Dictionary = data.duplicate(true)
	(legacy_data["runtime"] as Dictionary).erase("building_life")
	var leg_world: SimWorld = SaveLoad.load_from_dict(legacy_data)
	assert_fn.call(leg_world.building_life.has_building(bid1), "Legacy save gracefully populates building_life for building 1")
	assert_fn.call(leg_world.building_life.has_building(bid2), "Legacy save gracefully populates building_life for building 2")
