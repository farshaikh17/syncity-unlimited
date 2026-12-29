class_name TestSmokeAndFire
extends RefCounted
## Factory chimneys smoke, and smoke and fires each have an off switch.


static func run(assert_fn: Callable) -> void:
	_chimneys(assert_fn)
	_switches(assert_fn)


static func _chimneys(assert_fn: Callable) -> void:
	for id: String in ["factory_brick_01", "factory_chemical_03", "factory_foundry_04", "factory_modern_02"]:
		var tops: Array[Vector3] = IndustrySmoke.chimney_tops(id)
		var base: Vector3 = OwnerModels.street_building(id)["base_size"] as Vector3
		assert_fn.call(not tops.is_empty() and tops.all(func(t: Vector3) -> bool: return t.y > base.y * 0.95), "Smoke: %s smokes from the top of its chimneys (%d)" % [id, tops.size()])
	for id: String in ["warehouse_01", "warehouse_02", "wood_yard_01", "farm_barn_01"]:
		assert_fn.call(IndustrySmoke.chimney_tops(id).is_empty(), "Smoke: %s has no chimney, so no smoke" % id)


static func _switches(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(9, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 500000
	world.command_bus.place_road(Vector2i(4, 20), Vector2i(50, 20), "road")
	world.command_bus.place_service(Vector2i(4, 22), "coal_plant")
	world.command_bus.place_service(Vector2i(8, 22), "water_tower")
	world.command_bus.zone_area(Rect2i(10, 16, 30, 4), Zones.Type.RESIDENTIAL_LOW)
	world.tick(120)
	assert_fn.call(not world.buildings.is_empty(), "Smoke and fire: the test street has buildings")
	var bid: int = int(world.buildings.keys()[0])
	assert_fn.call(world.fires.ignite(world, bid) and world.fires.burning.has(bid), "Fire: a building can catch fire")
	var count: int = world.buildings.size()
	CityOptions.set_value(world, "fires", false)
	assert_fn.call(world.fires.burning.is_empty() and world.buildings.has(bid) and world.buildings.size() == count, "Fire: switched off, the fire goes out and nothing is lost")
	assert_fn.call(not world.fires.ignite(world, bid), "Fire: and nothing catches fire")
	CityOptions.set_value(world, "fires", true)
	assert_fn.call(world.fires.ignite(world, bid), "Fire: switched on again, it can")

	var factories: BuildingView = BuildingView.new()
	factories.sim_world = world
	var smoke: IndustrySmoke = IndustrySmoke.new()
	smoke.setup(world, factories)
	var clean: Dictionary = (world.buildings[bid] as Dictionary).duplicate()
	assert_fn.call(smoke.visible and smoke.chimney_count == 0, "Smoke: homes send up none")
	var factory: Dictionary = clean.duplicate()
	factory.merge({"id": 9000, "zone_cat": Zones.Category.INDUSTRIAL, "kind": "heavy", "density": 2, "tier": 2, "size": Vector2i(3, 3), "theme": ""}, true)
	for id: int in range(9000, 9030):
		var one: Dictionary = factory.duplicate()
		one["id"] = id
		world.buildings[id] = one
	smoke.redraw()
	assert_fn.call(smoke.chimney_count > 0 and smoke.multimesh.instance_count == smoke.chimney_count * IndustrySmoke.PUFFS, "Smoke: factories send up smoke (%d chimneys)" % smoke.chimney_count)
	CityOptions.set_value(world, "smoke", false)
	assert_fn.call(not smoke.visible and smoke.multimesh.instance_count == 0, "Smoke: the switch turns it off")
	CityOptions.set_value(world, "smoke", true)
	assert_fn.call(smoke.visible and smoke.chimney_count > 0, "Smoke: and on again")
	for id: int in range(9000, 9030):
		world.buildings.erase(id)
	smoke.free()
	factories.free()
