class_name TestStaff
extends RefCounted
## Staff of police, fire, health and school buildings: who is asked for, how they are filled, and what a shortage does.

const AT: Vector2i = Vector2i(10, 8)


static func run(check: Callable) -> void:
	_test_needed(check)
	_test_shortage(check)
	_test_commute(check)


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
