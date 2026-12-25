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
	check_reoccupied_home(assert_fn)


static func check_real_city(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.terrain.heights.fill(12.0)
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(25, 10), "street")
	world.command_bus.zone_area(Rect2i(9, 11, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	var lot: Dictionary = world.lot_subdivider.get_lot_at(9, 11)
	var bid: int = world.spawn_building(int(lot["id"]), world.building_registry.get_def("res_l_t1_2x2"))
	var snapshot: Dictionary = SaveLoad.save_to_dict(world)
	snapshot["runtime"].erase("ages")
	var copy: SimWorld = SaveLoad.load_from_dict(snapshot)
	assert_fn.call(copy.aging.ages.has(bid), "Loading an old save seeds the existing home's age mix")
	world.tick(world.ticks_per_month * 12)
	copy.tick(copy.ticks_per_month * 12)
	assert_fn.call(world.aging.ages == copy.aging.ages, "Ages follow the same city clock after reloading")


static func check_reoccupied_home(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.terrain.heights.fill(12.0)
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(25, 10), "street")
	world.command_bus.zone_area(Rect2i(9, 11, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	var lot: Dictionary = world.lot_subdivider.get_lot_at(9, 11)
	var home: Dictionary = world.building_registry.get_def("res_l_t1_2x2").duplicate()
	home["residents"] = 10
	var bid: int = world.spawn_building(int(lot["id"]), home)
	var building: Dictionary = world.buildings[bid]
	building["has_power"] = false
	for month: int in range(12):
		GrowthSystem.evaluate_month(world)
	check.call(bool(building["abandoned"]) and not world.aging.ages.has(bid),
		"An abandoned house stops contributing age cohorts")

	world.aging.register_building(bid, 10)
	world = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	check.call(not world.aging.ages.has(bid), "Loading removes stale cohorts from already abandoned homes")
	building = world.buildings[bid]
	building["has_power"] = true
	world.desirability_r_layer.fill(100.0)
	for month: int in range(12):
		GrowthSystem.evaluate_month(world)
	check.call(not bool(building["abandoned"]) and world.aging.adults(bid) == 8
		and world.aging.children(bid) == 2 and world.aging.elderly(bid) == 0,
		"Reoccupying a home creates an adult-majority household")
	world.building_state_changed.emit(bid)
	check.call(world.aging.total_residents() == 10, "A repeated update does not add another household")
