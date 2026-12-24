class_name TestOcSaveDistrictsPolicies
extends RefCounted
## Saving test: districts and policies survive a save -> load round trip
## (built through the command bus).

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.milestones.enforce_unlocks = false
	world.terrain.heights.fill(2.0)
	world.funds = 100000

	var districts: DistrictsSystem = world.wide.districts
	var did: int = districts.create("Downtown")
	assert_fn.call(did > 0, "SaveTest: district created")
	assert_fn.call(districts.paint(Rect2i(5, 5, 4, 4), did) > 0, "SaveTest: district painted")
	assert_fn.call(districts.district_at(Vector2i(6, 6)) == did, "SaveTest: tile is in the new district before saving")
	assert_fn.call(world.command_bus.set_policy("neighbourhood_watch", true), "SaveTest: neighbourhood watch policy activated")
	assert_fn.call(world.policies.is_active("neighbourhood_watch"), "SaveTest: policy is active before saving")
	world.tick(30)

	var path: String = "user://test_oc_save_districts_policies.city"
	assert_fn.call(SaveLoad.save_to_file(world, path), "SaveTest: city saved to file")

	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "SaveTest: city loaded back from file")
	if loaded != null:
		assert_fn.call(loaded.wide.districts.district_at(Vector2i(6, 6)) == did, "SaveTest: district survived the load")
		assert_fn.call(loaded.wide.districts.district_at(Vector2i(20, 20)) == 0, "SaveTest: unpainted tile has no district after load")
		assert_fn.call(loaded.policies.is_active("neighbourhood_watch"), "SaveTest: neighbourhood watch policy survived the load")
		assert_fn.call(loaded.state_hash() == world.state_hash(), "SaveTest: loaded city keeps the same state hash")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
