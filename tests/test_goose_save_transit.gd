class_name TestGooseSaveTransit
extends RefCounted
## Saving test V3-766: transit lines survive a save -> load round trip.
## Build a road and transit lines (bus, metro) through the command bus, save, load into a new
## world, and check the lines are still there with their mode and stops.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.milestones.enforce_unlocks = false
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	world.command_bus.place_road(Vector2i(2, 10), Vector2i(20, 10), "road")
	assert_fn.call(world.command_bus.build_transit_line("bus", [Vector2i(4, 10), Vector2i(16, 10)], 2, "Line 1"), "SaveTest: bus line placed")
	world.tick(60)

	var path: String = "user://test_goose_save_transit.city"
	assert_fn.call(SaveLoad.save_to_file(world, path), "SaveTest: city saved to file")

	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "SaveTest: city loaded back from file")
	if loaded != null:
		assert_fn.call(loaded.transit.lines.size() == 1, "SaveTest: one transit line survived the load: %d" % loaded.transit.lines.size())
		var line: Dictionary = loaded.transit.lines.get(1, {}) as Dictionary
		assert_fn.call(line.has("mode") and str(line.get("mode")) == "bus", "SaveTest: the loaded line is still a bus line")
		var stops: Array = line.get("stops", []) as Array
		assert_fn.call(stops.has(Vector2i(4, 10)) and stops.has(Vector2i(16, 10)), "SaveTest: the line's stops are still there after load")
		assert_fn.call(int(loaded.transit.next_line_id) == 2, "SaveTest: the next line id is preserved after load")
		assert_fn.call(loaded.state_hash() == world.state_hash(), "SaveTest: loaded city keeps the same state hash")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
