class_name TestOcHuntPowerWater
extends RefCounted
## Fault hunt: power and water.
## Power and water placement must cover tiles and survive save/load.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(11, 64, 64)
	world.terrain.heights.fill(2.0)
	world.funds = 100000
	world.milestones.unlock_all()
	world.command_bus.place_road(Vector2i(10, 30), Vector2i(50, 30), "road")
	world.command_bus.place_service(Vector2i(30, 30), "coal_plant")
	world.command_bus.place_service(Vector2i(30, 32), "water_tower")
	world.tick(30)

	assert_fn.call(world.utilities.power_layer.get_size() > 0, "HuntPowerWater: power layer exists")
	assert_fn.call(world.utilities.water_layer.get_size() > 0, "HuntPowerWater: water layer exists")

	var path: String = "user://test_oc_hunt_power_water.city"
	assert_fn.call(SaveLoad.save_to_file(world, path), "HuntPowerWater: city saved")

	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "HuntPowerWater: city loaded")
	if loaded != null:
		assert_fn.call(loaded.utilities.power_layer.get_size() > 0, "HuntPowerWater: power layer survived load")
		assert_fn.call(loaded.utilities.water_layer.get_size() > 0, "HuntPowerWater: water layer survived load")
		assert_fn.call(loaded.state_hash() == world.state_hash(), "HuntPowerWater: state hash matches after load")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
