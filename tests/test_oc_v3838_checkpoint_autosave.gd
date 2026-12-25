class_name TestOcV3838CheckpointAutosave
extends RefCounted
## V3-838: the automatic copy and named checkpoints load back the same city.
## Creates a city with specific state, saves it as an automatic copy and a named checkpoint,
## modifies the city, then loads both back and verifies they restore the saved state.

static func run(assert_fn: Callable) -> void:
	var city: String = "V3-838 test %d" % Time.get_ticks_usec()
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.city_name = city
	world.terrain.heights.fill(2.0)
	world.funds = 100000
	world.command_bus.place_road(Vector2i(8, 8), Vector2i(20, 8), "road")
	world.command_bus.zone_area(Rect2i(8, 9, 12, 2), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.place_service(Vector2i(8, 14), "coal_plant")
	world.tick(60) # 2 months to let buildings grow

	# Save as an automatic copy.
	var auto_path: String = SaveFiles.auto_path(city)
	SaveLoad.save_to_file(world, auto_path)

	# Save as a named checkpoint.
	var checkpoint_path: String = SaveFiles.new_checkpoint_path(city, false)
	SaveLoad.save_to_file(world, checkpoint_path, "My Checkpoint")

	# Capture state after saving (save_to_dict calls finish_day which changes state)
	var funds_before: int = world.funds
	var pop_before: int = world.demand_model.pop_total
	var buildings_before: int = world.buildings.size()

	# Modify the city.
	world.funds = 1
	world.command_bus.place_service(Vector2i(8, 14), "water_tower")
	world.tick(30)
	assert_fn.call(world.funds != funds_before, "City was modified after saving")

	# Load the automatic copy and verify it matches the pre-modification state.
	var loaded_auto: SimWorld = SaveLoad.load_from_file(auto_path)
	assert_fn.call(loaded_auto != null, "Automatic copy loads")
	assert_fn.call(loaded_auto.city_name == city, "Automatic copy: city name matches")
	assert_fn.call(loaded_auto.funds == funds_before, "Automatic copy: funds match (%d == %d)" % [loaded_auto.funds, funds_before])
	assert_fn.call(loaded_auto.demand_model.pop_total == pop_before, "Automatic copy: population matches (%d == %d)" % [loaded_auto.demand_model.pop_total, pop_before])
	assert_fn.call(loaded_auto.buildings.size() == buildings_before, "Automatic copy: building count matches (%d == %d)" % [loaded_auto.buildings.size(), buildings_before])

	# Load the named checkpoint and verify it matches the pre-modification state.
	var loaded_cp: SimWorld = SaveLoad.load_from_file(checkpoint_path)
	assert_fn.call(loaded_cp != null, "Named checkpoint loads")
	assert_fn.call(loaded_cp.city_name == city, "Named checkpoint: city name matches")
	assert_fn.call(loaded_cp.funds == funds_before, "Named checkpoint: funds match (%d == %d)" % [loaded_cp.funds, funds_before])
	assert_fn.call(loaded_cp.demand_model.pop_total == pop_before, "Named checkpoint: population matches (%d == %d)" % [loaded_cp.demand_model.pop_total, pop_before])
	assert_fn.call(loaded_cp.buildings.size() == buildings_before, "Named checkpoint: building count matches (%d == %d)" % [loaded_cp.buildings.size(), buildings_before])

	# Clean up.
	DirAccess.remove_absolute(auto_path)
	DirAccess.remove_absolute(checkpoint_path)
	DirAccess.remove_absolute(SaveFiles.checkpoint_dir(city))
