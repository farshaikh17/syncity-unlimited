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
	
	# Place a wind turbine - it should start with construction state
	var turbine_cost: int = world.utilities.place_utility(Vector2i(2, 12), "wind_turbine", world)
	assert_fn.call(turbine_cost > 0, "Construction: wind_turbine placed")
	
	# Find the turbine by def_id
	var turbine_uid: int = -1
	var turbine_data: Dictionary = {}
	for k_v: Variant in world.utilities.utility_buildings.keys():
		var s: Dictionary = world.utilities.utility_buildings[k_v] as Dictionary
		if str(s.get("def_id", "")) == "wind_turbine":
			turbine_uid = k_v
			turbine_data = s
			break
	
	assert_fn.call(turbine_uid >= 0, "Construction: found placed wind_turbine")
	assert_fn.call(turbine_data.has("unfinished"), "Construction: turbine starts unfinished after placement")
	assert_fn.call(turbine_data.has("construction_months_left"), "Construction: turbine has construction_months_left after placement")
	assert_fn.call(turbine_data.get("unfinished", false), "Construction: turbine unfinished is true after placement")
	assert_fn.call(int(turbine_data.get("construction_months_left", 0)) > 0, "Construction: turbine construction_months_left is positive after placement")
	
	var path: String = "user://test_construction_animation_save.city"
	
	# Save the world with turbine under construction
	assert_fn.call(SaveLoad.save_to_file(world, path), "Construction: world saved with turbine under construction")
	
	# Load the world
	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "Construction: world loaded back from file")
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
		
		assert_fn.call(loaded_turbine_uid >= 0, "Construction: found loaded wind_turbine")
		
		# Verify construction state is preserved
		assert_fn.call(loaded_turbine_data.has("unfinished"), "Construction: loaded turbine has unfinished field")
		assert_fn.call(loaded_turbine_data.has("construction_months_left"), "Construction: loaded turbine has construction_months_left field")
		assert_fn.call(loaded_turbine_data.get("unfinished", false), "Construction: loaded turbine is still unfinished")
		assert_fn.call(int(loaded_turbine_data.get("construction_months_left", 0)) > 0, "Construction: loaded turbine still has construction months left")
		
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	
	print("All construction animation save/load tests passed!")