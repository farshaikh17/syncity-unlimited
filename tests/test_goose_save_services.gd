class_name TestGooseSaveServices
extends RefCounted
## Save/load tests for ServicesSystem: service buildings and coverage layers survive save -> load round trip.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.terrain.heights.fill(2.0)
	var path: String = "user://test_goose_save_services.city"

	# Service reach runs along roads, so give both buildings a street to start from.
	world.funds = 10000000
	world.command_bus.place_road(Vector2i(2, 9), Vector2i(60, 9), "street")
	world.command_bus.place_road(Vector2i(29, 9), Vector2i(29, 40), "street")
	# Place a hospital and police station.
	var police_cost: int = world.services.place_service(Vector2i(10, 10), "police_station", world)
	var hospital_cost: int = world.services.place_service(Vector2i(30, 30), "hospital", world)
	assert_fn.call(police_cost > 0, "Services: police station placed")
	assert_fn.call(hospital_cost > 0, "Services: hospital placed")
	assert_fn.call(world.funds >= 0, "Services: funds after placing services")

	# Trigger a recompute to build the coverage layers.
	world.services.begin_recompute_if_dirty(world)
	while world.services.is_recomputing():
		world.services.step_recompute(world)
	assert_fn.call(not world.services.dirty, "Services: coverage layers recomputed")

	# Check that coverage layers have data.
	var police_cov: float = world.coverage_police_layer.get_value(10, 10)
	var health_cov: float = world.coverage_health_layer.get_value(30, 30)
	assert_fn.call(police_cov > 0.0, "Services: police coverage at police station (%f)" % police_cov)
	assert_fn.call(health_cov > 0.0, "Services: health coverage at hospital (%f)" % health_cov)

	# Save the world.
	assert_fn.call(SaveLoad.save_to_file(world, path), "Services: world saved to file")

	# Load the world into a new instance.
	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "Services: world loaded back from file")
	if loaded != null:
		# Verify service buildings survived.
		assert_fn.call(loaded.services.service_buildings.size() >= 2, "Services: at least 2 service buildings after load (%d)" % loaded.services.service_buildings.size())

		# Verify coverage layers are restored (they should have been recomputed during load).
		var loaded_police_cov: float = loaded.coverage_police_layer.get_value(10, 10)
		var loaded_health_cov: float = loaded.coverage_health_layer.get_value(30, 30)
		assert_fn.call(loaded_police_cov > 0.0, "Services: police coverage restored after load (%f)" % loaded_police_cov)
		assert_fn.call(loaded_health_cov > 0.0, "Services: health coverage restored after load (%f)" % loaded_health_cov)

		# Verify state hash matches.
		assert_fn.call(loaded.state_hash() == world.state_hash(), "Services: loaded world has same state hash")

		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))