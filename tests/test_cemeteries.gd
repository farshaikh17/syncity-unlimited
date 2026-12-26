class_name TestCemeteries
extends RefCounted


static func run(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(9, 32, 32)
	world.funds = 100000
	world.terrain.heights.fill(12.0)
	world.milestones.unlock_all()
	world.services.collect_deaths(30, 999)
	check.call(not world.services.burial_shortage, "Small towns are exempt")
	world.services.collect_deaths(30, 3000)
	check.call(world.services.burial_shortage, "A large city with deaths and no facilities needs burial places")
	var cemetery: Vector2i = Vector2i(10, 10)
	check.call(world.command_bus.place_service(cemetery, "cemetery"), "A cemetery can be built")
	world.services.collect_deaths(815, 3000)
	check.call(world.services.burial_shortage and int(Extensions.building_at(world, cemetery).get("buried", 0)) == 800,
		"The site fills at its own burial limit and reports the shortage")
	var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	check.call(int(Extensions.building_at(loaded, cemetery).get("buried", 0)) == 800, "The filled graves are saved")
	check.call(loaded.command_bus.place_service(Vector2i(16, 10), "crematorium"), "A crematorium can be built")
	for month: int in range(3):
		loaded.services.collect_deaths(900, 3000)
		check.call(not loaded.services.burial_shortage, "Cremation capacity renews each month")

	var second: Vector2i = Vector2i(21, 10)
	check.call(loaded.command_bus.place_service(second, "cemetery"), "A second cemetery adds a separate burial site")
	loaded.services.collect_deaths(1201, 3000)
	check.call(int(Extensions.building_at(loaded, second).get("buried", 0)) == 1,
		"Cemeteries receive only the deaths above monthly cremation capacity")
	loaded.services.collect_deaths(800, 3000)
	check.call(int(Extensions.building_at(loaded, second).get("buried", 0)) == 1 and not loaded.services.burial_shortage,
		"Cremation capacity renews without using the cemetery's remaining graves")


	_check_nearby_land_value(check)

	for sliced: bool in [false, true]:
		_check_monthly_burials(check, sliced)


static func _check_monthly_burials(check: Callable, sliced: bool) -> void:
	var world: SimWorld = SimWorld.new(72, 32, 32)
	world.terrain.heights.fill(12.0)
	world.funds = 100000
	world.milestones.unlock_all()
	world.cheats.set_flag(world, "unlimited_power", true)
	world.cheats.set_flag(world, "unlimited_water", true)
	world.time_slice_monthly = sliced
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(28, 10), "road")
	var cemetery: Vector2i = Vector2i(6, 11)
	world.command_bus.place_service(cemetery, "cemetery")
	world.command_bus.zone_area(Rect2i(15, 11, 3, 3), Zones.Type.RESIDENTIAL_HIGH)
	var lot: Dictionary = world.lot_subdivider.get_lot_at(15, 11)
	var home: Dictionary = world.building_registry.get_def("res_h_t1_2x2").duplicate()
	home["residents"] = 1500
	var bid: int = world.spawn_building(int(lot["id"]), home)
	world.aging.set_mix(world.buildings[bid], {"children": 200, "adults": 1000, "elderly": 300})
	var days: int = world.ticks_per_month
	if sliced:
		world.tick(15)
		var deaths: int = world.aging.deaths_last
		world = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
		check.call(deaths > 0 and world.aging.deaths_last == deaths
			and int(Extensions.building_at(world, cemetery).get("buried", 0)) == 0,
			"Reloading after ageing preserves the deaths still awaiting burial")
		days -= 15
	world.tick(days)
	var buried: int = int(Extensions.building_at(world, cemetery).get("buried", 0))
	check.call(world.month_count == 1 and buried > 0 and buried == world.aging.deaths_last,
		"The %s clock allocates exactly one month's deaths to the cemetery" % ("sliced" if sliced else "whole-month"))


static func _check_nearby_land_value(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(73, 32, 32)
	world.terrain.heights.fill(12.0)
	world.funds = 100000
	world.milestones.unlock_all()
	var near_tile: Vector2i = Vector2i(13, 11)
	var far_tile: Vector2i = Vector2i(20, 11)
	LandValueSystem.step_base_rows(world, 0, world.height)
	var prior: float = world.land_value_layer.get_value(near_tile.x, near_tile.y)
	var distant: float = world.land_value_layer.get_value(far_tile.x, far_tile.y)
	world.command_bus.place_road(Vector2i(4, 9), Vector2i(26, 9), "street")
	world.command_bus.place_service(Vector2i(10, 10), "cemetery")
	world.services.recompute(world)
	LandValueSystem.step_base_rows(world, 0, world.height)
	var changed: float = world.land_value_layer.get_value(near_tile.x, near_tile.y)
	check.call(changed < prior and is_equal_approx(world.land_value_layer.get_value(far_tile.x, far_tile.y), distant),
		"The cemetery lowers nearby land value and leaves the distant plot alone")
	check.call(is_zero_approx(world.coverage_health_layer.get_value(near_tile.x, near_tile.y)) and world.park_tiles.is_empty(),
		"Cemetery grounds provide neither clinic coverage nor recreational park benefits")
	world.services.dirty = true
	world.services.begin_recompute_if_dirty(world)
	while world.services.is_recomputing():
		world.services.step_recompute(world)
	LandValueSystem.step_base_rows(world, 0, world.height)
	check.call(is_equal_approx(world.land_value_layer.get_value(near_tile.x, near_tile.y), changed),
		"Sliced service recomputation keeps the same cemetery effect")
