class_name TestGooseSavePowerWater
extends RefCounted
## Saving test V3-764: services, power and water survive a save -> load round trip.
## Build a power plant, a water tower, a police station, a power line and a
## water pipe through the command bus, save, load into a new world, and check
## each is still there.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.milestones.enforce_unlocks = false
	world.terrain.heights.fill(2.0)
	world.funds = 1000000

	world.command_bus.place_road(Vector2i(2, 6), Vector2i(26, 6), "road")
	assert_fn.call(world.command_bus.place_service(Vector2i(2, 9), "coal_plant"), "SaveTest: coal power plant placed")
	assert_fn.call(world.command_bus.place_service(Vector2i(4, 9), "water_tower"), "SaveTest: water tower placed")
	assert_fn.call(world.command_bus.place_service(Vector2i(6, 9), "police_station"), "SaveTest: police station placed")
	assert_fn.call(world.command_bus.place_service(Vector2i(10, 6), "power_line"), "SaveTest: power line placed")
	assert_fn.call(world.command_bus.place_service(Vector2i(12, 6), "water_pipe"), "SaveTest: water pipe placed")
	world.tick(90)

	var path: String = "user://test_goose_save_power_water.city"
	assert_fn.call(SaveLoad.save_to_file(world, path), "SaveTest: city saved to file")

	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "SaveTest: city loaded back from file")
	if loaded != null:
		var found_coal: bool = false
		var found_water: bool = false
		for s_v: Variant in loaded.utilities.utility_buildings.values():
			var s: Dictionary = s_v as Dictionary
			if str(s.get("def_id")) == "coal_plant":
				found_coal = true
			if str(s.get("def_id")) == "water_tower":
				found_water = true
		assert_fn.call(found_coal, "SaveTest: the coal power plant is still there after load")
		assert_fn.call(found_water, "SaveTest: the water tower is still there after load")

		var found_police: bool = false
		for s_v: Variant in loaded.services.service_buildings.values():
			var s: Dictionary = s_v as Dictionary
			if str(s.get("def_id")) == "police_station":
				found_police = true
		assert_fn.call(found_police, "SaveTest: the police station service is still there after load")

		assert_fn.call(int(loaded.utilities.power_lines.get_value(10, 6)) == 1, "SaveTest: the power line is still there after load")
		assert_fn.call(int(loaded.utilities.water_pipes.get_value(12, 6)) == 1, "SaveTest: the water pipe is still there after load")

		assert_fn.call(loaded.state_hash() == world.state_hash(), "SaveTest: loaded city keeps the same state hash")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

