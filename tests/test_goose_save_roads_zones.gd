class_name TestGooseSaveRoadsZones
extends RefCounted
## Saving test V3-763: roads and zones survive a save -> load round trip.
## Build a road and a zone through the command bus, save, load into a new
## world, and check each is still there.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.milestones.enforce_unlocks = false
	world.terrain.heights.fill(2.0)
	world.funds = 1000000

	# A road along y = 10, then a residential zone right beside it.
	assert_fn.call(world.command_bus.place_road(Vector2i(2, 10), Vector2i(20, 10), "road"), "SaveTest: road placed")
	assert_fn.call(world.command_bus.zone_area(Rect2i(2, 11, 20, 2), Zones.Type.RESIDENTIAL_LOW), "SaveTest: residential zone placed")
	world.tick(30)

	var path: String = "user://test_goose_save_roads_zones.city"
	assert_fn.call(SaveLoad.save_to_file(world, path), "SaveTest: city saved to file")

	var loaded: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(loaded != null, "SaveTest: city loaded back from file")
	if loaded != null:
		# The road tile is still a road after loading.
		assert_fn.call(loaded.road_graph.has_road(Vector2i(10, 10)), "SaveTest: the placed road is still there after load")
		# The zoned tile is still residential after loading.
		assert_fn.call(int(loaded.zone_layer.get_value(10, 11)) == Zones.Type.RESIDENTIAL_LOW, "SaveTest: the zoned tile is still residential after load")
		# The loaded city carries on exactly like the original.
		assert_fn.call(loaded.state_hash() == world.state_hash(), "SaveTest: loaded city keeps the same state hash")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

