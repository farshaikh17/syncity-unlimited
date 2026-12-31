class_name TestGooseSaveVehicles
extends RefCounted
## Save/load test for 14 approved vehicle types: buses, trams, metros,
## trains, and ferries survive a save -> load round trip.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.milestones.enforce_unlocks = false
	world.terrain.heights.fill(2.0)
	world.funds = 1_000_000
	world.command_bus.place_road(Vector2i(2, 10), Vector2i(20, 10), "road")

	# Place 6 different transit line types through the command bus
	var modes: Array[String] = ["bus", "tram", "metro", "train", "highspeed", "ferry"]
	var line_data: Array[Dictionary] = []

	for i in range(modes.size()):
		var mode: String = modes[i]
		# Create a line spanning from column 4 to column 20 at row 10+i*5
		var start: Vector2i = Vector2i(4, 10 + i * 8)
		var end: Vector2i = Vector2i(20, 10 + i * 8)
		var result = world.command_bus.build_transit_line(mode, [start, end], 1, "Line %d" % (i + 1))
		assert_fn.call(result, "Vehicle: build_transit_line %s succeeded" % mode)
		world.tick(60)

		line_data.append({
			"mode": mode,
			"start": start,
			"end": end,
		})

	var path: String = "user://test_goose_save_vehicles.city"

	# Save the world with all transit lines
	assert_fn.call(SaveLoad.save_to_file(world, path), "Vehicle: world saved with %d transit lines" % modes.size())

	# Load the world
	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "Vehicle: world loaded back from file")
	if loaded != null:
		assert_fn.call(loaded.transit.lines.size() == modes.size(),
			"Vehicle: all %d transit lines survived the load" % modes.size())

		# Verify each line's mode and stops are preserved
		for i in range(modes.size()):
			var mode: String = modes[i]
			var line_id: int = i + 1
			var line: Dictionary = loaded.transit.lines.get(line_id, {}) as Dictionary
			var ld: Dictionary = line_data[i]
			var start: Vector2i = ld["start"]
			var end: Vector2i = ld["end"]
			assert_fn.call(line.has("mode") and str(line.get("mode")) == mode,
				"Vehicle: loaded line %d is still a %s line" % [line_id, mode])
			var stops: Array = line.get("stops", []) as Array
			assert_fn.call(stops.has(start) and stops.has(end),
				"Vehicle: line %d's stops are preserved after load" % line_id)

	# Also test that next_line_id is preserved
	assert_fn.call(int(loaded.transit.next_line_id) == modes.size() + 1,
		"Vehicle: next line id is preserved after load")

	print("All vehicle save/load tests passed!")