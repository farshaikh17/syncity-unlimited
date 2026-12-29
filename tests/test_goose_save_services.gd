class_name TestGooseSaveServices
extends RefCounted
## Saving test V3-768: service buildings and coverage layers survive a save -> load round trip.
## Place police stations, fire stations, and other service buildings, save, load into a
## new world, and check the buildings and coverage are still there.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.milestones.enforce_unlocks = false
	world.terrain.heights.fill(2.0)
	world.funds = 1000000

	# Place roads for services to connect to
	world.command_bus.place_road(Vector2i(2, 6), Vector2i(26, 6), "road")
	
	# Place various service buildings beside the road (y=7 is beside y=6 road)
	assert_fn.call(world.command_bus.place_service(Vector2i(2, 7), "police_station"), "SaveTest: police station placed")
	assert_fn.call(world.command_bus.place_service(Vector2i(4, 7), "fire_station"), "SaveTest: fire station placed")
	assert_fn.call(world.command_bus.place_service(Vector2i(6, 7), "elementary_school"), "SaveTest: elementary school placed")
	assert_fn.call(world.command_bus.place_service(Vector2i(8, 7), "hospital"), "SaveTest: hospital placed")
	world.services.recompute(world)
	world.tick(90)

	var path: String = "user://test_goose_save_services.city"
	assert_fn.call(SaveLoad.save_to_file(world, path), "SaveTest: city saved to file")

	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "SaveTest: city loaded back from file")
	if loaded != null:
		# Recompute coverage after loading (service buildings restored but coverage needs update)
		loaded.services.recompute(loaded)
		# Check service buildings survived
		var found_police: bool = false
		var found_fire: bool = false
		var found_school: bool = false
		var found_hospital: bool = false
		
		for s_v: Variant in loaded.services.service_buildings.values():
			var s: Dictionary = s_v as Dictionary
			var def_id: String = str(s.get("def_id", ""))
			if def_id == "police_station":
				found_police = true
			if def_id == "fire_station":
				found_fire = true
			if def_id == "elementary_school":
				found_school = true
			if def_id == "hospital":
				found_hospital = true
		
		assert_fn.call(found_police, "SaveTest: police station is still there after load")
		assert_fn.call(found_fire, "SaveTest: fire station is still there after load")
		assert_fn.call(found_school, "SaveTest: elementary school is still there after load")
		assert_fn.call(found_hospital, "SaveTest: hospital is still there after load")
		
		# Check coverage layers survived
		var police_area: float = loaded.coverage_police_layer.get_value(2, 7)
		var fire_area: float = loaded.coverage_fire_layer.get_value(4, 7)
		
		assert_fn.call(police_area > 0, "SaveTest: police coverage exists at station location")
		assert_fn.call(fire_area > 0, "SaveTest: fire coverage exists at station location")
		
		# Verify service IDs are preserved
		assert_fn.call(int(loaded.services.get_next_id()) >= 5, "SaveTest: next_service_id preserved after load")
		
		# Verify state hash matches
		assert_fn.call(loaded.state_hash() == world.state_hash(), "SaveTest: loaded city keeps the same state hash")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))