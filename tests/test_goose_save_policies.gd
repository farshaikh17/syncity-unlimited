class_name TestGooseSavePolicies
extends RefCounted
## Saving test V3-769: policies survive a save -> load round trip.
## Activate several policies through the command bus, save, load into a
## new world, and check the policies are all still there with the same state.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.milestones.enforce_unlocks = false
	world.terrain.heights.fill(2.0)
	world.funds = 1000000

	# Place a road so we have some population to activate policies
	world.command_bus.place_road(Vector2i(2, 6), Vector2i(20, 6), "road")
	world.command_bus.zone_area(Rect2i(2, 7, 10, 3), Zones.Type.RESIDENTIAL_LOW)
	world.tick(30)

	# Activate some policies
	assert_fn.call(world.command_bus.set_policy({"id": "neighbourhood_watch", "on": true}), "SaveTest: neighbourhood_watch policy activated")
	assert_fn.call(world.command_bus.set_policy({"id": "speed_cameras", "on": true}), "SaveTest: speed_cameras policy activated")
	assert_fn.call(world.command_bus.set_policy({"id": "parking fees", "on": true}), "SaveTest: parking fees policy activated")
	
	# Activate a policy that needs population
	var police_def: Dictionary = world.policies.get_def("neighbourhood_watch")
	var pop: int = 1000
	var cost: int = PolicySystem.monthly_cost_of(police_def, pop)
	assert_fn.call(cost > 0, "SaveTest: neighbourhood_watch has positive monthly cost")
	
	world.tick(60)

	var path: String = "user://test_goose_save_policies.city"
	assert_fn.call(SaveLoad.save_to_file(world, path), "SaveTest: city saved to file")

	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "SaveTest: city loaded back from file")
	if loaded != null:
		# Check policies survived
		assert_fn.call(loaded.policies.is_active("neighbourhood_watch"), "SaveTest: neighbourhood_watch is still active after load")
		assert_fn.call(loaded.policies.is_active("speed_cameras"), "SaveTest: speed_cameras is still active after load")
		assert_fn.call(loaded.policies.is_active("parking fees"), "SaveTest: parking fees is still active after load")
		
		# Check policy modifiers
		var crime_mod: float = loaded.policies.factor("crime")
		var parking_mod: float = loaded.policies.points("parking")
		assert_fn.call(crime_mod < 1.0, "SaveTest: crime factor is reduced by neighbourhood_watch")
		assert_fn.call(parking_mod != 0.0, "SaveTest: parking policy has effect")
		
		# Verify state hash matches
		assert_fn.call(loaded.state_hash() == world.state_hash(), "SaveTest: loaded city keeps the same state hash")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))