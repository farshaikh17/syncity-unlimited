class_name TestGooseSavePolicies
extends RefCounted
## Save/load tests for PolicySystem: policies survive a save -> load round trip.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.milestones.enforce_unlocks = false
	var path: String = "user://test_goose_save_policies.city"

	# Activate a policy and verify it's active.
	var policies: PolicySystem = world.policies
	policies.set_active("paid_parking", true)
	assert_fn.call(policies.is_active("paid_parking"), "Policies: paid_parking is active before save")
	assert_fn.call(policies.points("demand_c") != 0.0, "Policies: paid_parking affects demand_c before save")

	# Save the world.
	assert_fn.call(SaveLoad.save_to_file(world, path), "Policies: world saved to file")

	# Load the world into a new instance.
	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "Policies: world loaded back from file")
	if loaded != null:
		# Verify the policy is still active after load.
		assert_fn.call(loaded.policies.is_active("paid_parking"), "Policies: paid_parking is active after load")
		assert_fn.call(loaded.policies.points("demand_c") != 0.0, "Policies: paid_parking affects demand_c after load")
		assert_fn.call(loaded.state_hash() == world.state_hash(), "Policies: loaded world has same state hash")

		 # Clean up: deactivate everything tested.
		loaded.policies.set_active("paid_parking", false)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))