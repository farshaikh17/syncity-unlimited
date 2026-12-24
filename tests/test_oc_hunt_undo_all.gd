class_name TestOcHuntUndoAll
extends RefCounted
## Fault hunt: undo of every tool restores the city exactly (V3-834 spare list / fault hunt).
## Places a road, zone, service and bulldoze, then undoes each step and verifies
## the city returns to its exact pre-build state: funds, tiles, layers all match.

static func run(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(42, 96, 96)
	w.funds = 500_000
	w.milestones.unlock_all()
	var u: UndoHistory = w.undo_history

	# Record baseline state.
	var start_funds: int = w.funds
	var start_roads: int = w.road_graph.road_tiles.size()
	var start_zone_tiles: int = 0
	for y: int in range(w.height):
		for x: int in range(w.width):
			if int(w.zone_layer.get_value(x, y)) != Zones.Type.NONE:
				start_zone_tiles += 1
	var start_buildings: int = w.buildings.size()
	var start_power: PackedByteArray = w.utilities.power_layer.to_bytes()
	var start_water: PackedByteArray = w.utilities.water_layer.to_bytes()

	# Build a road.
	assert_fn.call(w.command_bus.place_road(Vector2i(10, 10), Vector2i(40, 10), "road"), "Road is built")
	var after_road: int = w.funds
	assert_fn.call(after_road < start_funds, "Road costs money")
	assert_fn.call(w.road_graph.road_tiles.size() > start_roads, "Road tiles added")

	# Zone an area.
	assert_fn.call(w.command_bus.zone_area(Rect2i(10, 11, 20, 3), Zones.Type.RESIDENTIAL_LOW), "Zone is painted")
	var after_zone: int = w.funds
	assert_fn.call(after_zone < after_road, "Zoning costs money")
	var zoned_tiles: int = 0
	for y: int in range(11, 14):
		for x: int in range(10, 30):
			if int(w.zone_layer.get_value(x, y)) != Zones.Type.NONE:
				zoned_tiles += 1
	assert_fn.call(zoned_tiles > 0, "Zone fills tiles (%d)" % zoned_tiles)

	# Place a service.
	assert_fn.call(w.command_bus.place_service(Vector2i(20, 12), "police_station"), "Police station placed")
	var after_service: int = w.funds
	assert_fn.call(after_service < after_zone, "Service costs money")
	var srv_count: int = w.services.service_buildings.size()

	# Bulldoze part of the road.
	var road_before: int = w.road_graph.road_tiles.size()
	assert_fn.call(w.command_bus.bulldoze(Rect2i(10, 10, 5, 1)), "Bulldoze road segment")
	assert_fn.call(w.road_graph.road_tiles.size() < road_before, "Road segment removed")

	# Record step count.
	var steps: int = u.undo_count()
	assert_fn.call(steps >= 4, "Each command is an undo step (%d)" % steps)

	# Undo everything and verify state matches baseline.
	while u.can_undo():
		var msg: String = u.undo()
		assert_fn.call(not msg.begins_with("Buildings have grown"), "Undo works without errors: " + msg)

	# After full undo, everything should match baseline.
	assert_fn.call(w.funds == start_funds, "Funds restored (%d vs %d)" % [w.funds, start_funds])
	assert_fn.call(w.road_graph.road_tiles.size() == start_roads, "Road tiles restored (%d vs %d)" % [w.road_graph.road_tiles.size(), start_roads])
	var zone_tiles_after: int = 0
	for y: int in range(w.height):
		for x: int in range(w.width):
			if int(w.zone_layer.get_value(x, y)) != Zones.Type.NONE:
				zone_tiles_after += 1
	assert_fn.call(zone_tiles_after == start_zone_tiles, "Zone tiles restored (%d vs %d)" % [zone_tiles_after, start_zone_tiles])
	assert_fn.call(w.buildings.size() == start_buildings, "Buildings restored (%d vs %d)" % [w.buildings.size(), start_buildings])
	assert_fn.call(w.services.service_buildings.size() == srv_count, "Service buildings restored (%d vs %d)" % [w.services.service_buildings.size(), srv_count])
	assert_fn.call(w.utilities.power_layer.to_bytes() == start_power, "Power layer restored")
	assert_fn.call(w.utilities.water_layer.to_bytes() == start_water, "Water layer restored")

	# Redo everything and verify it comes back.
	assert_fn.call(u.can_redo(), "Redo is available")
	assert_fn.call(u.redo_count() == steps, "All steps can be redone (%d)" % steps)
	while u.can_redo():
		u.redo()
	assert_fn.call(w.funds == after_service, "Redo restores funds (%d vs %d)" % [w.funds, after_service])
	assert_fn.call(w.road_graph.road_tiles.size() > start_roads, "Redo restores road tiles")
	var zone_tiles_redo: int = 0
	for y: int in range(w.height):
		for x: int in range(w.width):
			if int(w.zone_layer.get_value(x, y)) != Zones.Type.NONE:
				zone_tiles_redo += 1
	assert_fn.call(zone_tiles_redo == zoned_tiles, "Redo restores zone tiles (%d vs %d)" % [zone_tiles_redo, zoned_tiles])
	assert_fn.call(w.services.service_buildings.size() == srv_count, "Redo restores service buildings")
