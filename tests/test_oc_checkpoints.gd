class_name TestOCCheckpoints
extends RefCounted
## V3-838 test: the automatic copy and named checkpoints load back the same city.
## Build a small city, save it as both a named checkpoint and an automatic copy,
## then load each back and check the city state matches.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(1, 96, 96)
	world.terrain.heights.fill(2.0)
	world.funds = 1_000_000
	world.milestones.unlock_all()
	world.command_bus.place_road(Vector2i(10, 40), Vector2i(40, 40), "street")
	world.command_bus.zone_area(Rect2i(11, 41, 38, 8), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.place_service(Vector2i(26, 66), "coal_plant")
	world.command_bus.place_service(Vector2i(28, 41), "water_tower")
	for m: int in range(12):
		world.tick(30)
	assert_fn.call(world.buildings.size() > 0, "Checkpoints: the city has buildings (%d)" % world.buildings.size())

	var city_name: String = "Checkpoint Test City"
	world.city_name = city_name

	var original_hash: String = world.state_hash()

	# Named checkpoint (kept by the player).
	var named_path: String = SaveFiles.new_checkpoint_path(city_name, automatic=false)
	assert_fn.call(SaveLoad.save_to_file(world, named_path, city_name), "Checkpoints: the named checkpoint saves")
	var named_loaded: SimWorld = SaveLoad.load_from_file(named_path)
	assert_fn.call(named_loaded != null, "Checkpoints: the named checkpoint loads back")
	assert_fn.call(named_loaded.state_hash() == original_hash, "Checkpoints: the named checkpoint loads back the same city")

	# Automatic checkpoint (kept by the game every few minutes).
	var auto_path: String = SaveFiles.new_checkpoint_path(city_name, automatic=true)
	assert_fn.call(SaveLoad.save_to_file(world, auto_path, city_name), "Checkpoints: the automatic copy saves")
	var auto_loaded: SimWorld = SaveLoad.load_from_file(auto_path)
	assert_fn.call(auto_loaded != null, "Checkpoints: the automatic copy loads back")
	assert_fn.call(auto_loaded.state_hash() == original_hash, "Checkpoints: the automatic copy loads back the same city")
