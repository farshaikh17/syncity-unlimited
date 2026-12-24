class_name TestOcSaveMissionsAchievementsHistory
extends RefCounted
## Saving test: missions, achievements and city history survive a save ->
## load round trip.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.milestones.enforce_unlocks = false
	world.terrain.heights.fill(2.0)
	world.funds = 100000

	# A mission the mayor has taken on.
	world.missions.active = "green_streets"
	world.missions.started = world.month_count
	assert_fn.call(world.missions.active == "green_streets", "SaveTest: mission active before saving")
	# An achievement the city has earned.
	world.wide.achievements.unlocked.append("first_100_residents")
	assert_fn.call(world.wide.achievements.unlocked.has("first_100_residents"), "SaveTest: achievement unlocked before saving")
	# Run a month so the city history records something.
	world.tick(30)
	assert_fn.call(world.history.size() > 0, "SaveTest: city history recorded before saving")
	world.tick(30)

	var path: String = "user://test_oc_save_missions_achievements_history.city"
	assert_fn.call(SaveLoad.save_to_file(world, path), "SaveTest: city saved to file")

	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "SaveTest: city loaded back from file")
	if loaded != null:
		assert_fn.call(loaded.missions.active == "green_streets", "SaveTest: mission survived the load: %s" % loaded.missions.active)
		assert_fn.call(loaded.wide.achievements.unlocked.has("first_100_residents"), "SaveTest: achievement survived the load")
		assert_fn.call(loaded.history.size() > 0, "SaveTest: city history survived the load")
		assert_fn.call(loaded.state_hash() == world.state_hash(), "SaveTest: loaded city keeps the same state hash")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
