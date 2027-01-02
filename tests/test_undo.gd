class_name TestUndo
extends RefCounted
## Undo gives the money back and leaves the city as it was; redo builds it again.


static func run(assert_fn: Callable) -> void:
	_test_conduit_undo(assert_fn)
	var w: SimWorld = SimWorld.new(21, 96, 96)
	w.funds = 200_000
	w.milestones.unlock_all()
	var u: UndoHistory = w.undo_history
	assert_fn.call(not u.can_undo() and u.undo() == "Nothing to undo", "A new city has nothing to undo")
	var start_funds: int = w.funds
	assert_fn.call(w.command_bus.place_road(Vector2i(10, 10), Vector2i(30, 10), "street"), "A road is built")
	var after_road: int = w.funds
	var road_count: int = w.road_graph.road_tiles.size()
	assert_fn.call(after_road < start_funds and road_count > 0 and u.can_undo(), "The road costs money and can be undone")
	assert_fn.call(w.command_bus.zone_area(Rect2i(10, 11, 8, 3), Zones.Type.RESIDENTIAL_LOW), "A zone is made")
	var zoned: int = 0
	for y: int in range(11, 14):
		for x: int in range(10, 18):
			if int(w.zone_layer.get_value(x, y)) == Zones.Type.RESIDENTIAL_LOW:
				zoned += 1
	assert_fn.call(zoned > 0, "The zone fills land (%d tiles)" % zoned)
	assert_fn.call(w.command_bus.place_service(Vector2i(12, 8), "police_station"), "A service is placed beside the road")
	var steps: int = u.undo_count()
	assert_fn.call(steps >= 2, "Each build is one step (%d)" % steps)
	while u.can_undo():
		var msg: String = u.undo()
		assert_fn.call(not msg.begins_with("Buildings have grown"), "Undo works: " + msg)
		if msg.begins_with("Buildings have grown"):
			break
	var left: int = 0
	for y: int in range(11, 14):
		for x: int in range(10, 18):
			if int(w.zone_layer.get_value(x, y)) != Zones.Type.NONE:
				left += 1
	assert_fn.call(left == 0, "Undo removes the zone")
	assert_fn.call(w.road_graph.road_tiles.size() == 0, "Undo removes the road (%d left)" % w.road_graph.road_tiles.size())
	assert_fn.call(w.funds == start_funds, "Undo gives every dollar back (%d vs %d)" % [w.funds, start_funds])
	assert_fn.call(u.can_redo() and u.redo_count() == steps, "Every undone step can be redone")
	while u.can_redo():
		u.redo()
	assert_fn.call(w.road_graph.road_tiles.size() == road_count, "Redo builds the road again")
	assert_fn.call(w.funds <= after_road, "Redo spends the money again")
	# A new build clears what could be redone.
	u.undo()
	w.command_bus.place_road(Vector2i(50, 50), Vector2i(60, 50), "street")
	assert_fn.call(not u.can_redo(), "A new build ends redo")
	# Bulldozing is part of undo and takes back what it removes.
	var before_steps: int = u.undo_count()
	var road_tiles_before: int = w.road_graph.road_tiles.size()
	assert_fn.call(w.command_bus.bulldoze(Rect2i(50, 50, 3, 1)), "Bulldozing removes the road tiles")
	assert_fn.call(w.road_graph.road_tiles.size() < road_tiles_before, "Bulldozing cleared road tiles")
	assert_fn.call(u.undo_count() == before_steps + 1, "Bulldozing is an undo step")
	u.undo()
	assert_fn.call(w.road_graph.road_tiles.size() == road_tiles_before, "Undo takes the bulldoze back and restores the road")
	assert_fn.call(u.can_redo() and u.redo_count() >= 1, "The undone bulldoze can be redone")
	# Fifty steps at most.
	w.funds = 100_000_000
	for i: int in range(60):
		w.command_bus.place_road(Vector2i(5, 70 + (i % 20)), Vector2i(6, 70 + (i % 20)), "street")
	assert_fn.call(u.undo_count() <= UndoHistory.MAX_STEPS, "History is capped (%d)" % u.undo_count())
	var bar: UndoBar = UndoBar.new()
	bar.setup(w)
	assert_fn.call(bar._undo_btn != null and not bar._undo_btn.disabled, "The Undo button is ready when there is something to undo")
	bar.free()

	# Upgrading a street to an avenue is undone too, and a line that only upgrades is a step of its own.
	var w2: SimWorld = SimWorld.new(21, 96, 96)
	w2.milestones.unlock_all()
	var u2: UndoHistory = w2.undo_history
	w2.funds = 1_000_000
	w2.command_bus.place_road(Vector2i(10, 10), Vector2i(30, 10), "street")
	var funds_street: int = w2.funds
	var steps_street: int = u2.undo_count()
	assert_fn.call(w2.command_bus.place_road(Vector2i(10, 10), Vector2i(30, 10), "avenue"), "The street is upgraded to an avenue")
	assert_fn.call(w2.road_graph.get_road_type(Vector2i(15, 10)) == "avenue" and u2.undo_count() == steps_street + 1, "An upgrade alone is an undo step")
	u2.undo()
	assert_fn.call(w2.road_graph.get_road_type(Vector2i(15, 10)) == "street" and w2.funds == funds_street, "Undo turns the avenue back into a street and returns the price")
	w2.command_bus.place_road(Vector2i(20, 5), Vector2i(20, 15), "avenue")
	assert_fn.call(w2.road_graph.get_road_type(Vector2i(20, 10)) == "avenue", "A new avenue crosses the street")
	u2.undo()
	assert_fn.call(w2.road_graph.get_road_type(Vector2i(20, 10)) == "street" and not w2.road_graph.road_tiles.has(Vector2i(20, 6)), "Undo keeps the old street at the crossing and removes the new tiles")


	# Waterfront undo restores the whole waterfront state, not just its tiles.
	# Exercise the real command history signals with a deterministic placement handler.
	var shore := SimWorld.new(21, 16, 16)
	shore.waterfront.layer.set_value(1, 1, WaterfrontSystem.BEACH)
	shore.waterfront.upkeep_per_month = 2
	shore.command_bus.register_handler(CommandBus.CommandType.WATERFRONT, func(payload: Dictionary) -> bool:
		var tile: Vector2i = payload["tile"]
		var kind: int = int(payload["kind"])
		shore.waterfront.layer.set_value(tile.x, tile.y, kind)
		shore.waterfront.upkeep_per_month += int(WaterfrontSystem.UPKEEP[kind])
		shore.funds -= int(WaterfrontSystem.COST[kind])
		shore.services_changed.emit()
		return true)
	var refreshes: Array[int] = []
	shore.services_changed.connect(func() -> void: refreshes.append(1))
	var shore_funds: int = shore.funds
	assert_fn.call(shore.command_bus.place_waterfront(Vector2i(2, 2), WaterfrontSystem.PIER), "Waterfront placement enters history")
	var before_undo_refresh: int = refreshes.size()
	shore.undo_history.undo()
	assert_fn.call(shore.waterfront.kind_at(Vector2i(2, 2)) == WaterfrontSystem.NONE and shore.waterfront.kind_at(Vector2i(1, 1)) == WaterfrontSystem.BEACH, "Undo restores only the new waterfront tile")
	assert_fn.call(shore.waterfront.upkeep_per_month == 2 and shore.funds == shore_funds, "Undo restores waterfront upkeep and funds")
	assert_fn.call(refreshes.size() > before_undo_refresh, "Undo notifies waterfront visual listeners")
	shore.undo_history.redo()
	assert_fn.call(shore.waterfront.upkeep_per_month == 72, "Redo restores pier upkeep once")


	# Bulldozing a grown home and hospital must restore simulation bookkeeping.
	var city := SimWorld.new(42, 48, 48)
	city.terrain.heights.fill(2.0)
	city.milestones.unlock_all()
	city.funds = 1_000_000
	city.command_bus.place_road(Vector2i(2, 5), Vector2i(30, 5), "street")
	city.command_bus.zone_area(Rect2i(6, 6, 4, 2), Zones.Type.RESIDENTIAL_LOW)
	var home_lot: Dictionary = city.lot_subdivider.get_lot_at(6, 6)
	var home_id: int = city.spawn_building(int(home_lot["id"]), city.building_registry.get_def("res_l_t1_2x2"))
	city.demand_model.recompute(city.buildings, city.tuning)
	var people: int = city.demand_model.pop_total
	assert_fn.call(people > 0 and home_id >= 0, "Bulldoze fixture has an occupied home")
	assert_fn.call(city.command_bus.bulldoze(Rect2i(6, 6, 2, 2)) and not city.buildings.has(home_id), "Bulldoze removes the grown home")
	city.undo_history.undo()
	assert_fn.call(city.buildings.has(home_id) and city.demand_model.pop_total == people, "Undo restores population immediately")
	var restored_home: Dictionary = city.buildings.get(home_id, {})
	assert_fn.call(not restored_home.has("_lot") and not restored_home.has("_lot_tiles"), "Undo metadata stays out of the live building dictionary")

	assert_fn.call(city.command_bus.place_service(Vector2i(16, 6), "hospital"), "Hospital is available to bulldoze")
	var hospital_id: int = int(city.services.tile_to_service[6 * city.width + 16])
	var hospital: HospitalGrowth = city.hospital_growth.get_hospital(hospital_id)
	assert_fn.call(hospital != null, "Hospital starts with registered growth state")
	if hospital != null:
		var upgrading: Dictionary = hospital.start_upgrade(100_000, 100)
		assert_fn.call(bool(upgrading["ok"]), "Hospital has an upgrade in progress")
		var remaining: int = hospital.months_remaining()
		assert_fn.call(city.command_bus.bulldoze(Rect2i(16, 6, 1, 1)) and not city.hospital_growth.has_hospital(hospital_id), "Bulldoze removes hospital growth state")
		city.undo_history.undo()
		var recovered: HospitalGrowth = city.hospital_growth.get_hospital(hospital_id)
		assert_fn.call(recovered != null and recovered.is_upgrading() and recovered.months_remaining() == remaining, "Undo restores in-progress hospital upgrade")


static func _test_conduit_undo(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(17, 32, 32)
	world.terrain.heights.fill(2.0)
	world.funds = 100000
	var tile: Vector2i = Vector2i(8, 8)
	var before: int = world.funds
	var built: bool = world.command_bus.place_service(tile, "power_line")
	assert_fn.call(built and world.undo_history.can_undo(), "A power line records an undo step")
	world.undo_history.undo()
	assert_fn.call(world.utilities.power_lines.get_value(tile.x, tile.y) == 0.0 and world.funds == before, "Power line undo refunds and clears the actual grid")
	world.undo_history.redo()
	assert_fn.call(world.utilities.power_lines.get_value(tile.x, tile.y) == 1.0, "Power line redo restores the grid")
	world.command_bus.place_service(tile, "water_pipe")
	var with_both: int = world.funds
	assert_fn.call(world.command_bus.bulldoze(Rect2i(tile, Vector2i.ONE)), "Bulldoze removes both conduits")
	world.undo_history.undo()
	assert_fn.call(world.utilities.power_lines.get_value(tile.x, tile.y) == 1.0 and world.utilities.water_pipes.get_value(tile.x, tile.y) == 1.0 and world.funds == with_both, "Bulldoze undo restores both conduits and exact funds")
