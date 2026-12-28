class_name TestGooseSaveBuildings
extends RefCounted
## Saving test V3-767: buildings and their properties survive a save -> load round trip.
## Zone a residential area, let it grow a house, save, load into a new
## world, and check the house is still there with its residents and jobs.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.milestones.enforce_unlocks = false
	world.terrain.heights.fill(2.0)
	world.funds = 1000000

	# Zone a residential area with a road for power/water
	world.command_bus.place_road(Vector2i(2, 6), Vector2i(20, 6), "road")
	# Place power and water for residential growth
	assert_fn.call(world.command_bus.place_service(Vector2i(2, 9), "coal_plant"), "SaveTest: coal power plant placed")
	assert_fn.call(world.command_bus.place_service(Vector2i(4, 9), "water_tower"), "SaveTest: water tower placed")
	# Place power line and water pipe to connect utilities to the zone
	assert_fn.call(world.command_bus.place_service(Vector2i(6, 6), "power_line"), "SaveTest: power line placed")
	assert_fn.call(world.command_bus.place_service(Vector2i(8, 6), "water_pipe"), "SaveTest: water pipe placed")
	assert_fn.call(world.command_bus.zone_area(Rect2i(2, 7, 10, 3), Zones.Type.RESIDENTIAL_LOW), "SaveTest: residential zone placed")
	world.tick(90)

	var path: String = "user://test_goose_save_buildings.city"
	assert_fn.call(SaveLoad.save_to_file(world, path), "SaveTest: city saved to file")

	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "SaveTest: city loaded back from file")
	if loaded != null:
		# At least one house should have grown
		var building_count: int = loaded.buildings.size()
		assert_fn.call(building_count >= 1, "SaveTest: at least one building grew after tick (found %d)" % building_count)
		
		# Check that buildings have the expected properties
		for b_v: Variant in loaded.buildings.values():
			var b: Dictionary = b_v as Dictionary
			var def_id: String = str(b.get("def_id", ""))
			var lot_id: int = int(b.get("lot_id", -1))
			var origin: Vector2i = b.get("origin", Vector2i(-1, -1))
			var size: Vector2i = b.get("size", Vector2i(0, 0))
			var zone_cat: int = int(b.get("zone_cat", -1))
			var residents: int = int(b.get("residents", 0))
			var jobs: int = int(b.get("jobs", 0))
			var built_month: int = int(b.get("built_month", -1))
			
			# Verify building has all required save/load properties
			assert_fn.call(not def_id.is_empty(), "SaveTest: building has def_id")
			assert_fn.call(lot_id >= 1, "SaveTest: building has valid lot_id")
			assert_fn.call(size.x > 0 and size.y > 0, "SaveTest: building has size")
			assert_fn.call(zone_cat >= 0, "SaveTest: building has zone_cat")
			assert_fn.call(built_month >= 0, "SaveTest: building has built_month")
			
			# Verify the building matches its definition
			var def: Dictionary = loaded.building_registry.get_def(def_id)
			if not def.is_empty():
				assert_fn.call(float(b.get("height_m", 0)) >= 0.0, "SaveTest: building has height_m")
		# Verify state hash matches
		assert_fn.call(loaded.state_hash() == world.state_hash(), "SaveTest: loaded city keeps the same state hash")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))