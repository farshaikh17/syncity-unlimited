class_name TestZoneChanges
extends RefCounted


static func run(check: Callable) -> void:
	for occupied: bool in [false, true]:
		_check_changes(check, occupied)
	_check_redevelopment(check)


static func _world() -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.funds = 300000
	world.terrain.heights.fill(12.0)
	world.milestones.unlock_all()
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(39, 10), "street")
	world.command_bus.place_service(Vector2i(8, 11), "coal_plant")
	world.command_bus.place_service(Vector2i(12, 11), "water_tower")
	world.command_bus.place_service(Vector2i(14, 11), "water_pipe")
	world.command_bus.place_service(Vector2i(15, 11), "power_line")
	return world


static func _check_changes(check: Callable, occupied: bool) -> void:
	var world: SimWorld = _world()
	var tile: Vector2i = Vector2i(19, 11)
	var area: Rect2i = Rect2i(tile, Vector2i(2, 2))
	world.command_bus.zone_area(area, Zones.Type.RESIDENTIAL_MEDIUM)
	var lot: Dictionary = world.lot_subdivider.get_lot_at(tile.x, tile.y)
	var bid: int = -1
	if occupied:
		bid = world.spawn_building(int(lot["id"]), world.building_registry.get_def("res_l_t1_2x2"))
		check.call(bid >= 0, "The occupied fixture has a standing house")
	var roads: Dictionary = world.road_graph.road_tiles.duplicate()
	var water: PackedByteArray = world.utilities.water_pipes.raw_bytes().duplicate()
	var power: PackedByteArray = world.utilities.power_lines.raw_bytes().duplicate()
	var utilities: int = world.utilities.utility_buildings.size()
	for zone: int in [Zones.Type.RESIDENTIAL_HIGH, Zones.Type.RESIDENTIAL_LOW, Zones.Type.COMMERCIAL_LOW, Zones.Type.NONE]:
		var label: String = "zone %d (occupied %s)" % [zone, occupied]
		var rect: Rect2i = area if zone != Zones.Type.NONE else Rect2i(4, 10, 35, 3)
		check.call(world.command_bus.zone_area(rect, zone, true), "Paint " + label)
		check.call(int(world.zone_layer.get_value(tile.x, tile.y)) == zone, "The new zoning is visible for " + label)
		var retained: Dictionary = world.get_building_at(tile.x, tile.y)
		check.call(int(retained.get("id", -1)) == bid, "The existing building is preserved for " + label)
		world.undo_history.undo()
		check.call(int(world.zone_layer.get_value(tile.x, tile.y)) == Zones.Type.RESIDENTIAL_MEDIUM
			and int(world.get_building_at(tile.x, tile.y).get("id", -1)) == bid, "Undo restores " + label)
		world.undo_history.redo()
		check.call(int(world.zone_layer.get_value(tile.x, tile.y)) == zone, "Redo restores " + label)
		world.undo_history.undo()
	check.call(world.road_graph.road_tiles == roads and world.utilities.water_pipes.raw_bytes() == water
		and world.utilities.power_lines.raw_bytes() == power and world.utilities.utility_buildings.size() == utilities,
		"De-zoning and re-zoning preserve roads, pipes, power lines and utilities")
	if occupied:
		world.command_bus.zone_area(area, Zones.Type.NONE)
		var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
		check.call(int(loaded.get_building_at(tile.x, tile.y).get("id", -1)) == bid, "A de-zoned house survives a save and reload")
		check.call(loaded.command_bus.bulldoze(area) and loaded.get_building_at(tile.x, tile.y).is_empty(),
			"The bulldozer can remove a building after de-zoning")


static func _check_redevelopment(check: Callable) -> void:
	var world: SimWorld = _world()
	var tile: Vector2i = Vector2i(19, 11)
	var area: Rect2i = Rect2i(tile, Vector2i(3, 3))
	world.command_bus.zone_area(area, Zones.Type.RESIDENTIAL_LOW)
	var lot: Dictionary = world.lot_subdivider.get_lot_at(tile.x, tile.y)
	var bid: int = world.spawn_building(int(lot["id"]), world.building_registry.get_def("res_l_t1_2x2"))
	world.command_bus.zone_area(area, Zones.Type.RESIDENTIAL_HIGH)
	world.demand_model.pop_total = 200000
	world.cheats.set_flag(world, "high_demand", true)
	world.desirability_r_layer.fill(100.0)
	var candidates: Array[int] = [int(lot["id"])]
	for attempt: int in range(12):
		if GrowthSystem.grow_lots(world, candidates, 0, 1):
			break
	var grown: Dictionary = world.get_building_at(tile.x, tile.y)
	check.call(int(grown.get("id", -1)) != bid and int(grown.get("density", 0)) > 1,
		"The live growth path replaces a house with a denser building")
