class_name TestStaff
extends RefCounted
## Staff of public and utility buildings: who is asked for, how they are filled, and what a shortage does.

const AT: Vector2i = Vector2i(10, 8)


static func run(check: Callable) -> void:
	_test_needed(check)
	_test_shortage(check)
	_test_commute(check)
	_test_other_buildings(check)


static func _city() -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 10000000
	world.command_bus.place_road(Vector2i(2, 10), Vector2i(40, 10), "road")
	world.command_bus.place_service(AT, "police_station")
	return world


static func _test_needed(check: Callable) -> void:
	var world: SimWorld = _city()
	var b: Dictionary = Extensions.building_at(world, AT)
	check.call(ServicesSystem.staff_needed(b, 999) == 0, "Staff: under 1,000 people volunteers do it")
	check.call(ServicesSystem.staff_needed(b, 1000) == 15, "Staff: 600 places need 15 workers")
	for n: int in range(30):
		world.command_bus.extend(AT, "police_level")
	check.call(ServicesSystem.staff_needed(b, 2000) == 50, "Staff: nobody is hired for places no one can use")
	check.call(world.services.staff_jobs(2000) == 50, "Staff: the city's staff jobs")


static func _test_shortage(check: Callable) -> void:
	var world: SimWorld = _city()
	var b: Dictionary = Extensions.building_at(world, AT)
	world.services.recompute(world)
	var far: Vector2i = AT + Vector2i(22, 0)
	check.call(world.coverage_police_layer.get_value(far.x, far.y) > 0.0, "Staff: a full station reaches 22 tiles")
	var sid: int = int(b["id"])
	world.services.set_staffing({sid: 0.0})
	check.call(is_equal_approx(ServicesSystem.strength(b), 0.4) and world.services.dirty, "Staff: empty is 40% strength")
	world.services.recompute(world)
	check.call(world.coverage_police_layer.get_value(far.x, far.y) == 0.0, "Staff: and it no longer reaches there")
	var back: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	check.call(is_equal_approx(ServicesSystem.strength(Extensions.building_at(back, AT)), 0.4), "Staff: the shortage is saved")
	world.services.set_staffing({})
	check.call(ServicesSystem.strength(b) == 1.0 and not b.has("staffed"), "Staff: a building not counted is fully staffed, as in old saves")


static func _test_commute(check: Callable) -> void:
	var world: SimWorld = _city()
	var b: Dictionary = Extensions.building_at(world, AT)
	# A second station on a road of its own, which no home can reach.
	var cut: Vector2i = Vector2i(30, 38)
	world.command_bus.place_road(Vector2i(28, 40), Vector2i(40, 40), "road")
	world.command_bus.place_service(cut, "police_station")
	world.command_bus.zone_area(Rect2i(30, 8, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	var home: int = world.spawn_building(int(world.lot_subdivider.get_lot_at(30, 8)["id"]), world.building_registry.get_def("res_l_t1_2x2"), false)
	world.aging.set_mix(world.buildings[home], world.aging.split_residents(200))
	world.demand_model.pop_total = 5000
	world.traffic.step(world)
	var share: float = float(b.get("staffed", 1.0))
	check.call(share == 1.0, "Staff: people nearby fill the posts (%d%%)" % roundi(share * 100.0))
	var lonely: Dictionary = Extensions.building_at(world, cut)
	check.call(float(lonely.get("staffed", 1.0)) == 0.0, "Staff: nobody can get to the cut-off station")


static func _test_other_buildings(check: Callable) -> void:
	var world: SimWorld = _city()
	check.call(world.utilities.place_utility(Vector2i(20, 8), "coal_plant", world) >= 0, "Staff: a power plant is built")
	check.call(world.command_bus.place_service(Vector2i(24, 7), "recycling_center"), "Staff: a recycling centre is built")
	var cemetery: Vector2i = Vector2i(34, 7)
	check.call(world.command_bus.place_service(cemetery, "cemetery"), "Staff: a cemetery is built")
	var plant: Dictionary = world.utilities.utility_buildings.values()[0] as Dictionary
	var recycling: Dictionary = Extensions.building_at(world, Vector2i(24, 7))
	var graves: Dictionary = Extensions.building_at(world, cemetery)
	check.call(ServicesSystem.staff_needed(plant, 5000) == 30 and ServicesSystem.staff_needed(recycling, 5000) == 15 \
			and ServicesSystem.staff_needed(graves, 5000) == 4 and ServicesSystem.staff_needed(plant, 999) == 0, "Staff: utilities, rubbish and burial ask for workers")
	check.call(world.services.staff_jobs(5000, world.utilities.utility_buildings) == 15 + 30 + 15 + 4, "Staff: their posts are city jobs")
	var output: int = world.utilities.plant_output(plant, world)
	var rubbish: float = world.services.sum_bonus("garbage")
	ServicesSystem.apply_staffing(world.utilities.utility_buildings, {int(plant["id"]): 0.0})
	world.services.set_staffing({int(recycling["id"]): 0.0, int(graves["id"]): 0.0})
	check.call(absi(world.utilities.plant_output(plant, world) - roundi(float(output) * 0.75)) <= 1, "Staff: an empty power plant still makes three quarters")
	check.call(is_equal_approx(world.services.sum_bonus("garbage"), rubbish * 0.4), "Staff: an empty recycling centre takes away less")
	world.services.collect_deaths(10, 5000)
	check.call(int(graves.get("buried", 0)) == 4 and world.services.burial_shortage, "Staff: an empty cemetery buries fewer")
	var gaps: ServiceGaps = ServiceGaps.new()
	world.command_bus.zone_area(Rect2i(34, 11, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	world.spawn_building(int(world.lot_subdivider.get_lot_at(34, 11)["id"]), world.building_registry.get_def("res_l_t1_2x2"), false)
	world.services.remove_rect(Rect2i(AT, Vector2i(2, 2)))
	world.services.recompute(world)
	gaps.prepare(world, "health")
	check.call(gaps.reason_at(world, 34, 11) == ServiceGaps.Reason.TOO_FAR, "Staff: a cemetery is not a full hospital in the health view")

	# The month's commute fills a utility's posts too.
	world.demand_model.pop_total = 5000
	world.traffic.step(world)
	check.call(float(plant.get("staffed", 1.0)) == 0.0, "Staff: a plant nobody travels to is empty (%.1f)" % float(plant.get("staffed", 1.0)))

	# Mines and mills need people too.
	check.call(ServicesSystem.STAFF_POSTS.has("coal_mine") and ServicesSystem.STAFF_POSTS.has("steel_mill"), "Staff: mines and mills ask for workers")
	var mine: Dictionary = {"def_id": "coal_mine", "kind": "extractor", "staffed": 0.0}
	check.call(ServicesSystem.staff_needed(mine, 5000) == 20 and is_equal_approx(ServicesSystem.strength(mine), 0.75), "Staff: an empty mine digs three quarters")

	# A few very high levels are worked out over more days, and still all get done.
	var big: SimWorld = SimWorld.new(42, 256, 256)
	big.milestones.unlock_all()
	big.terrain.heights.fill(2.0)
	big.funds = 100000000
	big.command_bus.place_road(Vector2i(2, 10), Vector2i(250, 10), "street")
	for n: int in range(4):
		var at: Vector2i = Vector2i(20 + 60 * n, 8)
		big.command_bus.place_service(at, "police_station")
		(Extensions.building_at(big, at))["radius_tiles"] = 240
	big.services.dirty = true
	big.services.begin_recompute_if_dirty(big)
	var days: int = 0
	while big.services.is_recomputing() and days < 50:
		big.services.step_recompute(big)
		days += 1
	check.call(days > 4 and days < 50 and big.coverage_police_layer.get_value(200, 9) > 0.0, "Staff: four huge stations are spread over more days (%d)" % days)
	var spread: PackedFloat32Array = big.coverage_police_layer.raw_floats().duplicate()
	big.services.recompute(big)
	check.call(big.coverage_police_layer.raw_floats() == spread, "Staff: and give the same cover as all at once")
