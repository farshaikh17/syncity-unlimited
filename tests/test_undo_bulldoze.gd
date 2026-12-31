class_name TestUndoBulldoze
extends RefCounted
## Bulldoze undo: Ctrl+Z takes back a bulldoze whole - roads, zones, services,
## utilities and grown buildings, with the money - and Ctrl+Y redoes it.


static func run(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(5, 96, 96)
	w.terrain.heights.fill(2.0)
	w.funds = 100_000
	w.milestones.unlock_all()
	var u: UndoHistory = w.undo_history

	# A street with a zoned block, a grown home, a service and a utility on it.
	assert_fn.call(w.command_bus.place_road(Vector2i(10, 20), Vector2i(20, 20), "street"), "A street is built")
	assert_fn.call(w.command_bus.zone_area(Rect2i(10, 21, 4, 2), Zones.Type.RESIDENTIAL_LOW), "A zone is painted")
	var lot: Dictionary = w.lot_subdivider.get_lot_at(11, 21)
	assert_fn.call(lot != {} and lot.has("id"), "The zone made a lot")
	var bid: int = w.spawn_building(int(lot["id"]), w.building_registry.get_def("res_l_t1_2x2"))
	assert_fn.call(bid >= 0, "A home grew on the zone")
	assert_fn.call(w.command_bus.place_service(Vector2i(12, 18), "police_station"), "A police station stands beside the road")
	assert_fn.call(w.command_bus.place_service(Vector2i(15, 18), "wind_turbine"), "A wind turbine stands beside the road")

	var funds_before: int = w.funds
	assert_fn.call(funds_before < 100_000, "Building the street, service and turbine cost money")

	# Bulldoze the whole block: road, zone, home, service and turbine.
	var steps_before: int = u.undo_count()
	assert_fn.call(w.command_bus.bulldoze(Rect2i(10, 18, 11, 5)), "Bulldoze clears the block")
	assert_fn.call(w.road_graph.road_tiles.size() == 0, "The road is gone")
	assert_fn.call(int(w.zone_layer.get_value(11, 21)) == Zones.Type.NONE, "The zone is gone")
	assert_fn.call(w.get_building_at(11, 21).is_empty(), "The home is gone")
	assert_fn.call(w.services.tile_to_service[18 * 96 + 12] < 0, "The police station is gone")
	assert_fn.call(w.utilities.tile_to_utility[18 * 96 + 15] < 0, "The wind turbine is gone")
	assert_fn.call(u.undo_count() == steps_before + 1, "The bulldoze is one undo step")

	var funds_after_bulldoze: int = w.funds

	# Ctrl+Z brings it all back, with the money.
	var msg: String = u.undo()
	assert_fn.call(not msg.begins_with("Buildings have grown"), "Undo works: " + msg)
	assert_fn.call(w.road_graph.road_tiles.size() > 0, "Undo restores the road")
	assert_fn.call(int(w.zone_layer.get_value(11, 21)) == Zones.Type.RESIDENTIAL_LOW, "Undo restores the zone")
	assert_fn.call(w.get_building_at(11, 21).has("id"), "Undo restores the grown home")
	assert_fn.call(w.services.tile_to_service[18 * 96 + 12] >= 0, "Undo restores the police station")
	assert_fn.call(w.utilities.tile_to_utility[18 * 96 + 15] >= 0, "Undo restores the wind turbine")
	assert_fn.call(w.funds == funds_after_bulldoze, "Undo gives the money back")
	assert_fn.call(u.can_redo() and u.redo_count() == 1, "The undone bulldoze can be redone")

	# Ctrl+Y takes it all away again.
	assert_fn.call(u.redo().begins_with("Did the"), "Redo takes the bulldoze again")
	assert_fn.call(w.road_graph.road_tiles.size() == 0, "Redo clears the road again")
	assert_fn.call(int(w.zone_layer.get_value(11, 21)) == Zones.Type.NONE, "Redo clears the zone again")
	assert_fn.call(w.get_building_at(11, 21).is_empty(), "Redo removes the home again")
	assert_fn.call(w.services.tile_to_service[18 * 96 + 12] < 0, "Redo removes the police station again")
	assert_fn.call(u.undo_count() == steps_before + 1, "Redo leaves the bulldoze able to be undone again")

	# A bulldoze of empty land changes nothing and is not a step.
	var empty_before: int = u.undo_count()
	assert_fn.call(not w.command_bus.bulldoze(Rect2i(80, 80, 2, 2)), "Bulldozing empty land does nothing")
	assert_fn.call(u.undo_count() == empty_before, "Bulldozing empty land is not an undo step")
