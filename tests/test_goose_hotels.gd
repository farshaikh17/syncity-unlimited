extends RefCounted


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(24, 64, 64)
	world.terrain.heights.fill(3.0)
	world.milestones.enforce_unlocks = false
	world.funds = 100000
	var bus: CommandBus = world.command_bus
	bus.place_road(Vector2i(5, 20), Vector2i(55, 20), "road")
	bus.place_service(Vector2i(16, 19), "statue")
	bus.zone_area(Rect2i(22, 18, 8, 2), Zones.Type.COMMERCIAL_LOW)
	var spec: Specialisations = world.specialisations
	var first: Dictionary = world.lot_subdivider.get_lot_at(22, 18)
	var second: Dictionary = world.lot_subdivider.get_lot_at(26, 18)
	assert_fn.call(Hotels.near_sight(world, Vector2i(32, 19)), "A landmark is reachable exactly sixteen tiles from its edge")
	assert_fn.call(not Hotels.near_sight(world, Vector2i(33, 19)), "A site seventeen tiles from the only landmark is outside hotel demand")
	world.utilities.growth_room["power"] = 100
	spec.amounts["tourism"] = 49.0
	assert_fn.call(not Hotels.try_open(world, first, 1, {}, 8), "Fewer than 30 potential guests do not add a hotel")
	spec.amounts["tourism"] = 50.0
	assert_fn.call(not Hotels.try_open(world, first, 1, {}, 0), "Demand cannot open a hotel ahead of its permitted growth stage")
	assert_fn.call(Hotels.try_open(world, first, 1, {}, 8), "At 30 potential guests a supplied lot can open a guest house")
	var built_id: int = int(first["building_id"])
	assert_fn.call(spec.zoned_beds(world) == 30.0 and int(world.buildings[built_id]["jobs"]) == 10, "The new guest house contributes 30 beds and ten jobs")
	assert_fn.call(not Hotels.try_open(world, second, 1, {}, 8), "Filling the initial shortage prevents an immediate second hotel")
	spec.amounts["tourism"] = 150.0
	assert_fn.call(not Hotels.try_open(world, first, 1, built_id >= 0 and world.buildings.has(built_id) ? world.buildings[built_id] : {}, 8), "Growing demand leaves the existing hotel in place")
	assert_fn.call(Hotels.try_open(world, second, 1, {}, 8) and spec.zoned_beds(world) == 60.0, "A new shortage creates a second hotel on a different lot")
