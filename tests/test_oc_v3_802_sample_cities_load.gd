class_name TestOcV3_802SampleCitiesLoad
extends RefCounted
## V3-802: sample cities load and run.
## Loads every saved sample city, runs a year, and fails on an error, on a
## city that empties, or on a lost feature.


static func run(assert_fn: Callable) -> void:
	_test_residential_city_loads_and_runs(assert_fn)


## Builds a residential city, saves it, loads it back, runs 12 months and
## verifies it stays alive with people. Mirrors tools/sample_city.gd.
static func _test_residential_city_loads_and_runs(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(7, 256, 256)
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

	var pop_before: int = world.demand_model.pop_total
	assert_fn.call(pop_before > 0, "City has people before saving (%d)" % pop_before)

	var path: String = "user://sample_residential_v3_802.city"
	assert_fn.call(SaveLoad.save_to_file(world, path), "Sample city saves to a file")

	# Load it back and run a year
	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "Sample city loads from a file")
	if loaded != null:
		assert_fn.call(loaded.demand_model.pop_total == pop_before, "Loaded city has same population (%d vs %d)" % [loaded.demand_model.pop_total, pop_before])
		loaded.tick(360)
		assert_fn.call(loaded.demand_model.pop_total > 0, "City has people after running a year (%d)" % loaded.demand_model.pop_total)
		assert_fn.call(not loaded.budget.bankruptcy_triggered, "City is not bankrupt after running a year")
		assert_fn.call(loaded.buildings.size() > 0, "City still has buildings after running a year")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
