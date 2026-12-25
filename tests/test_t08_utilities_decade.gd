extends RefCounted
## V3-881 T08: follow utilities and civic services across 120 months of actual simulation.


static func run(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(44, 48, 48)
	world.terrain.heights.fill(12.0)
	world.milestones.enforce_unlocks = false
	world.cheats.set_flag(world, "unlimited_money", true)
	world.cheats.set_flag(world, "high_demand", true)
	var bus: CommandBus = world.command_bus
	var home: Vector2i = Vector2i(20, 21)
	var turbine: Vector2i = Vector2i(7, 19)
	var tower: Vector2i = Vector2i(12, 19)
	var clinic: Vector2i = Vector2i(21, 18)
	var school: Vector2i = Vector2i(29, 18)
	bus.place_road(Vector2i(4, 20), Vector2i(43, 20), "road")
	bus.zone_area(Rect2i(home, Vector2i(8, 2)), Zones.Type.RESIDENTIAL_LOW)
	bus.zone_area(Rect2i(34, 18, 8, 2), Zones.Type.COMMERCIAL_LOW)
	check.call(bus.place_service(turbine, "wind_turbine") and bus.place_service(tower, "water_tower"),
		"T08: the town builds independent power and water sources")
	check.call(bus.place_service(clinic, "health_clinic") and bus.place_service(school, "elementary_school"),
		"T08: a clinic and school open near the homes")
	var year: int = world.ticks_per_month * 12
	world.tick(2 * year)
	check.call(world.demand_model.pop_total > 0 and world.lot_has_power(home) and world.lot_has_water(home),
		"T08 year 2: occupied homes receive both utilities")
	var health: float = world.coverage_health_layer.get_value(home.x, home.y)
	var education: float = world.coverage_education_layer.get_value(home.x, home.y)
	check.call(health > 0.0 and education > 0.0, "T08 year 2: the same homes receive clinic and school coverage")

	check.call(bus.bulldoze(Rect2i(tower, Vector2i.ONE)), "T08 year 2: the water tower is removed")
	world.tick(year)
	check.call(not world.lot_has_water(home) and world.lot_has_power(home), "T08 year 3: removing water leaves power in service")
	check.call(bus.place_service(tower, "water_tower"), "T08 year 3: a replacement tower is connected")
	world.tick(2 * year)
	check.call(world.lot_has_water(home) and world.lot_has_power(home), "T08 year 5: water is restored")

	world = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	bus = world.command_bus
	check.call(world.lot_has_water(home) and world.lot_has_power(home)
		and world.coverage_health_layer.get_value(home.x, home.y) > 0.0, "T08 year 5: the networks and clinic survive a reload")
	check.call(bus.bulldoze(Rect2i(turbine, Vector2i.ONE)), "T08 year 5: the power source is removed")
	world.tick(year)
	check.call(not world.lot_has_power(home), "T08 year 6: no power is delivered without a source")
	check.call(bus.place_service(turbine, "wind_turbine"), "T08 year 6: a new turbine connects to the town")
	world.tick(year)
	check.call(world.lot_has_power(home) and world.lot_has_water(home), "T08 year 7: the town regains both utilities")

	check.call(bus.bulldoze(Rect2i(clinic, Vector2i.ONE)), "T08 year 7: the clinic is removed")
	world.tick(year)
	check.call(is_zero_approx(world.coverage_health_layer.get_value(home.x, home.y))
		and world.coverage_education_layer.get_value(home.x, home.y) > 0.0,
		"T08 year 8: clinic coverage disappears while school coverage remains")
	check.call(bus.place_service(clinic, "health_clinic"), "T08 year 8: the clinic reopens")
	world.tick(2 * year)
	check.call(world.month_count == 120 and world.demand_model.pop_total > 0, "T08: the town has residents at the end of 120 game months")
	check.call(world.lot_has_power(home) and world.lot_has_water(home)
		and world.coverage_health_layer.get_value(home.x, home.y) > 0.0
		and world.coverage_education_layer.get_value(home.x, home.y) > 0.0,
		"T08 year 10: restored facilities still provide power, water, health and education")
