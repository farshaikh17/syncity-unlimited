class_name TestAgeHappinessGrowth
extends RefCounted
## Tests for Job 10: Happiness by age group (children, adults, elderly) and its effect on growth.

static func run(check: Callable) -> void:
	print("--- TestAgeHappinessGrowth ---")
	_test_group_happiness_basics(check)
	_test_age_needs_lift_happiness(check)
	_test_birth_rate_and_family_growth(check)
	_test_elderly_longevity_and_mortality(check)
	_test_residential_demand_scaling(check)
	_test_building_inspection_and_problems(check)
	_test_age_neglect_and_recovery(check)
	_test_neighbourhood_age_happiness(check)
	_test_city_history_stats(check)
	_test_adviser_todo_age_alerts(check)
	_test_save_load_age_happiness(check)


static func _test_group_happiness_basics(check: Callable) -> void:
	var aging: AgingSystem = AgingSystem.new()
	var h: Dictionary = aging.get_group_happiness()
	check.call(h.has("children") and h.has("adults") and h.has("elderly") and h.has("overall"),
		"AgingSystem initialises group_happiness for all three age groups and overall")
	check.call(aging.children_happiness() >= 0 and aging.adults_happiness() >= 0 and aging.elderly_happiness() >= 0,
		"Accessors children_happiness, adults_happiness, elderly_happiness return non-negative values")
	check.call(aging.overall_happiness() >= 0 and aging.overall_happiness() <= 100,
		"overall_happiness returns score within 0..100")


static func _test_age_needs_lift_happiness(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(12, 32, 32)
	world.milestones.unlock_all()
	world.terrain.heights.fill(12.0)
	var mix: Dictionary = {"children": 1000, "adults": 2000, "elderly": 500}
	world.aging.register_building(1, 3500)
	world.aging.set_mix({"id": 1, "residents": 3500, "zone_cat": Zones.Category.RESIDENTIAL}, mix)

	# Unserved baseline in a large city
	world.civics.rating = 60.0
	var unserved_h: Dictionary = world.aging.calculate_group_happiness(world, mix)

	# Provide schools, parks, clinic, and leisure
	world.command_bus.place_road(Vector2i(2, 10), Vector2i(25, 10), "street")
	world.command_bus.place_service(Vector2i(3, 11), "elementary_school")
	world.command_bus.place_service(Vector2i(6, 11), "sports_field")
	world.command_bus.place_service(Vector2i(9, 11), "health_clinic")
	world.command_bus.place_service(Vector2i(12, 11), "park")
	world.command_bus.place_service(Vector2i(15, 11), "day_centre")
	world.civics.cover = {"education": 0.8, "health": 0.8, "park": 0.8}
	world.events.cheer = 10.0
	world.traffic.total_workers = 1600
	world.traffic.unemployed_workers = 0

	var served_h: Dictionary = world.aging.calculate_group_happiness(world, mix)
	check.call(int(served_h["children"]) > int(unserved_h["children"]),
		"Schools and sports fields raise child happiness (from %d to %d)" % [int(unserved_h["children"]), int(served_h["children"])])
	check.call(int(served_h["adults"]) > int(unserved_h["adults"]),
		"Jobs, leisure places, and cheer raise adult happiness (from %d to %d)" % [int(unserved_h["adults"]), int(served_h["adults"])])
	check.call(int(served_h["elderly"]) > int(unserved_h["elderly"]),
		"Clinics, quiet parks, and care places raise elderly happiness (from %d to %d)" % [int(unserved_h["elderly"]), int(served_h["elderly"])])
	check.call(int(served_h["overall"]) > int(unserved_h["overall"]),
		"Overall demographic happiness increases when all age group needs are served")


static func _test_birth_rate_and_family_growth(check: Callable) -> void:
	# Check newcomer family composition modulated by child happiness
	var aging: AgingSystem = AgingSystem.new()
	var happy_newcomers: Dictionary = aging.newcomers(100, 95.0)
	var sad_newcomers: Dictionary = aging.newcomers(100, 20.0)
	check.call(int(happy_newcomers["children"]) > int(sad_newcomers["children"]),
		"High child happiness attracts more families with children (%d vs %d children)" % [int(happy_newcomers["children"]), int(sad_newcomers["children"])])

	# Check birth rate modulation
	var world_happy: SimWorld = SimWorld.new(20, 24, 24)
	world_happy.aging.group_happiness = {"children": 95, "adults": 80, "elderly": 80, "overall": 85}
	world_happy.aging.register_building(1, 1000)
	world_happy.buildings[1] = {"id": 1, "zone_cat": Zones.Category.RESIDENTIAL, "residents": 1000, "abandoned": false}

	var world_sad: SimWorld = SimWorld.new(20, 24, 24)
	world_sad.aging.group_happiness = {"children": 15, "adults": 30, "elderly": 30, "overall": 25}
	world_sad.aging.register_building(1, 1000)
	world_sad.buildings[1] = {"id": 1, "zone_cat": Zones.Category.RESIDENTIAL, "residents": 1000, "abandoned": false}

	var happy_births: int = 0
	var sad_births: int = 0
	for m: int in range(12):
		world_happy.month_count = m
		world_sad.month_count = m
		happy_births += int(world_happy.aging.step_month(world_happy)["births"])
		sad_births += int(world_sad.aging.step_month(world_sad)["births"])

	check.call(happy_births > sad_births,
		"Child and family happiness lifts annual birth rate (%d happy births vs %d unhappy births)" % [happy_births, sad_births])


static func _test_elderly_longevity_and_mortality(check: Callable) -> void:
	var world_happy: SimWorld = SimWorld.new(30, 24, 24)
	world_happy.aging.group_happiness = {"children": 70, "adults": 70, "elderly": 95, "overall": 75}
	world_happy.aging.register_building(1, 1000)
	world_happy.aging.set_mix({"id": 1, "residents": 1000, "zone_cat": Zones.Category.RESIDENTIAL}, {"children": 100, "adults": 400, "elderly": 500})
	world_happy.buildings[1] = {"id": 1, "zone_cat": Zones.Category.RESIDENTIAL, "residents": 1000, "abandoned": false}

	var world_sad: SimWorld = SimWorld.new(30, 24, 24)
	world_sad.aging.group_happiness = {"children": 40, "adults": 40, "elderly": 20, "overall": 30}
	world_sad.aging.register_building(1, 1000)
	world_sad.aging.set_mix({"id": 1, "residents": 1000, "zone_cat": Zones.Category.RESIDENTIAL}, {"children": 100, "adults": 400, "elderly": 500})
	world_sad.buildings[1] = {"id": 1, "zone_cat": Zones.Category.RESIDENTIAL, "residents": 1000, "abandoned": false}

	var happy_deaths: int = 0
	var sad_deaths: int = 0
	for m: int in range(12):
		world_happy.month_count = m
		world_sad.month_count = m
		happy_deaths += int(world_happy.aging.step_month(world_happy)["deaths"])
		sad_deaths += int(world_sad.aging.step_month(world_sad)["deaths"])

	check.call(happy_deaths < sad_deaths,
		"Elderly happiness and care reduce mortality (%d happy deaths vs %d unhappy deaths)" % [happy_deaths, sad_deaths])


static func _test_residential_demand_scaling(check: Callable) -> void:
	var aging_happy: AgingSystem = AgingSystem.new()
	aging_happy.group_happiness = {"children": 90, "adults": 85, "elderly": 85, "overall": 87}
	var factor_happy: float = aging_happy.growth_demand_factor()

	var aging_sad: AgingSystem = AgingSystem.new()
	aging_sad.group_happiness = {"children": 25, "adults": 25, "elderly": 25, "overall": 25}
	var factor_sad: float = aging_sad.growth_demand_factor()

	check.call(factor_happy > 1.0, "High demographic happiness produces growth factor > 1.0 (got %.2f)" % factor_happy)
	check.call(factor_sad < 1.0, "Low demographic happiness produces growth factor < 1.0 (got %.2f)" % factor_sad)

	var world: SimWorld = SimWorld.new(40, 24, 24)
	world.demand_model.jobs_c = 500
	world.demand_model.jobs_i = 500
	world.aging.group_happiness = {"children": 90, "adults": 90, "elderly": 90, "overall": 90}
	world.demand_model.recompute(world.buildings, world.tuning)
	var high_demand: float = world.demand_model.raw_r

	world.aging.group_happiness = {"children": 20, "adults": 20, "elderly": 20, "overall": 20}
	world.demand_model.recompute(world.buildings, world.tuning)
	var low_demand: float = world.demand_model.raw_r

	check.call(high_demand > low_demand,
		"Residential demand scales directly with age-group happiness (high %.1f vs low %.1f)" % [high_demand, low_demand])


static func _test_building_inspection_and_problems(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(50, 32, 32)
	world.terrain.heights.fill(12.0)
	world.command_bus.place_road(Vector2i(5, 10), Vector2i(25, 10), "street")
	world.command_bus.zone_area(Rect2i(9, 11, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	var lot: Dictionary = world.lot_subdivider.get_lot_at(9, 11)
	var bid: int = world.spawn_building(int(lot["id"]), world.building_registry.get_def("res_l_t1_2x2"))
	world.aging.set_mix(world.buildings[bid], {"children": 10, "adults": 20, "elderly": 5})

	var insp: Dictionary = world.get_building_inspection(9, 11)
	check.call(insp.has("age_mix") and insp.has("age_happiness"),
		"Building inspection provides age_mix and age_happiness for residential buildings")
	var mix: Dictionary = insp["age_mix"] as Dictionary
	check.call(int(mix.get("children", 0)) == 10 and int(mix.get("adults", 0)) == 20,
		"Inspection reports exact building age cohort counts")

	# Test building inspection problems when services are severely lacking in a large city
	world.civics.rating = 25.0
	world.aging.register_building(2, 3000)
	var bh: Dictionary = world.aging.building_happiness(world, bid)
	check.call(bh.has("children") and bh.has("adults") and bh.has("elderly") and bh.has("overall"),
		"building_happiness returns individual cohort ratings and overall score")


static func _test_age_neglect_and_recovery(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(60, 32, 32)
	world.terrain.heights.fill(12.0)
	world.command_bus.place_road(Vector2i(5, 10), Vector2i(25, 10), "street")
	world.command_bus.zone_area(Rect2i(9, 11, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	var lot: Dictionary = world.lot_subdivider.get_lot_at(9, 11)
	var bid: int = world.spawn_building(int(lot["id"]), world.building_registry.get_def("res_l_t1_2x2"))
	var b: Dictionary = world.buildings[bid]

	# When city age happiness is collapsed (< 30), abandoned building recovery is stalled
	b["abandoned"] = true
	b["recovery_months"] = 1
	world.aging.group_happiness = {"children": 15, "adults": 15, "elderly": 15, "overall": 15}
	GrowthSystem.evaluate_month(world)
	check.call(bool(b["abandoned"]), "Unhappy age demographics stall abandoned home recovery")

	# When city age happiness is healthy (>= 30), abandoned home can recover
	world.aging.group_happiness = {"children": 70, "adults": 70, "elderly": 70, "overall": 70}
	b["recovery_months"] = 1
	world.demand_model.landmark_jobs = 100
	world.traffic.unemployed_workers = 0
	GrowthSystem.evaluate_month(world)
	check.call(not bool(b["abandoned"]), "Healthy demographic happiness allows abandoned home recovery")


static func _test_neighbourhood_age_happiness(check: Callable) -> void:
	var w: SimWorld = TestMapGrowth._town()
	var areas: Array[Dictionary] = Neighbourhoods.report(w)
	check.call(not areas.is_empty(), "Neighbourhood report generated for test town")
	if not areas.is_empty():
		var a: Dictionary = areas[0]
		check.call(a.has("age_happiness"), "Neighbourhood report includes age_happiness dictionary")
		var ah: Dictionary = a.get("age_happiness", {}) as Dictionary
		check.call(ah.has("children") and ah.has("adults") and ah.has("elderly"),
			"Neighbourhood age_happiness tracks children, adults, and elderly")


static func _test_city_history_stats(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(70, 24, 24)
	world.aging.group_happiness = {"children": 85, "adults": 80, "elderly": 75, "overall": 80}
	world.history.record(world)
	check.call(CityHistory.STATS.has("happiness_children"), "STATS contains happiness_children")
	check.call(CityHistory.STATS.has("happiness_adults"), "STATS contains happiness_adults")
	check.call(CityHistory.STATS.has("happiness_elderly"), "STATS contains happiness_elderly")
	var ch_series: PackedFloat32Array = world.history.get_last("happiness_children")
	check.call(ch_series.size() > 0 and ch_series[-1] == 85.0, "History recorded child happiness accurately")


static func _test_adviser_todo_age_alerts(check: Callable) -> void:
	var state_unhappy: Dictionary = {
		"population": 1500, "cash": 50000.0, "net_monthly": 1000.0,
		"happiness": 50.0, "child_happiness": 32.0, "elderly_happiness": 28.0
	}
	var res: Dictionary = AdviserTodo.pick_monthly_messages(state_unhappy)
	var has_child_alert: bool = false
	var has_elder_alert: bool = false
	for m_v: Variant in res["messages"]:
		var m: Dictionary = m_v as Dictionary
		if str(m.get("id", "")) == "unhappy_children":
			has_child_alert = true
		if str(m.get("id", "")) == "unhappy_elderly":
			has_elder_alert = true
	check.call(has_child_alert, "AdviserTodo surfaces unhappy_children when child happiness < 40")
	check.call(has_elder_alert, "AdviserTodo surfaces unhappy_elderly when elderly happiness < 40")

	var state_thriving: Dictionary = {
		"population": 1500, "cash": 50000.0, "net_monthly": 1000.0,
		"happiness": 85.0, "child_happiness": 88.0, "elderly_happiness": 84.0
	}
	var res_thriving: Dictionary = AdviserTodo.pick_monthly_messages(state_thriving)
	check.call(str(res_thriving["praise"]).contains("thriving"), "AdviserTodo offers thriving praise when all cohorts are happy")


static func _test_save_load_age_happiness(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(80, 24, 24)
	world.aging.group_happiness = {"children": 82, "adults": 79, "elderly": 76, "overall": 79}
	var saved: Dictionary = SaveLoad.save_to_dict(world)
	check.call(saved["runtime"].has("age_group_happiness"), "Saved runtime includes age_group_happiness")

	var loaded: SimWorld = SaveLoad.load_from_dict(saved)
	check.call(loaded.aging.group_happiness == world.aging.group_happiness,
		"Save and load round-trips age_group_happiness accurately")

	# Test backward compatibility with legacy save missing age_group_happiness
	var legacy: Dictionary = saved.duplicate(true)
	(legacy["runtime"] as Dictionary).erase("age_group_happiness")
	var legacy_loaded: SimWorld = SaveLoad.load_from_dict(legacy)
	check.call(legacy_loaded.aging.group_happiness.has("overall"),
		"Legacy saves without age_group_happiness load safely with valid default happiness")
