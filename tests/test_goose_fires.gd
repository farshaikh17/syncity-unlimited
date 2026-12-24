class_name TestGooseFires
extends RefCounted
## Tests for sim/fires.gd: ignite, step_day, engines.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)

	# engines() with no fire services returns 0.
	assert_fn.call(world.fires.engines(world) == 0, "Fires: engines() is 0 with no fire stations")

	# Place a fire station: 2 engines.
	world.command_bus.place_service(Vector2i(2, 3), "fire_station")
	assert_fn.call(world.fires.engines(world) == 2, "Fires: engines() is 2 with one fire station")

	# Place a fire HQ: 5 more engines, total 7.
	world.command_bus.place_service(Vector2i(8, 3), "fire_hq")
	assert_fn.call(world.fires.engines(world) == 7, "Fires: engines() is 7 with station + HQ")

	# ignite() refuses a building that does not exist.
	assert_fn.call(not world.fires.ignite(world, -1), "Fires: ignite() refuses a missing building")

	# Set up a city with a building to ignite.
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(2, 5), Vector2i(20, 5), "street")
	world.command_bus.zone_area(Rect2i(6, 6, 6, 2), Zones.Type.RESIDENTIAL_LOW)
	var def: Dictionary = world.building_registry.get_def("res_l_t1_1x1")
	var bid: int = -1
	for x: int in range(6, 12):
		var lot: Dictionary = world.lot_subdivider.get_lot_at(x, 6)
		if not lot.is_empty():
			bid = world.spawn_building(int(lot["id"]), def, false)
			break
	assert_fn.call(bid >= 0, "Fires: spawned a building on a zoned lot")

	# ignite() starts a fire on a valid building.
	assert_fn.call(world.fires.ignite(world, bid), "Fires: ignite() starts a fire on the building")

	# ignite() refuses an already-burning building.
	assert_fn.call(not world.fires.ignite(world, bid), "Fires: ignite() refuses an already-burning building")

	# step_day() on a quiet world adds no fires.
	var fires_before: int = world.fires.fires_total
	world.fires.step_day(world)
	assert_fn.call(world.fires.fires_total == fires_before, "Fires: step_day() on a quiet world adds no fires")

	# fires_total increased after the ignite.
	assert_fn.call(world.fires.fires_total == fires_before + 1, "Fires: fires_total counts the ignited building")
