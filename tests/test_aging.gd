class_name TestAging
extends RefCounted
## AgingSystem: people are born, grow up and grow old.

static func run(assert_fn: Callable) -> void:
	print("--- TestAging ---")
	var aging: AgingSystem = AgingSystem.new()

	# Split 100 residents into a balanced mix.
	var split: Dictionary = aging.split_residents(100)
	assert_fn.call(split.has("children") and split.has("adults") and split.has("elderly"), "Split has all three age groups")
	assert_fn.call(int(split["children"]) + int(split["adults"]) + int(split["elderly"]) == 100, "Split totals 100 residents")
	assert_fn.call(int(split["adults"]) > int(split["children"]), "More adults than children")
	assert_fn.call(int(split["adults"]) > int(split["elderly"]), "More adults than elderly")

	# Register a building and check its age groups.
	aging.register_building(1, 100)
	assert_fn.call(aging.adults(1) > 0, "Building 1 has adults")
	assert_fn.call(aging.children(1) > 0, "Building 1 has children")
	assert_fn.call(aging.elderly(1) >= 0, "Building 1 has elderly")
	assert_fn.call(aging.adults(1) + aging.children(1) + aging.elderly(1) == 100, "Building 1 totals 100")

	# Registering the same building twice keeps the original mix.
	var adults_before: int = aging.adults(1)
	aging.register_building(1, 200)
	assert_fn.call(aging.adults(1) == adults_before, "Re-registering keeps the original mix")

	# Remove a building.
	aging.remove_building(1)
	assert_fn.call(aging.adults(1) == 0, "Removed building has no adults")
	assert_fn.call(aging.children(1) == 0, "Removed building has no children")
	assert_fn.call(aging.elderly(1) == 0, "Removed building has no elderly")

	# Add newcomers.
	aging.register_building(2, 100)
	aging.add_newcomers(2, 50)
	assert_fn.call(aging.adults(2) + aging.children(2) + aging.elderly(2) == 150, "Newcomers added to building 2")
	assert_fn.call(aging.adults(2) > adults_before, "Most newcomers are adults")

	# Step month with a mock world that has all buildings.
	var mock: SimWorld = SimWorld.new(42, 24, 24)
	mock.buildings[1] = {}
	mock.buildings[2] = {}
	var result: Dictionary = aging.step_month(mock)
	assert_fn.call(result.has("births"), "Step month returns births")
	assert_fn.call(result.has("deaths"), "Step month returns deaths")
	# Total residents should be roughly preserved (births ≈ deaths in a stable city).
	var total_after: int = aging.total_residents()
	assert_fn.call(total_after > 0, "Total residents after step is positive")

	# Total adults accessor.
	assert_fn.call(aging.total_adults() >= 0, "Total adults is non-negative")
	assert_fn.call(aging.total_adults() <= total_after, "Total adults <= total residents")

	# 50-year stability: population should not collapse or explode over 600 months.
	var stable: AgingSystem = AgingSystem.new()
	stable.register_building(1, 1000)
	stable.register_building(2, 500)
	stable.register_building(3, 200)
	mock.buildings[3] = {}
	var total_before: int = stable.total_residents()
	var month: int = 0
	while month < 600:
		mock.month_count = month
		stable.step_month(mock)
		month += 1
	var population_after: int = stable.total_residents()
	# Population should stay within a reasonable band (not collapse to near zero, not explode).
	assert_fn.call(population_after > 50, "Population does not collapse after 50 years (got %d)" % population_after)
	assert_fn.call(population_after < 5000, "Population does not explode after 50 years (got %d)" % population_after)

	check_real_city(assert_fn)
	check_needs(assert_fn)
	check_declining_tower(assert_fn)


static func check_real_city(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.terrain.heights.fill(12.0)
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(25, 10), "street")
	world.command_bus.zone_area(Rect2i(9, 11, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	var lot: Dictionary = world.lot_subdivider.get_lot_at(9, 11)
	var bid: int = world.spawn_building(int(lot["id"]), world.building_registry.get_def("res_l_t1_2x2"))
	var original: Dictionary = world.aging.ages[bid].duplicate()
	world.demand_model.recompute(world.buildings, world.tuning)
	var snapshot: Dictionary = SaveLoad.save_to_dict(world)
	snapshot["version"] = 2
	snapshot["runtime"].erase("ages")
	snapshot["runtime"]["demand"]["aging"] = null
	var copy: SimWorld = SaveLoad.load_from_dict(snapshot)
	assert_fn.call(copy.aging.ages.get(bid) == original, "Loading an old save seeds the existing home's age mix")
	assert_fn.call(copy.demand_model.aging == copy.aging, "Old draft demand data keeps the live ageing system")
	assert_fn.call(copy.demand_model.pop_total == world.demand_model.pop_total, "Old saves retain their population")
	world.tick(world.ticks_per_month * 12)
	copy.tick(copy.ticks_per_month * 12)
	assert_fn.call(world.aging.ages == copy.aging.ages, "Ages follow the same city clock after reloading")

	for sliced: bool in [true, false]:
		copy = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
		copy.time_slice_monthly = sliced
		copy.tick(copy.ticks_per_month * 2)
		assert_fn.call(copy.aging.total_residents() == copy.demand_model.pop_total, "Cohorts match the published population on either clock")
		var reopened: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(copy))
		assert_fn.call(reopened.aging.ages == copy.aging.ages, "Current saves preserve exact cohorts")

	# Grow a larger home in place. Its original cohort stays and only the extra places take newcomers.
	world = SaveLoad.load_from_dict(snapshot)
	lot = world.lot_subdivider.get_lot_at(9, 11)
	var existing: Dictionary = world.buildings[bid]
	var previous: Dictionary = world.aging.ages[bid].duplicate()
	var larger: Dictionary = world.building_registry.get_def("res_l_t1_2x2").duplicate()
	larger["residents"] = int(existing["residents"]) + 10
	GrowthSystem._replace(world, int(lot["id"]), Zones.Category.RESIDENTIAL, larger, existing)
	bid = int(lot["building_id"])
	var arrivals: Dictionary = world.aging.newcomers(10)
	AgingSystem.add_mix(previous, arrivals)
	assert_fn.call(int(arrivals["adults"]) == 8 and int(arrivals["children"]) == 2, "New residents arrive as age groups")
	assert_fn.call(world.aging.ages[bid] == previous, "Replacing a home preserves its cohorts and adds newcomers")
	assert_fn.call(world.demand_model.pop_total == AgingSystem.headcount(previous), "Growth updates population without counting the old home twice")

	var headcount: int = AgingSystem.headcount(previous)
	world.aging.ages[bid] = {"children": headcount, "adults": 0, "elderly": 0}
	world.demand_model.recompute(world.buildings, world.tuning)
	world.traffic.step(world)
	var young_demand: float = world.demand_model.raw_r
	assert_fn.call(world.traffic.total_workers == 0 and world.demand_model.worker_total == 0, "Children do not fill jobs")
	world.aging.ages[bid] = {"children": 0, "adults": headcount, "elderly": 0}
	world.demand_model.recompute(world.buildings, world.tuning)
	world.traffic.step(world)
	assert_fn.call(world.traffic.total_workers == world.demand_model.worker_total and world.traffic.total_workers > 0, "Demand and traffic use the same adult workforce")
	assert_fn.call(world.demand_model.raw_r < young_demand, "At the same population, more adults fill more of the demand for workers")
	var areas: Array[Dictionary] = Neighbourhoods.report(world)
	assert_fn.call(not areas.is_empty() and areas[0]["ages"]["adults"] == headcount, "The neighbourhood report includes its own cohorts")
	var home: Dictionary = world.buildings[bid]
	home["resident_capacity"] = headcount + 2
	home["unemployed_ratio"] = 0.0
	world.traffic.unemployed_workers = 0
	world.demand_model.landmark_jobs = 100
	world.desirability_r_layer.set_value(9, 11, 100.0)
	GrowthSystem.evaluate_month(world)
	assert_fn.call(int(home["residents"]) == headcount + 2, "Demand and available jobs fill vacancies in existing homes")
	world.aging.vacate(home)
	assert_fn.call(world.aging.total_residents() == 0 and int(world.buildings[bid]["residents"]) == 0, "Moving out removes all cohorts from the home")


static func check_needs(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(9, 32, 32)
	world.milestones.unlock_all()
	world.terrain.heights.fill(12.0)
	var mix: Dictionary = {"children": 1000, "adults": 1900, "elderly": 100}
	var baseline: Dictionary = world.aging.needs(world, mix, world.aging.care_coverage(world, mix))
	world.command_bus.place_road(Vector2i(1, 10), Vector2i(25, 10), "street")
	assert_fn.call(world.command_bus.place_service(Vector2i(2, 11), "elementary_school"), "School can be built through CommandBus")
	assert_fn.call(world.command_bus.place_service(Vector2i(5, 11), "sports_field"), "Sports field can be built through CommandBus")
	assert_fn.call(world.command_bus.place_service(Vector2i(9, 11), "health_clinic"), "Clinic can be built through CommandBus")
	assert_fn.call(world.command_bus.place_service(Vector2i(12, 11), "park"), "Park can be built through CommandBus")
	assert_fn.call(world.command_bus.place_service(Vector2i(15, 11), "day_centre"), "Day Centre can be built through CommandBus")
	world.civics.cover = {"education": 0.5, "park": 0.5, "health": 0.5}
	world.events.cheer = 5.0
	var care: float = world.aging.care_coverage(world, mix)
	var helped: Dictionary = world.aging.needs(world, mix, care)
	for group: String in AgingSystem.GROUPS:
		assert_fn.call(world.aging.happiness(60.0, helped[group]) > world.aging.happiness(60.0, baseline[group]),
			"Meeting age-specific needs improves %s happiness" % group)
	assert_fn.call(care > 0.0 and care < 1.0, "Care coverage uses actual elderly residents and available places")
	var hamlet: Dictionary = world.aging.needs(world, {"children": 20, "adults": 35, "elderly": 5}, 0.0)
	assert_fn.call(hamlet["children"] == 0.0 and hamlet["adults"] == 0.0 and hamlet["elderly"] == 0.0, "Small towns incur no age-specific penalties")


static func check_declining_tower(check: Callable) -> void:
	var world := SimWorld.new(42, 32, 32)
	world.terrain.heights.fill(12.0)
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(25, 10), "street")
	world.command_bus.zone_area(Rect2i(9, 11, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	var lot: Dictionary = world.lot_subdivider.get_lot_at(9, 11)
	var bid: int = world.spawn_building(int(lot["id"]), world.building_registry.get_def("res_l_t1_2x2"))
	var home: Dictionary = world.buildings[bid]
	home["density"] = 3
	home["tier"] = 1
	home["resident_capacity"] = 100
	home["has_power"] = true
	home["has_water"] = true
	home.erase("tower_grace")
	world.aging.set_mix(home, {"children": 20, "adults": 60, "elderly": 20})
	world.demand_model.force_high = true
	world.demand_model.raw_r = 100.0
	world.demand_model.landmark_jobs = 1000
	world.desirability_r_layer.fill(100.0)
	var growth_cfg: Dictionary = world.tuning["growth"]
	growth_cfg["density_needs_transport"] = true
	var cuts: Dictionary = world.tuning.get("desirability", {})
	GrowthSystem._evaluate_existing_buildings(world, cuts, 12, 2, 6, [bid], 0, 1)
	check.call(bool(home.get("declining", false)) and int(home["residents"]) == 75, "Declining tower loses residents without refilling its vacancies")
	check.call(world.aging.total_residents() == 75 and world.aging.adults(bid) == 45, "Departures reduce the actual age cohorts proportionally")
	GrowthSystem._evaluate_existing_buildings(world, cuts, 12, 2, 6, [bid], 0, 1)
	check.call(int(home["residents"]) == 57 and world.aging.total_residents() == 57, "Repeated decline does not create phantom residents")
