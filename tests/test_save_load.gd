class_name TestSaveLoad
extends RefCounted
## Unit tests for SaveLoad round-trip verifying exact state_hash() preservation across save -> load -> tick (§13).


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(2, 6), Vector2i(26, 6), "road")
	world.command_bus.place_service(Vector2i(2, 9), "coal_plant")
	world.command_bus.place_service(Vector2i(4, 9), "water_tower")
	world.command_bus.place_service(Vector2i(6, 9), "police_station")
	world.command_bus.zone_area(Rect2i(2, 7, 20, 2), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(2, 4, 20, 2), Zones.Type.INDUSTRIAL_LOW)
	world.command_bus.place_service(Vector2i(10, 6), "power_line")
	world.command_bus.set_tax_rate(Zones.Category.RESIDENTIAL, 1, 11.0)
	world.tick(90)

	var hash_before: String = world.state_hash()
	var path: String = "user://test_city_save.json"
	assert_fn.call(SaveLoad.save_to_file(world, path), "SaveLoad saves city to JSON file")

	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "SaveLoad loads city from JSON file")
	if loaded != null:
		assert_fn.call(loaded.state_hash() == hash_before, "Loaded city preserves exact state_hash()")
		world.tick(30)
		loaded.tick(30)
		assert_fn.call(loaded.state_hash() == world.state_hash(), "Loaded city remains deterministic and matches after further ticks")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
