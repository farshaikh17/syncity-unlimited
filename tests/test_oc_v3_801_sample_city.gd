class_name TestOcV3_801SampleCity
extends RefCounted
## V3-801: the first sample city, residential (release).
## Builds a residential city through the command bus, saves it, loads it back,
## runs 12 months and verifies people live in it. Mirrors tools/sample_city.gd.


static func run(assert_fn: Callable) -> void:
	_test_residential_sample_city_loads_and_runs(assert_fn)


## A residential city built through the command bus saves, loads and keeps
## people after 12 months.
static func _test_residential_sample_city_loads_and_runs(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 256, 256)
	world.terrain.heights.fill(2.0)
	world.milestones.unlock_all()

	# Main road spine
	world.command_bus.place_road(Vector2i(20, 20), Vector2i(84, 20), "road")
	world.command_bus.place_road(Vector2i(52, 20), Vector2i(52, 68), "road")

	# Power and water
	world.command_bus.place_service(Vector2i(30, 28), "wind_turbine")
	world.command_bus.place_service(Vector2i(32, 28), "water_tower")

	# Residential zones along the roads
	world.command_bus.zone_area(Rect2i(2, 2, 28, 6), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(34, 2, 28, 6), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(2, 10, 28, 6), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(34, 10, 28, 6), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(2, 18, 28, 6), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(34, 18, 28, 6), Zones.Type.RESIDENTIAL_LOW)

	world.tick(120)

	var hash_before: String = world.state_hash()
	var path: String = "user://sample_residential_test.city"
	assert_fn.call(SaveLoad.save_to_file(world, path), "Sample city saves to a file")

	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "Sample city loads from a file")
	if loaded != null:
		assert_fn.call(loaded.state_hash() == hash_before, "Loaded city preserves state_hash()")
		assert_fn.call(loaded.city_name == "New City", "Loaded city has a name")
		# Run 12 months and verify people live in the city
		loaded.tick(360)
		assert_fn.call(loaded.demand_model.pop_total > 0, "City has people after 12 months (%d)" % loaded.demand_model.pop_total)
		assert_fn.call(not loaded.budget.bankruptcy_triggered, "City is not bankrupt after 12 months")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
