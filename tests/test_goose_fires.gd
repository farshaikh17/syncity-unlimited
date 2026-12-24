class_name TestGooseFires
extends RefCounted
## Tests for sim/fires.gd: ignite, step_day, engines.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)

	# engines() with no fire services returns 0.
	assert_fn.call(world.fires.engines(world) == 0, "Fires: engines() is 0 with no fire stations")

	# Unlock services, place a road, then a fire station beside the road: 2 engines.
	world.milestones.unlock_all()
	world.command_bus.place_road(Vector2i(2, 5), Vector2i(20, 5), "street")
	world.command_bus.place_service(Vector2i(4, 6), "fire_station")
	world.services.recompute(world)
	assert_fn.call(world.fires.engines(world) == 2, "Fires: engines() is 2 with one fire station")

	# Place a fire HQ beside the road: 5 more engines, total 7.
	world.command_bus.place_service(Vector2i(12, 6), "fire_hq")
	world.services.recompute(world)
	assert_fn.call(world.fires.engines(world) == 7, "Fires: engines() is 7 with station + HQ")

	# ignite() refuses a building that does not exist.
	assert_fn.call(not world.fires.ignite(world, -1), "Fires: ignite() refuses a missing building")

	# Set up a city with a building to ignite.
	world.terrain.heights.fill(2.0)
	var lot_id: int = world.lot_subdivider.lots.size() + 1
	world.lot_subdivider.lots[lot_id] = {
		"id": lot_id,
		"origin": Vector2i(8, 6),
		"size": Vector2i(1, 1),
		"zone_type": Zones.Type.RESIDENTIAL_LOW,
		"road_tile": Vector2i(8, 5),
		"facing": Vector2i(0, 1),
		"building_id": -1,
	}
	var def: Dictionary = world.building_registry.get_def("res_l_t1_1x1")
	var bid: int = world.spawn_building(lot_id, def, false)
	assert_fn.call(bid >= 0, "Fires: spawned a building on a zoned lot")

	# Refresh coverage so the fire crew can reach the building.
	world.services.recompute(world)

	# ignite() starts a fire on a valid building.
	assert_fn.call(world.fires.ignite(world, bid), "Fires: ignite() starts a fire on the building")

	# ignite() refuses an already-burning building.
	assert_fn.call(not world.fires.ignite(world, bid), "Fires: ignite() refuses an already-burning building")

	# fires_total increased after the ignite.
	assert_fn.call(world.fires.fires_total == 1, "Fires: fires_total counts the ignited building")

	# step_day() on a quiet world adds no new fires below the building minimum.
	var fires_before: int = world.fires.fires_total
	world.fires.step_day(world)
	assert_fn.call(world.fires.fires_total == fires_before, "Fires: step_day() on a quiet world adds no fires")

	# With a fire station covering the building, the crew saves it: saved_total == 1, lost_total == 0, building still exists.
	while world.fires.burning.has(bid):
		world.fires.step_day(world)
	assert_fn.call(world.fires.saved_total == 1 and world.fires.lost_total == 0 and world.buildings.has(bid), "Fires: crew saves the building (saved %d, lost %d, exists %s)" % [world.fires.saved_total, world.fires.lost_total, world.buildings.has(bid)])

	# A second world with no fire station: the fire burns out, lost_total == 1, building gone.
	var world2: SimWorld = SimWorld.new(99, 32, 32)
	world2.milestones.unlock_all()
	world2.terrain.heights.fill(2.0)
	world2.command_bus.place_road(Vector2i(2, 5), Vector2i(20, 5), "street")
	var lot_id2: int = world2.lot_subdivider.lots.size() + 1
	world2.lot_subdivider.lots[lot_id2] = {
		"id": lot_id2,
		"origin": Vector2i(8, 6),
		"size": Vector2i(1, 1),
		"zone_type": Zones.Type.RESIDENTIAL_LOW,
		"road_tile": Vector2i(8, 5),
		"facing": Vector2i(0, 1),
		"building_id": -1,
	}
	var def2: Dictionary = world2.building_registry.get_def("res_l_t1_1x1")
	var bid2: int = world2.spawn_building(lot_id2, def2, false)
	assert_fn.call(bid2 >= 0, "Fires: spawned a building on a zoned lot in world 2")
	world2.services.recompute(world2)
	assert_fn.call(world2.fires.ignite(world2, bid2), "Fires: ignite() starts a fire on the building in world 2")
	while world2.fires.burning.has(bid2):
		world2.fires.step_day(world2)
	assert_fn.call(world2.fires.lost_total == 1 and not world2.buildings.has(bid2), "Fires: no station means the building burns out (lost %d, exists %s)" % [world2.fires.lost_total, world2.buildings.has(bid2)])
