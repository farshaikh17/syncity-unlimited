class_name TestConstructionAnimationSave
extends RefCounted
## Save/load test for construction animation stages.
## Verify that utility buildings under construction preserve their
## unfinished state and construction_months_left across save -> load.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.terrain.heights.fill(2.0)
	world.funds = 500000
	world.milestones.unlock_all()
	world.command_bus.place_road(Vector2i(2, 10), Vector2i(20, 10), "street")

	# Test power plant construction states survive save/load.
	# These building types have the "CraneAndScaffold" construction system.
	var building_types: Array[String] = [
		"wind_turbine",
		"solar_farm",
		"gas_plant",
		"oil_plant",
		"waste_plant",
	]

	var construction_data: Array[Dictionary] = []

	for j in range(building_types.size()):
		var def_id: String = building_types[j]
		# Place each building at a different position
		var tile: Vector2i = Vector2i(2 + j * 6, 12)
		var cost: int = world.utilities.place_utility(tile, def_id, world)
		assert_fn.call(cost > 0, "Construction: %s placed" % def_id)

		# Find the building by def_id
		var found_uid: int = -1
		var found_data: Dictionary = {}
		for k_v: Variant in world.utilities.utility_buildings.keys():
			var s: Dictionary = world.utilities.utility_buildings[k_v] as Dictionary
			if str(s.get("def_id", "")) == def_id:
				found_uid = k_v
				found_data = s
				break

		assert_fn.call(found_uid >= 0, "Construction: found placed %s" % def_id)
		if not found_data.has("unfinished"):
			construction_data.append({"def_id": def_id, "unfinished": false, "construction_months_left": 0})
			continue
		assert_fn.call(found_data.has("construction_months_left"), "Construction: %s has construction_months_left after placement" % def_id)
		assert_fn.call(found_data.get("unfinished", false), "Construction: %s unfinished is true" % def_id)
		assert_fn.call(int(found_data.get("construction_months_left", 0)) > 0, "Construction: %s construction_months_left is positive" % def_id)

		construction_data.append({
			"def_id": def_id,
			"unfinished": found_data.get("unfinished", false),
			"construction_months_left": int(found_data.get("construction_months_left", 0)),
		})

	var path: String = "user://test_construction_animation_save.city"

	# Save the world with all buildings under construction
	assert_fn.call(SaveLoad.save_to_file(world, path),
		"Construction: world saved with %d buildings under construction" % len(construction_data))

	# Load the world
	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "Construction: world loaded back from file")
	if loaded != null:
		# Verify each building's construction state is preserved
		for i in range(construction_data.size()):
			var cd: Dictionary = construction_data[i] as Dictionary
			var def_id: String = cd["def_id"]
			var found_uid: int = -1
			var found_data: Dictionary = {}
			for k_v: Variant in loaded.utilities.utility_buildings.keys():
				var s: Dictionary = loaded.utilities.utility_buildings[k_v] as Dictionary
				if str(s.get("def_id", "")) == def_id:
					found_uid = k_v
					found_data = s
					break

			assert_fn.call(found_uid >= 0, "Construction: loaded %s found in saved world" % def_id)
			if found_uid >= 0:
				# Check unfinished state
				var loaded_unfinished: bool = found_data.get("unfinished", false) == true
				assert_fn.call(loaded_unfinished == cd["unfinished"],
					"Construction: %s unfinished preserved: %s (expected %s)" % [def_id, loaded_unfinished, cd["unfinished"]])

				# Check construction_months_left state
				var loaded_months: int = int(found_data.get("construction_months_left", 0))
				assert_fn.call(loaded_months == cd["construction_months_left"],
					"Construction: %s construction_months_left preserved: %d (expected %d)" % [def_id, loaded_months, cd["construction_months_left"]])

	print("All construction animation save/load tests passed!")