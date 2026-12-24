class_name TestOcSaveDisastersFires
extends RefCounted
## Saving test: disasters and fires in progress survive a save -> load round
## trip.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.milestones.enforce_unlocks = false
	world.terrain.heights.fill(2.0)
	world.funds = 100000

	# A fire in progress on building 7.
	world.fires.burning[7] = {"days": 3, "arrive": -1, "origin": Vector2i(5, 5), "size": Vector2i(1, 1), "height": 0.0}
	world.fires.fires_total = 1
	assert_fn.call(world.fires.burning.has(7), "SaveTest: fire burning before saving")
	assert_fn.call(world.fires.fires_total == 1, "SaveTest: fire total before saving")
	# Disaster rubble in progress on a tile.
	world.wide.disasters.rubble[Vector2i(10, 10)] = 5
	assert_fn.call(world.wide.disasters.rubble.has(Vector2i(10, 10)), "SaveTest: disaster rubble before saving")
	# Do not tick: fires.step_day would erase a fire on a non-existent building,
	# and disasters.step_day would advance rubble. Save the in-progress state
	# directly to verify it round-trips through save/load.
	var path: String = "user://test_oc_save_disasters_fires.city"
	assert_fn.call(SaveLoad.save_to_file(world, path), "SaveTest: city saved to file")

	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "SaveTest: city loaded back from file")
	if loaded != null:
		assert_fn.call(loaded.fires.burning.has(7), "SaveTest: fire still burning after the load")
		assert_fn.call(int(loaded.fires.burning[7].get("days", 0)) == 3, "SaveTest: fire days still correct after the load")
		assert_fn.call(int(loaded.fires.fires_total) == 1, "SaveTest: fire total survived the load")
		assert_fn.call(loaded.wide.disasters.rubble.has(Vector2i(10, 10)), "SaveTest: disaster rubble survived the load")
		assert_fn.call(int(loaded.wide.disasters.rubble.get(Vector2i(10, 10), 0)) == 5, "SaveTest: rubble days still correct after the load")
		assert_fn.call(loaded.state_hash() == world.state_hash(), "SaveTest: loaded city keeps the same state hash")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
