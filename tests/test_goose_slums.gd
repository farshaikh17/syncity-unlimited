extends RefCounted


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(23, 48, 48)
	world.terrain.heights.fill(3.0)
	world.milestones.enforce_unlocks = false
	world.funds = 100000
	var bus: CommandBus = world.command_bus
	bus.place_road(Vector2i(5, 10), Vector2i(30, 10), "street")
	var near: Vector2i = Vector2i(8, 13)
	var far: Vector2i = Vector2i(8, 14)
	assert_fn.call(SlumSystem.is_free(world, near), "Open land three tiles from the road can hold an informal home")
	assert_fn.call(SlumSystem.is_open(world, far) and not SlumSystem.is_free(world, far), "Level vacant land outside walking range is skipped")
	world.terrain.set_corner_height(15, 14, 5.0)
	assert_fn.call(not SlumSystem.is_open(world, Vector2i(14, 13)), "A corner two metres higher makes the plot too steep")
	bus.zone_area(Rect2i(12, 11, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	assert_fn.call(not SlumSystem.is_open(world, Vector2i(12, 11)), "Zoned land is reserved from informal homes")
	bus.place_service(Vector2i(20, 11), "health_clinic")
	assert_fn.call(not SlumSystem.is_open(world, Vector2i(20, 11)), "An occupied service parcel is excluded")

	var slums: SlumSystem = world.slums
	slums.homes = {near: 6, far: 8}
	world.coverage_health_layer.set_value(near.x, near.y, 50)
	world.coverage_health_layer.set_value(far.x, far.y, 49)
	assert_fn.call(slums.servable(world) == [near], "Clinic coverage of 50 qualifies while coverage of 49 leaves a home waiting")
	slums.improve(world)
	assert_fn.call(slums.improved_places() == 6 and slums.people() == 8, "Upgrading covered homes preserves both populations in their respective records")
	var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	assert_fn.call(loaded.slums.improved == {near: 6} and loaded.slums.homes == {far: 8}, "Both kinds of homes survive a city reload")
	loaded.command_bus.place_road(Vector2i(8, 10), near, "street")
	loaded.slums.step(loaded)
	assert_fn.call(loaded.slums.improved_places() == 0, "Improved homes leave a site that is built over")
