class_name TestCropSeasonsLive
extends RefCounted
## Comprehensive live tests for Job 4: Crop seasons and living farms.
## Verifies multi-crop assignment, climate-driven seasonal stages, harvest yields,
## agricultural water requirements, food supply chain integration, inspections,
## query tool reporting, and MultiMesh farm rendering.


static func _make_world(p_climate: String = "temperate") -> SimWorld:
	var w: SimWorld = SimWorld.new(42, 32, 32)
	w.terrain.heights.fill(2.0)
	if w.wide != null:
		w.wide.climate = p_climate
		if w.wide.weather != null:
			w.wide.weather.set_climate(p_climate)
	return w


static func _add_farm_estate(w: SimWorld, origin: Vector2i, p_crop: String = "") -> int:
	var uid: int = w.utilities.utility_buildings.size() + 1
	var data: Dictionary = {
		"id": uid,
		"def_id": "farm_estate",
		"kind": "resource",
		"upkeep": 50,
		"origin": origin,
		"size": Vector2i(3, 3),
	}
	if not p_crop.is_empty():
		data["crop"] = p_crop
	w.utilities.utility_buildings[uid] = data
	for dy: int in range(3):
		for dx: int in range(3):
			var idx: int = (origin.y + dy) * w.width + (origin.x + dx)
			if idx >= 0 and idx < w.utilities.tile_to_utility.size():
				w.utilities.tile_to_utility[idx] = uid
	return uid


static func _add_zoned_farm(w: SimWorld, origin: Vector2i, def_id: String, p_name: String, sz: Vector2i, p_crop: String = "") -> int:
	var bid: int = w.buildings.size() + 1
	var b: Dictionary = {
		"id": bid,
		"def_id": def_id,
		"name": p_name,
		"origin": origin,
		"size": sz,
		"zone_cat": Zones.Category.INDUSTRIAL,
		"density": 1,
		"tier": 1,
		"residents": 0,
		"jobs": 4,
		"power_use": 2,
		"water_use": 4,
		"kind": "farming",
		"abandoned": false,
		"has_power": true,
		"has_water": true,
	}
	if not p_crop.is_empty():
		b["crop"] = p_crop
	w.buildings[bid] = b
	for dy: int in range(sz.y):
		for dx: int in range(sz.x):
			var idx: int = (origin.y + dy) * w.width + (origin.x + dx)
			if idx >= 0 and idx < w.tile_to_building.size():
				w.tile_to_building[idx] = bid
	return bid


static func run(assert_fn: Callable) -> void:
	_test_crop_assignments(assert_fn)
	_test_climate_resolution(assert_fn)
	_test_crop_stages_and_schedules(assert_fn)
	_test_monthly_harvest(assert_fn)
	_test_crop_water_need(assert_fn)
	_test_farm_income(assert_fn)
	_test_specialisations_integration(assert_fn)
	_test_inspection_and_query(assert_fn)
	_test_farm_view_multi_crop(assert_fn)


static func _test_crop_assignments(assert_fn: Callable) -> void:
	var w: SimWorld = _make_world("temperate")
	var bid_orchard: int = _add_zoned_farm(w, Vector2i(2, 2), "ind_l_t1_2x2f", "Apple Orchard", Vector2i(2, 2))
	var bid_veg: int = _add_zoned_farm(w, Vector2i(6, 2), "ind_l_t1_3x3", "Vegetable Patch", Vector2i(3, 3))
	var bid_grain: int = _add_zoned_farm(w, Vector2i(11, 2), "ind_l_t1_4x4", "Grain Farm", Vector2i(4, 4))

	assert_fn.call(LivingFarms.crop_for_farm(w.buildings[bid_orchard], w) == CropSeasons.CROP_ORCHARDS, "Orchard resolves to CropSeasons.CROP_ORCHARDS")
	assert_fn.call(LivingFarms.crop_for_farm(w.buildings[bid_veg], w) == CropSeasons.CROP_VEGETABLES, "Vegetable Farm resolves to CropSeasons.CROP_VEGETABLES")
	assert_fn.call(LivingFarms.crop_for_farm(w.buildings[bid_grain], w) == CropSeasons.CROP_WHEAT, "Grain Farm resolves to CropSeasons.CROP_WHEAT")

	var uid_explicit: int = _add_farm_estate(w, Vector2i(16, 2), CropSeasons.CROP_RICE)
	assert_fn.call(LivingFarms.crop_for_farm(w.utilities.utility_buildings[uid_explicit], w) == CropSeasons.CROP_RICE, "Explicit crop key on farm estate is preserved")

	# Water proximity in wet climate turns farm estate to rice
	var w_wet: SimWorld = _make_world("wet")
	for corner_y: int in range(20, 22):
		for corner_x: int in range(20, 22):
			w_wet.terrain.set_corner_height(corner_x, corner_y, -8.0)  # a water tile (the old test used a water layer that does not exist)
	var uid_water: int = _add_farm_estate(w_wet, Vector2i(19, 19))
	assert_fn.call(LivingFarms.crop_for_farm(w_wet.utilities.utility_buildings[uid_water], w_wet) == CropSeasons.CROP_RICE, "Farm estate beside water in wet climate grows rice")


static func _test_climate_resolution(assert_fn: Callable) -> void:
	var w_cold: SimWorld = _make_world("cold")
	assert_fn.call(LivingFarms.climate_for_world(w_cold) == CropSeasons.CLIMATE_COLD, "Cold city resolves to CLIMATE_COLD")

	var w_hot: SimWorld = _make_world("hot")
	assert_fn.call(LivingFarms.climate_for_world(w_hot) == CropSeasons.CLIMATE_HOT, "Hot city resolves to CLIMATE_HOT")

	var w_dry: SimWorld = _make_world("dry")
	assert_fn.call(LivingFarms.climate_for_world(w_dry) == CropSeasons.CLIMATE_HOT, "Dry city resolves to CLIMATE_HOT")

	var w_temp: SimWorld = _make_world("temperate")
	assert_fn.call(LivingFarms.climate_for_world(w_temp) == CropSeasons.CLIMATE_MILD, "Temperate city resolves to CLIMATE_MILD")

	var w_wet: SimWorld = _make_world("wet")
	assert_fn.call(LivingFarms.climate_for_world(w_wet) == CropSeasons.CLIMATE_MILD, "Wet city resolves to CLIMATE_MILD")

	assert_fn.call(LivingFarms.climate_for_world(null) == CropSeasons.CLIMATE_MILD, "Null world defaults safely to CLIMATE_MILD")


static func _test_crop_stages_and_schedules(assert_fn: Callable) -> void:
	# Wheat in mild: Jan bare, Mar sown, Jun green, Jul ripe, Aug harvested
	assert_fn.call(LivingFarms.stage_for_crop(CropSeasons.CROP_WHEAT, 0, CropSeasons.CLIMATE_MILD) == LivingFarms.Stage.BARE, "Mild wheat Jan is BARE")
	assert_fn.call(LivingFarms.stage_for_crop(CropSeasons.CROP_WHEAT, 2, CropSeasons.CLIMATE_MILD) == LivingFarms.Stage.SOWN, "Mild wheat Mar is SOWN")
	assert_fn.call(LivingFarms.stage_for_crop(CropSeasons.CROP_WHEAT, 5, CropSeasons.CLIMATE_MILD) == LivingFarms.Stage.GREEN, "Mild wheat Jun is GREEN")
	assert_fn.call(LivingFarms.stage_for_crop(CropSeasons.CROP_WHEAT, 6, CropSeasons.CLIMATE_MILD) == LivingFarms.Stage.RIPE, "Mild wheat Jul is RIPE")
	assert_fn.call(LivingFarms.stage_for_crop(CropSeasons.CROP_WHEAT, 7, CropSeasons.CLIMATE_MILD) == LivingFarms.Stage.HARVESTED, "Mild wheat Aug is HARVESTED")

	# Vegetables in mild double harvests in Jun and Oct
	var veg_harvests: Array[int] = CropSeasons.harvest_months(CropSeasons.CROP_VEGETABLES, CropSeasons.CLIMATE_MILD)
	assert_fn.call(veg_harvests.has(5) and veg_harvests.has(9), "Mild vegetables harvest twice: in June (5) and October (9)")

	# Rice in hot double harvests in May and Nov
	var rice_harvests: Array[int] = CropSeasons.harvest_months(CropSeasons.CROP_RICE, CropSeasons.CLIMATE_HOT)
	assert_fn.call(rice_harvests.has(4) and rice_harvests.has(10), "Hot rice harvests twice: in May (4) and November (10)")

	# Tractor working check
	assert_fn.call(LivingFarms.is_working_month_for_crop(CropSeasons.CROP_WHEAT, 2, CropSeasons.CLIMATE_MILD), "Sowing month Mar is a working month")
	assert_fn.call(not LivingFarms.is_working_month_for_crop(CropSeasons.CROP_WHEAT, 0, CropSeasons.CLIMATE_MILD), "Winter month Jan is not a working month for wheat")


static func _test_monthly_harvest(assert_fn: Callable) -> void:
	var w: SimWorld = _make_world("temperate")
	_add_zoned_farm(w, Vector2i(2, 2), "ind_l_t1_4x4", "Grain Farm", Vector2i(4, 4), CropSeasons.CROP_WHEAT) # 16 tiles

	w.month_count = 0 # Jan (bare)
	var h_jan: Dictionary = LivingFarms.monthly_harvest(w)
	assert_fn.call(int(h_jan["total"]) == 0, "No crops harvested in January (fallow season)")

	w.month_count = 7 # Aug (wheat harvest in mild)
	var h_aug: Dictionary = LivingFarms.monthly_harvest(w)
	assert_fn.call(int(h_aug["total"]) == 1600, "16 tiles of wheat harvest 1600 units in August (16 * 100)")
	assert_fn.call(int(h_aug[CropSeasons.CROP_WHEAT]) == 1600, "Breakdown reflects 1600 units of wheat")

	# Starting city farm yield multiplier increases harvest
	w.tuning["starting_cities"] = {"farm_yield_mult": 1.25}
	var h_perk: Dictionary = LivingFarms.monthly_harvest(w)
	assert_fn.call(int(h_perk["total"]) == 2000, "Agrarian starting city perk increases harvest to 2000 units (1600 * 1.25)")
	w.tuning.erase("starting_cities")


static func _test_crop_water_need(assert_fn: Callable) -> void:
	var w: SimWorld = _make_world("temperate")
	_add_farm_estate(w, Vector2i(2, 2), CropSeasons.CROP_WHEAT) # 9 tiles
	_add_farm_estate(w, Vector2i(8, 2), CropSeasons.CROP_RICE)  # 9 tiles

	w.month_count = 0 # Jan (bare)
	var water_jan: float = LivingFarms.monthly_crop_water_need(w)

	w.month_count = 5 # Jun (summer growing season)
	var water_jun: float = LivingFarms.monthly_crop_water_need(w)
	assert_fn.call(water_jun > water_jan * 2.0, "Crop water demand in June growing season is much higher than January fallow (%.2f > %.2f)" % [water_jun, water_jan])

	var per_rice: float = CropSeasons.get_water_need(CropSeasons.CROP_RICE, 5, CropSeasons.CLIMATE_MILD)
	var per_wheat: float = CropSeasons.get_water_need(CropSeasons.CROP_WHEAT, 5, CropSeasons.CLIMATE_MILD)
	assert_fn.call(per_rice > per_wheat, "Paddy rice consumes more water per tile than dry wheat (%.2f > %.2f)" % [per_rice, per_wheat])


static func _test_farm_income(assert_fn: Callable) -> void:
	var w: SimWorld = _make_world("temperate")
	assert_fn.call(LivingFarms.monthly_income(w) == 0, "No farms earns 0 income")

	_add_zoned_farm(w, Vector2i(2, 2), "ind_l_t1_4x4", "Grain Farm", Vector2i(4, 4), CropSeasons.CROP_WHEAT)
	w.month_count = 0 # Jan (bare)
	var inc_jan: int = LivingFarms.monthly_income(w)
	assert_fn.call(inc_jan > 0, "Farms produce positive base income in winter (%d)" % inc_jan)

	w.month_count = 7 # Aug (harvest)
	var inc_aug: int = LivingFarms.monthly_income(w)
	assert_fn.call(inc_aug > inc_jan * 1.8, "Harvest month earns significantly more than winter (%d vs %d)" % [inc_aug, inc_jan])

	# Starting city farm yield multiplier increases income
	w.tuning["starting_cities"] = {"farm_yield_mult": 1.25}
	var inc_boosted: int = LivingFarms.monthly_income(w)
	assert_fn.call(inc_boosted > inc_aug, "Starting city farm yield bonus increases farm income (%d > %d)" % [inc_boosted, inc_aug])
	w.tuning.erase("starting_cities")


static func _test_specialisations_integration(assert_fn: Callable) -> void:
	var w: SimWorld = _make_world("temperate")
	w.demand_model.jobs_by_kind["farming"] = 50
	w.demand_model.pop_total = 200
	_add_zoned_farm(w, Vector2i(2, 2), "ind_l_t1_4x4", "Grain Farm", Vector2i(4, 4), CropSeasons.CROP_WHEAT)

	var sp: Specialisations = w.specialisations
	w.month_count = 0 # Jan (no harvest)
	sp.step_month(w)
	var base_crops: float = float(sp.chain["crops"])
	assert_fn.call(float(sp.chain.get("harvest", 0.0)) == 0.0, "Zero seasonal harvest added in January")

	w.month_count = 7 # Aug (harvest month: 1600 units)
	sp.step_month(w)
	var aug_crops: float = float(sp.chain["crops"])
	var aug_harvest: float = float(sp.chain.get("harvest", 0.0))
	assert_fn.call(aug_harvest > 100.0, "Substantial harvest added to food chain in August (%.1f)" % aug_harvest)
	assert_fn.call(aug_crops > base_crops, "Total crops available in August exceeds baseline (%.1f > %.1f)" % [aug_crops, base_crops])


static func _test_inspection_and_query(assert_fn: Callable) -> void:
	var w: SimWorld = _make_world("temperate")
	w.month_count = 5 # Jun
	var bid: int = _add_zoned_farm(w, Vector2i(4, 4), "ind_l_t1_2x2f", "Sweet Cherry Orchard", Vector2i(2, 2), CropSeasons.CROP_ORCHARDS)
	var uid: int = _add_farm_estate(w, Vector2i(10, 10), CropSeasons.CROP_WHEAT)

	# 1. Zoned building inspection
	var b_insp: Dictionary = w.get_building_inspection(4, 4)
	assert_fn.call(str(b_insp.get("crop", "")) == CropSeasons.CROP_ORCHARDS, "Inspection reports crop as orchards")
	assert_fn.call(str(b_insp.get("crop_name", "")) == "Orchards", "Inspection reports crop_name as Orchards")
	assert_fn.call(str(b_insp.get("crop_stage", "")) == "growing", "Inspection reports stage as growing in June")
	assert_fn.call(float(b_insp.get("crop_water_need", 0.0)) > 0.0, "Inspection reports positive crop water need")

	# 2. Utility farm estate inspection
	var u_insp: Dictionary = w.get_farm_estate_inspection(uid)
	assert_fn.call(str(u_insp.get("def_id", "")) == "farm_estate", "Estate inspection reports def_id")
	assert_fn.call(str(u_insp.get("crop", "")) == CropSeasons.CROP_WHEAT, "Estate inspection reports crop as wheat")
	assert_fn.call(int(u_insp.get("tiles", 0)) == 9, "Estate inspection reports 9 tiles")

	# 3. Query.at on zoned farm
	var q_b: Dictionary = Query.at(w, Vector2i(4, 4))
	assert_fn.call(int(q_b["kind"]) == Query.Kind.BUILDING, "Query on zoned farm returns Kind.BUILDING")
	var has_crop_row: bool = false
	for row_v: Variant in q_b["rows"] as Array:
		var r: Dictionary = row_v as Dictionary
		if str(r.get("label", "")) == "Crop" and str(r.get("value", "")).contains("Orchards"):
			has_crop_row = true
			break
	assert_fn.call(has_crop_row, "Query rows contain Crop label with Orchards")

	# 4. Query.at on utility farm estate
	var q_u: Dictionary = Query.at(w, Vector2i(10, 10))
	assert_fn.call(int(q_u["kind"]) == Query.Kind.BUILDING, "Query on farm estate returns Kind.BUILDING")
	assert_fn.call(str(q_u["title"]) == "Farm Estate", "Query title is Farm Estate")
	var has_estate_crop: bool = false
	for row_v: Variant in q_u["rows"] as Array:
		var r: Dictionary = row_v as Dictionary
		if str(r.get("label", "")) == "Crop" and str(r.get("value", "")).contains("Wheat"):
			has_estate_crop = true
			break
	assert_fn.call(has_estate_crop, "Farm estate query rows contain Crop label with Wheat")


static func _test_farm_view_multi_crop(assert_fn: Callable) -> void:
	var w: SimWorld = _make_world("temperate")
	w.month_count = 5 # Jun
	_add_farm_estate(w, Vector2i(2, 2), CropSeasons.CROP_WHEAT)
	_add_farm_estate(w, Vector2i(8, 2), CropSeasons.CROP_VEGETABLES)
	_add_farm_estate(w, Vector2i(14, 2), CropSeasons.CROP_ORCHARDS)

	var view: FarmView = FarmView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.setup(w)

	assert_fn.call(view.get_farms_count() == 3, "FarmView manages 3 distinct farms")
	assert_fn.call(view.get_farm_crop(0) == CropSeasons.CROP_WHEAT, "First farm is wheat")
	assert_fn.call(view.get_farm_crop(1) == CropSeasons.CROP_VEGETABLES, "Second farm is vegetables")
	assert_fn.call(view.get_farm_crop(2) == CropSeasons.CROP_ORCHARDS, "Third farm is orchards")

	assert_fn.call(view.field_base.get_instance_total() == 27, "3 farms of 3x3 populate 27 MultiMesh field tiles")
	assert_fn.call(view.crop_rows.get_instance_total() == 27, "3 farms populate 27 MultiMesh crop-row tiles in June")

	view.queue_free()
