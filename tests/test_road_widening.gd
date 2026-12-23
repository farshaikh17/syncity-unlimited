class_name TestRoadWidening
extends RefCounted
## Widening all full roads at once, and traffic counts that stay with their road when roads are built.


static func run(assert_fn: Callable) -> void:
	_test_widen(assert_fn)
	_test_money(assert_fn)
	_test_counts_follow(assert_fn)
	_test_edit_during_a_round(assert_fn)
	_test_panel(assert_fn)


static func _world() -> SimWorld:
	var world: SimWorld = SimWorld.new(5, 48, 48)
	world.terrain.heights.fill(2.0)
	world.milestones.enforce_unlocks = false
	world.funds = 100000
	return world


## Three parallel roads with a cross street at both ends, and cars on them by hand.
static func _town() -> SimWorld:
	var world: SimWorld = _world()
	for y: int in [10, 20, 30]:
		world.command_bus.place_road(Vector2i(5, y), Vector2i(40, y), "road")
	world.command_bus.place_road(Vector2i(5, 10), Vector2i(5, 30), "street")
	world.command_bus.place_road(Vector2i(40, 10), Vector2i(40, 30), "highway")
	world.traffic.edge_volumes.clear()
	_count(world, Vector2i(20, 10), 1900.0)
	_count(world, Vector2i(20, 20), 300.0)
	_count(world, Vector2i(5, 15), 1500.0)
	_count(world, Vector2i(40, 15), 9000.0)
	return world


static func _count(world: SimWorld, tile: Vector2i, cars: float) -> void:
	world.traffic.edge_volumes[world.road_graph.get_edge_for_tile(tile)] = cars


static func _cars(world: SimWorld, tile: Vector2i) -> float:
	return float(world.traffic.edge_volumes.get(world.road_graph.get_edge_for_tile(tile), 0.0))


static func _test_widen(assert_fn: Callable) -> void:
	var world: SimWorld = _town()
	var history: UndoHistory = UndoHistory.new(world)
	var rg: RoadGraph = world.road_graph
	var before: Dictionary = rg.road_tiles.duplicate()
	var state: Dictionary = RoadWidening.state(world)
	assert_fn.call(float(state["full"]) > 0.3 and float(state["delay"]) > 1.2, "A jammed town shows how full it is (%.2f, %.2f)" % [state["full"], state["delay"]])
	assert_fn.call(rg.get_road_type(state["worst"] as Vector2i) == "highway", "The fullest road that cannot be widened is pointed out")
	var plan: Dictionary = RoadWidening.plan(world, world.funds)
	var funds: int = world.funds
	assert_fn.call(int(plan["roads"]) == 2 and world.command_bus.widen_full_roads(), "Two roads are full and get widened (%d)" % int(plan["roads"]))
	assert_fn.call(funds - world.funds == int(plan["cost"]) and int(plan["cost"]) > 0, "It costs what the button says")
	assert_fn.call(rg.get_road_type(Vector2i(20, 10)) == "avenue" and rg.get_road_type(Vector2i(5, 15)) == "avenue", "A street with cars for an avenue becomes an avenue at once")
	assert_fn.call(rg.get_road_type(Vector2i(20, 20)) == "road" and rg.get_road_type(Vector2i(40, 15)) == "highway", "Quiet roads and highways stay as they are")
	assert_fn.call(rg.road_tiles.size() == before.size(), "No new road appears")
	assert_fn.call(not world.command_bus.widen_full_roads() and world.last_action_error != "", "A second time there is nothing left to widen")
	history.undo()
	assert_fn.call(rg.road_tiles == before and world.funds == funds, "One undo takes it all back")


static func _test_money(assert_fn: Callable) -> void:
	var world: SimWorld = _town()
	world.funds = 1900
	var plan: Dictionary = RoadWidening.plan(world, world.funds)
	assert_fn.call(int(plan["roads"]) == 1 and int(plan["left"]) == 1 and int(plan["cost"]) <= 1900, "With little money the fullest road goes first")
	world.funds = 10
	assert_fn.call(not world.command_bus.widen_full_roads() and world.funds == 10, "Without money nothing happens")


static func _test_counts_follow(assert_fn: Callable) -> void:
	var world: SimWorld = _town()
	world.command_bus.place_road(Vector2i(12, 2), Vector2i(12, 25), "street")
	assert_fn.call(_cars(world, Vector2i(8, 10)) == 1900.0 and _cars(world, Vector2i(30, 10)) == 1900.0, "A road cut in two by a new street keeps its cars on both halves")
	assert_fn.call(_cars(world, Vector2i(30, 20)) == 300.0 and _cars(world, Vector2i(40, 15)) == 9000.0 and _cars(world, Vector2i(5, 15)) == 1500.0, "The other roads keep their own cars")
	assert_fn.call(_cars(world, Vector2i(12, 5)) == 0.0, "The new street starts empty")
	world.command_bus.bulldoze(Rect2i(12, 2, 1, 8))
	assert_fn.call(_cars(world, Vector2i(30, 10)) == 1900.0 and _cars(world, Vector2i(30, 20)) == 300.0, "Bulldozing leaves the counts on their roads")


## Homes west, work east. A side street built half way through the month's count must not spoil it.
static func _test_edit_during_a_round(assert_fn: Callable) -> void:
	var totals: Array[float] = []
	for edit: bool in [false, true]:
		var world: SimWorld = _world()
		for y: int in [10, 20, 30]:
			world.command_bus.place_road(Vector2i(5, y), Vector2i(40, y), "road")
		world.command_bus.place_road(Vector2i(5, 10), Vector2i(5, 30), "road")
		world.command_bus.place_road(Vector2i(40, 10), Vector2i(40, 30), "road")
		for i: int in range(24):
			var home: bool = i < 12
			var at: Vector2i = Vector2i(7 + i % 4 if home else 34 + i % 4, 11 + 10 * ((i % 12) / 4))
			world.buildings[i + 1] = {"id": i + 1, "origin": at, "size": Vector2i.ONE, "zone_cat": Zones.Category.RESIDENTIAL if home else Zones.Category.INDUSTRIAL,
				"zone_type": Zones.Type.RESIDENTIAL_LOW if home else Zones.Type.INDUSTRIAL_LOW, "residents": 100 if home else 0, "jobs": 0 if home else 100, "tier": 1, "lot_id": -1}
		var traffic: TrafficSystem = world.traffic
		traffic.dirty = true
		traffic.begin_step_if_dirty(world)
		while traffic.is_preparing():
			traffic.prepare_next(world)
		traffic.step_chunk(world, 8, 0)
		traffic.do_owed()
		if edit:
			world.road_graph.place_road_line(Vector2i(12, 2), Vector2i(12, 8), "street", world.terrain)
			world.road_graph.place_road_line(Vector2i(2, 2), Vector2i(12, 2), "street", world.terrain)
		for n: int in range(200):
			if traffic.step_chunk(world, 8, 0):
				break
			traffic.do_owed()
		totals.append(_cars(world, Vector2i(20, 10)) + _cars(world, Vector2i(20, 20)) + _cars(world, Vector2i(20, 30)))
	assert_fn.call(totals[0] > 0.0 and absf(totals[0] - totals[1]) < 1.0, "A side street built during the count changes nothing on the other roads (%.0f, %.0f)" % [totals[0], totals[1]])


static func _test_panel(assert_fn: Callable) -> void:
	var panel: TrafficPanel = TrafficPanel.new()
	var world: SimWorld = _town()
	panel.setup(world, null)
	panel.toggle_visible()
	assert_fn.call(panel._widen.visible and panel._widen.text.begins_with("Widen 2 full roads, $"), "The Traffic window offers it with the price (%s)" % panel._widen.text)
	panel._widen.pressed.emit()
	assert_fn.call(not panel._widen.visible and world.road_graph.get_road_type(Vector2i(20, 10)) == "avenue", "One click widens them")
	panel.free()
