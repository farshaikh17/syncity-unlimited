class_name TestOcHuntPowerWater
extends RefCounted
## Hunt: power and water.
## Power and water placement must cover tiles and survive save/load, and the
## player must be warned when a utility is entirely missing.

static func run(assert_fn: Callable) -> void:
	_test_power_and_water_layers(assert_fn)
	_test_power_warning_missing_when_no_plant(assert_fn)
	_test_water_warning_missing_when_no_tower(assert_fn)


## Power layer exists after placing a coal plant, water layer after a tower.
static func _test_power_and_water_layers(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(11, 64, 64)
	world.terrain.heights.fill(2.0)
	world.funds = 100000
	world.milestones.unlock_all()
	world.command_bus.place_road(Vector2i(10, 30), Vector2i(50, 30), "road")
	world.command_bus.place_service(Vector2i(30, 30), "coal_plant")
	world.command_bus.place_service(Vector2i(30, 32), "water_tower")
	world.tick(30)

	assert_fn.call(world.utilities.power_layer != null and world.utilities.power_layer.width > 0, "HuntPowerWater: power layer exists")
	assert_fn.call(world.utilities.water_layer != null and world.utilities.water_layer.width > 0, "HuntPowerWater: water layer exists")

	var path: String = "user://test_oc_hunt_power_water.city"
	assert_fn.call(SaveLoad.save_to_file(world, path), "HuntPowerWater: city saved")

	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "HuntPowerWater: city loaded")
	if loaded != null:
		assert_fn.call(loaded.utilities.power_layer != null and loaded.utilities.power_layer.width > 0, "HuntPowerWater: power layer survived load")
		assert_fn.call(loaded.utilities.water_layer != null and loaded.utilities.water_layer.width > 0, "HuntPowerWater: water layer survived load")
		assert_fn.call(loaded.state_hash() == world.state_hash(), "HuntPowerWater: state hash matches after load")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## A home that needs power stands in a city with no power plant. The supply is 0,
## yet no power warning is raised.
static func _test_power_warning_missing_when_no_plant(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(1, 64, 64)
	world.terrain.heights.fill(2.0)  # dry flat land above sea level
	world.command_bus.place_road(Vector2i(2, 4), Vector2i(20, 4), "street")
	world.command_bus.zone_area(Rect2i(2, 5, 6, 2), Zones.Type.RESIDENTIAL_LOW)
	var lot: Dictionary = world.lot_subdivider.get_lot_at(2, 5)
	var def: Dictionary = world.building_registry.get_def("res_l_t1_2x2")
	world.spawn_building(int(lot["id"]), def)
	world.utilities.recompute(world)
	var supply: int = int(world.utilities.get_balance(world, "power_plant")["supply"])
	assert_fn.call(supply == 0, "No power plant means the city has no power supply (%d)" % supply)
	var ids: Array = Notices.find_warnings(world).map(func(n: Dictionary) -> String: return str(n["id"]))
	assert_fn.call(ids.has("power"), "A city with no power at all should warn the player (warnings: %s)" % str(ids))


## A home that needs water stands in a city with no water tower. The supply is 0,
## yet no water warning is raised.
static func _test_water_warning_missing_when_no_tower(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(2, 64, 64)
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(2, 4), Vector2i(20, 4), "street")
	world.command_bus.zone_area(Rect2i(2, 5, 6, 2), Zones.Type.RESIDENTIAL_LOW)
	var lot: Dictionary = world.lot_subdivider.get_lot_at(2, 5)
	var def: Dictionary = world.building_registry.get_def("res_l_t1_2x2")
	world.spawn_building(int(lot["id"]), def)
	world.utilities.recompute(world)
	var supply: int = int(world.utilities.get_balance(world, "water_source")["supply"])
	assert_fn.call(supply == 0, "No water tower means the city has no water supply (%d)" % supply)
	var ids: Array = Notices.find_warnings(world).map(func(n: Dictionary) -> String: return str(n["id"]))
	assert_fn.call(ids.has("water"), "A city with no water at all should warn the player (warnings: %s)" % str(ids))
