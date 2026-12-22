class_name TestSpecialisations
extends RefCounted
## What a city can be known for: the supply chains, levels, income, promotion and saving.


static func run(assert_fn: Callable) -> void:
	_test_nothing_from_nothing(assert_fn)
	_test_tourism(assert_fn)
	_test_food_chain(assert_fn)
	_test_technology_needs_schools_and_a_way_out(assert_fn)
	_test_promotion_and_pull(assert_fn)
	_test_save(assert_fn)


static func _city(linked: bool = true) -> SimWorld:
	var world: SimWorld = SimWorld.new(7, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	world.command_bus.place_road(Vector2i(0 if linked else 3, 20), Vector2i(60, 20), "street")
	world.neighbours.refresh_connections(world)
	return world


static func _test_nothing_from_nothing(assert_fn: Callable) -> void:
	var world: SimWorld = _city()
	assert_fn.call(world.specialisations.step_month(world) == 0, "An empty city earns nothing from specialities")
	for id: String in Specialisations.TRACKS:
		assert_fn.call(world.specialisations.level(id) == 0 and not world.specialisations.advice(world, id).is_empty(), "%s starts at level 0 and says what to do" % id)


static func _test_tourism(assert_fn: Callable) -> void:
	var far: SimWorld = _city(false)
	var near: SimWorld = _city(true)
	for world: SimWorld in [far, near] as Array[SimWorld]:
		world.command_bus.place_service(Vector2i(10, 16), "theme_park")
		world.specialisations.step_month(world)
	var with_road: float = float(near.specialisations.amounts["tourism"])
	assert_fn.call(with_road > float(far.specialisations.amounts["tourism"]), "A road out of the city brings more visitors")
	assert_fn.call(near.specialisations.level("tourism") >= 1 and near.specialisations.last_income > 0, "A theme park makes the city known for tourism (%d visitors)" % roundi(with_road))
	near.civics.avg_air = 60.0
	near.civics.avg_crime = 60.0
	near.specialisations.step_month(near)
	assert_fn.call(float(near.specialisations.amounts["tourism"]) < with_road, "Smoke and crime keep visitors away")


static func _test_food_chain(assert_fn: Callable) -> void:
	var world: SimWorld = _city()
	world.demand_model.jobs_by_kind["farming"] = 200
	world.demand_model.pop_total = 500
	var sp: Specialisations = world.specialisations
	sp.step_month(world)
	assert_fn.call(float(sp.chain["crops"]) > 0.0 and is_zero_approx(float(sp.incomes["food"])), "Crops alone earn nothing: nobody packs or sells them")
	world.command_bus.place_service(Vector2i(10, 17), "food_plant")
	sp.step_month(world)
	var local_only: float = float(sp.incomes["food"])
	assert_fn.call(local_only > 0.0 and float(sp.chain["packed"]) <= 160.0, "A food factory packs crops up to its size")
	world.command_bus.place_service(Vector2i(20, 16), "trade_depot")
	sp.step_month(world)
	assert_fn.call(float(sp.incomes["food"]) > local_only and float(sp.chain["food_out"]) > 0.0, "A trade depot sells the rest next door")
	assert_fn.call(float(sp.chain["food_local"]) + float(sp.chain["food_out"]) <= float(sp.chain["packed"]) + 0.01, "No more food is sold than was packed")


static func _test_technology_needs_schools_and_a_way_out(assert_fn: Callable) -> void:
	var world: SimWorld = _city()
	var sp: Specialisations = world.specialisations
	world.command_bus.place_service(Vector2i(10, 17), "chip_factory")
	world.command_bus.place_service(Vector2i(14, 17), "research_institute")
	world.demand_model.jobs_by_kind["high_tech"] = 100
	world.civics.education = 15.0
	sp.step_month(world)
	var simple: float = float(sp.chain["chips"])
	world.civics.education = 70.0
	sp.step_month(world)
	assert_fn.call(float(sp.chain["chips"]) > simple and simple > 0.0, "Better schools mean more machines")
	assert_fn.call(is_zero_approx(float(sp.incomes["high_tech"])), "Machines earn nothing until they are shipped")
	world.command_bus.place_service(Vector2i(20, 16), "trade_depot")
	sp.step_month(world)
	assert_fn.call(float(sp.incomes["high_tech"]) > 0.0 and sp.level("high_tech") >= 1, "A trade depot turns machines into money")


static func _test_promotion_and_pull(assert_fn: Callable) -> void:
	var world: SimWorld = _city()
	world.command_bus.place_service(Vector2i(10, 16), "theme_park")
	var sp: Specialisations = world.specialisations
	sp.step_month(world)
	var plain: float = float(sp.amounts["tourism"])
	assert_fn.call(world.command_bus.promote("tourism") and not world.command_bus.promote("nonsense"), "One known speciality can be promoted")
	var net: int = sp.step_month(world)
	assert_fn.call(is_equal_approx(float(sp.amounts["tourism"]), plain * 1.3), "Promotion brings 30% more visitors")
	assert_fn.call(net == sp.last_income - Specialisations.promote_cost(world.demand_model.pop_total), "Promotion is paid from the month's result")
	assert_fn.call(float(sp.pull().get("shops", 1.0)) > 1.0, "A city known for tourism draws shops")


static func _test_save(assert_fn: Callable) -> void:
	var world: SimWorld = _city()
	world.command_bus.place_service(Vector2i(10, 16), "theme_park")
	world.command_bus.promote("tourism")
	world.specialisations.step_month(world)
	var path: String = "user://test_special.city"
	SaveLoad.save_to_file(world, path)
	var loaded: SimWorld = SaveLoad.load_from_file(path)
	DirAccess.remove_absolute(path)
	assert_fn.call(loaded.specialisations.promoted == "tourism" and loaded.specialisations.level("tourism") == world.specialisations.level("tourism"), "Specialities come back with the saved city")
