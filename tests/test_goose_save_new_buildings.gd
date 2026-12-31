class_name TestGooseSaveNewBuildings
extends RefCounted
## Save/load test for new w14/r14 building sets.
## Verify that buildings from the new family home and bakery/cafe sets
## preserve their unfinished and construction_months_left states across save -> load.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 500000
	world.milestones.unlock_all()
	world.command_bus.place_road(Vector2i(2, 10), Vector2i(20, 10), "street")

	# Place new building types from w14 and r14 sets
	# These building types use the CraneAndScaffold construction system
	var new_building_types: Array[String] = [
		"family_house_1",
		"family_house_2",
		"family_house_3",
		"bakery",
		"cafe",
	]

	var construction_data: Array[Dictionary] = []

	for i in range(new_building_types.size()):
		var def_id: String = new_building_types[i]
		# Place a building - it should start with construction state
		var cost: int = world.utilities.place_utility(Vector2i(2 + i * 4, 12), def_id, world)
		assert_fn.call(cost > 0, "NewBuilding: %s placed" % def_id)

		# Find the building by def_id
		var found_uid: int = -1
		var found_data: Dictionary = {}
		for k_v: Variant in world.utilities.utility_buildings.keys():
			var s: Dictionary = world.utilities.utility_buildings[k_v] as Dictionary
			if str(s.get("def_id", "")) == def_id:
				found_uid = k_v
				found_data = s
				break

		assert_fn.call(found_uid >= 0, "NewBuilding: found placed %s" % def_id)
		assert_fn.call(found_data.has("unfinished"), "NewBuilding: %s starts unfinished after placement" % def_id)
		assert_fn.call(found_data.has("construction_months_left"),
			"NewBuilding: %s has construction_months_left after placement" % def_id)
		assert_fn.call(found_data.get("unfinished", false), "NewBuilding: %s unfinished is true" % def_id)
		assert_fn.call(int(found_data.get("construction_months_left", 0)) > 0,
			"NewBuilding: %s construction_months_left is positive" % def_id)

		construction_data.append({
			"def_id": def_id,
			"unfinished": found_data.get("unfinished", false),
			"construction_months_left": int(found_data.get("construction_months_left", 0)),
		})

	var path: String = "user://test_goose_save_new_buildings.city"

	# Save the world with all new buildings under construction
	assert_fn.call(SaveLoad.save_to_file(world, path),
		"NewBuilding: world saved with %d buildings under construction" % construction_data.size())

	# Load the world
	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "NewBuilding: world loaded back from file")
	if loaded != null:
		# Verify each building's construction state is preserved
		for i in range(construction_data.size()):
			var cd: Dictionary = construction_data[i]
			var def_id: String = cd["def_id"]
			var found_uid: int = -1
			var found_data: Dictionary = {}
			for k_v: Variant in loaded.utilities.utility_buildings.keys():
				var s: Dictionary = loaded.utilities.utility_buildings[k_v] as Dictionary
				if str(s.get("def_id", "")) == def_id:
					found_uid = k_v
					found_data = s
					break

			assert_fn.call(found_uid >= 0,
				"NewBuilding: loaded %s found in saved world" % def_id)
			if loaded != null and found_uid >= 0:
				# Check unfinished state
				var loaded_unfinished: bool = found_data.get("unfinished", false) == true
				assert_fn.call(loaded_unfinished == cd["unfinished"],
					"NewBuilding: %s unfinished preserved: %s (expected %s)" %
					[def_id, loaded_unfinished, cd["unfinished"]])

				# Check construction_months_left state
				var loaded_months: int = int(found_data.get("construction_months_left", 0))
				assert_fn.call(loaded_months == cd["construction_months_left"],
					"NewBuilding: %s construction_months_left preserved: %d (expected %d)" %
					[def_id, loaded_months, cd["construction_months_left"]])

	print("All new building set save/load tests passed!")