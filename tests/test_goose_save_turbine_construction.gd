class_name TestGooseSaveTurbineConstruction
extends RefCounted
## Save/load tests for UtilitiesSystem: turbine construction state (unfinished, construction_months_left) survives save -> load round trip.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 500000
	world.milestones.unlock_all()
	world.command_bus.place_road(Vector2i(2, 10), Vector2i(20, 10), "street")
	
	# Place a wind turbine - it should start with construction state
	var turbine_cost: int = world.utilities.place_utility(Vector2i(2, 12), "wind_turbine", world)
	assert_fn.call(turbine_cost > 0, "Turbine: wind turbine placed")
	
	# Find the turbine by def_id
	var turbine_uid: int = -1
	var turbine_data: Dictionary = {}
	for k_v: Variant in world.utilities.utility_buildings.keys():
		var s: Dictionary = world.utilities.utility_buildings[k_v] as Dictionary
		if str(s.get("def_id", "")) == "wind_turbine":
			turbine_uid = k_v
			turbine_data = s
			break
	
	assert_fn.call(turbine_uid >= 0, "Turbine: found placed wind turbine")
	assert_fn.call(turbine_data.has("unfinished"), "Turbine: turbine starts unfinished after placement")
	assert_fn.call(turbine_data.has("construction_months_left"), "Turbine: turbine has construction_months_left after placement")
	assert_fn.call(turbine_data.get("unfinished", false), "Turbine: unfinished is true immediately after placement")
	assert_fn.call(int(turbine_data.get("construction_months_left", 0)) > 0, "Turbine: construction_months_left is positive after placement")
	
	var path: String = "user://test_turbine_construction_save.city"
	
	# Save the world with turbine under construction
	assert_fn.call(SaveLoad.save_to_file(world, path), "Turbine: world saved with turbine under construction")
	
	# Load the world
	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "Turbine: world loaded back from file")
	if loaded != null:
		# Find the turbine in the loaded world
		var loaded_turbine_uid: int = -1
		var loaded_turbine_data: Dictionary = {}
		for k_v: Variant in loaded.utilities.utility_buildings.keys():
			var s: Dictionary = loaded.utilities.utility_buildings[k_v] as Dictionary
			if str(s.get("def_id", "")) == "wind_turbine":
				loaded_turbine_uid = k_v
				loaded_turbine_data = s
				break
		
		assert_fn.call(loaded_turbine_uid >= 0, "Turbine: found loaded wind turbine")
		
		# Verify construction state is preserved
		assert_fn.call(loaded_turbine_data.has("unfinished"), "Turbine: loaded turbine has unfinished field")
		assert_fn.call(loaded_turbine_data.has("construction_months_left"), "Turbine: loaded turbine has construction_months_left field")
		assert_fn.call(loaded_turbine_data.get("unfinished", false), "Turbine: loaded turbine is still unfinished")
		assert_fn.call(int(loaded_turbine_data.get("construction_months_left", 0)) > 0, "Turbine: loaded turbine still has construction months left")
		
		# Verify schedule is preserved
		var original_schedule: Dictionary = turbine_data.get("schedule", {})
		var loaded_schedule: Dictionary = loaded_turbine_data.get("schedule", {})
		assert_fn.call(original_schedule.size() == loaded_schedule.size(), "Turbine: schedule preserved (same keys)")
		assert_fn.call(int(original_schedule.get("total_months", 0)) == int(loaded_schedule.get("total_months", 0)), "Turbine: schedule total_months preserved")
		
		# Verify state hash matches
		assert_fn.call(loaded.state_hash() == world.state_hash(), "Turbine: loaded world has same state hash")
		
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))