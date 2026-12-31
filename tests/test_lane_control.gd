extends SceneTree
## Lanes at junctions: the usual ones, forbidden turns, routes that go round them, what good lanes are worth, undo, saves and changed roads.


func _init() -> void:
	var failed: Array[bool] = [false]
	run(func(ok: bool, text: String) -> void:
		if not ok:
			failed[0] = true
			printerr("[FAIL] ", text)
	)
	quit(1 if failed[0] else 0)


## Two avenues that cross at (20, 20), with a ring of streets round the crossing.
static func _town() -> SimWorld:
	var world: SimWorld = SimWorld.new(7, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	world.milestones.enforce_unlocks = false
	var bus: CommandBus = world.command_bus
	bus.place_road(Vector2i(6, 20), Vector2i(34, 20), "avenue")
	bus.place_road(Vector2i(20, 6), Vector2i(20, 34), "avenue")
	bus.place_road(Vector2i(12, 12), Vector2i(28, 12), "street")
	bus.place_road(Vector2i(12, 12), Vector2i(12, 28), "street")
	bus.place_road(Vector2i(28, 12), Vector2i(28, 28), "street")
	bus.place_road(Vector2i(12, 28), Vector2i(28, 28), "street")
	return world


const MID: Vector2i = Vector2i(20, 20)
const L: int = LaneControl.LEFT
const A: int = LaneControl.AHEAD
const R: int = LaneControl.RIGHT
const RIGHT_ONLY: int = LaneControl.RIGHT


static func run(assert_fn: Callable) -> void:
	_test_usual(assert_fn)
	_test_forbidden_turn(assert_fn)
	_test_better_lanes(assert_fn)
	_test_answers(assert_fn)
	_test_kept(assert_fn)
	_test_commuters_obey(assert_fn)
	_test_window(assert_fn)


static func _test_usual(assert_fn: Callable) -> void:
	var world: SimWorld = _town()
	var rg: RoadGraph = world.road_graph
	var at: Dictionary = LaneControl.arms(rg, MID)
	assert_fn.call(at.size() == 4 and LaneControl.lanes(rg, MID, at, 3) == [L | A, A | R], "An avenue has a lane for left and ahead and one for ahead and right")
	assert_fn.call(LaneControl.out_arm(3, L) == 0 and LaneControl.out_arm(3, R) == 2, "Coming from the west, left is north and right is south")
	assert_fn.call(LaneControl.bans(rg, MID).is_empty(), "The usual lanes forbid nothing")
	assert_fn.call(not world.command_bus.set_lanes(Vector2i(16, 20), [[], [], [], []]), "Only a junction has turning lanes")
	world.command_bus.toggle_bus_lane(Vector2i(16, 20), Vector2i(16, 20))
	assert_fn.call(LaneControl.lanes(rg, MID, LaneControl.arms(rg, MID), 3) == [L | A | R], "A bus lane leaves one lane for cars, which goes every way")


static func _test_forbidden_turn(assert_fn: Callable) -> void:
	var world: SimWorld = _town()
	var rg: RoadGraph = world.road_graph
	var from: Vector2i = Vector2i(16, 20)
	var to: Vector2i = Vector2i(20, 16)
	assert_fn.call((rg.find_shortest_path(from, to)["tiles"] as Array).has(MID), "The short way turns left at the crossing")
	assert_fn.call(world.command_bus.set_lanes(MID, [[], [], [], [A, A | R]]), "Lanes can be set for one road only")
	var round_way: Dictionary = rg.find_shortest_path(from, to)
	assert_fn.call(bool(round_way["reachable"]), "With no left turn there is still a way round")
	assert_fn.call(not _turns(round_way["tiles"] as Array, Vector2i(19, 20), Vector2i(20, 19)), "Nobody turns left there any more")
	assert_fn.call((rg.find_shortest_path(from, Vector2i(24, 20))["tiles"] as Array).size() == 9, "Going ahead is as short as before")
	assert_fn.call((rg.find_shortest_path(from, Vector2i(20, 24))["tiles"] as Array).size() == 9, "So is turning right")
	assert_fn.call((rg.find_shortest_path(to, from)["tiles"] as Array).size() == 9, "And coming back the other way")
	assert_fn.call(world.command_bus.set_lanes(MID, []) and (rg.find_shortest_path(from, to)["tiles"] as Array).size() == 9, "One click gives the usual lanes back")


static func _turns(tiles: Array, a: Vector2i, b: Vector2i) -> bool:
	for i: int in range(1, tiles.size() - 1):
		if tiles[i] == MID and tiles[i - 1] == a and tiles[i + 1] == b:
			return true
	return false


static func _test_better_lanes(assert_fn: Callable) -> void:
	var world: SimWorld = _town()
	var rg: RoadGraph = world.road_graph
	var path: Array[Vector2i] = []
	path.assign(rg.find_shortest_path(Vector2i(16, 20), Vector2i(20, 16))["tiles"] as Array)
	world.traffic.trip_paths = [{"tiles": path, "trips": 1000}] as Array[Dictionary]
	var limit: float = float(rg.junction_info(MID, {})["limit"])
	var best: Array = LaneControl.best(world, MID)
	assert_fn.call((best[3] as Array).has(L), "Where most cars turn left the best lanes give them a lane (%s)" % str(best[3]))
	assert_fn.call(LaneControl.allowed(best[3] as Array) == LaneControl.ALL, "The best lanes still allow every turn")
	world.command_bus.set_lanes(MID, best)
	assert_fn.call(float(rg.junction_info(MID, {})["limit"]) > limit * 1.1, "Better lanes pass more cars")
	world.command_bus.set_lanes(MID, [[], [], [], [A | L, R]])
	var middling: float = float(rg.junction_info(MID, {})["limit"])
	world.command_bus.set_lanes(MID, [[], [], [], [L | A | R, R]])
	assert_fn.call(float(rg.junction_info(MID, {})["limit"]) < middling, "Lanes that do not suit the traffic pass fewer")


## The window says what a click cost, "Best" always answers, and undo takes a lane change back.
static func _test_answers(assert_fn: Callable) -> void:
	var world: SimWorld = _town()
	var rg: RoadGraph = world.road_graph
	var path: Array[Vector2i] = []
	path.assign(rg.find_shortest_path(Vector2i(16, 20), Vector2i(20, 16))["tiles"] as Array)
	world.traffic.trip_paths = [{"tiles": path, "trips": 1000}] as Array[Dictionary]
	var limit: float = float(rg.junction_info(MID, {})["limit"])
	var panel: LanePanel = LanePanel.new()
	panel.setup(world)
	panel.show_junction(MID)
	var steps: int = world.undo_history.undo_count()
	world.command_bus.set_lanes(MID, [[], [], [], [A, A | R]])
	assert_fn.call(panel._summary.text.contains("500 cars a day"), "Forbidding a turn says how many cars must go another way (%s)" % panel._summary.text)
	world.traffic.trip_paths = [] as Array[Dictionary]
	world.command_bus.set_lanes(MID, [[], [], [], [A, R]])
	assert_fn.call(panel._summary.text.contains("500 cars a day"), "And remembers it when they have gone")
	assert_fn.call(world.undo_history.undo_count() == steps + 2, "Lane changes can be undone")
	world.undo_history.undo()
	assert_fn.call(LaneControl.lanes(rg, MID, LaneControl.arms(rg, MID), 3) == [A, A | R], "One at a time")
	var said: String = world.undo_history.undo()
	assert_fn.call(rg.extras.lanes.is_empty() and is_equal_approx(float(rg.junction_info(MID, {})["limit"]), limit), "Back to the usual lanes, with the usual room")
	assert_fn.call(not said.contains("$"), "Without talk of money (%s)" % said)
	panel.use_best()
	assert_fn.call(panel._summary.text.contains("already the best"), "Asking for the best lanes answers when nothing is better")
	panel.free()


static func _test_kept(assert_fn: Callable) -> void:
	var world: SimWorld = _town()
	var rg: RoadGraph = world.road_graph
	world.command_bus.set_lanes(MID, [[], [], [], [A, A | R]])
	var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	assert_fn.call(not loaded.road_graph.may_turn(MID, loaded.road_graph.get_edge_for_tile(Vector2i(16, 20)), loaded.road_graph.get_edge_for_tile(Vector2i(20, 16))), "Forbidden turns survive a save")
	world.command_bus.bulldoze(Rect2i(20, 19, 1, 1))
	assert_fn.call(LaneControl.bans(rg, MID).is_empty(), "When a road at the junction goes, the usual lanes come back")
	assert_fn.call(world.command_bus.place_road(Vector2i(20, 18), Vector2i(20, 20), "avenue"), "The road is built again")
	world.command_bus.bulldoze(Rect2i(20, 20, 1, 1))
	assert_fn.call(rg.extras.lanes.is_empty(), "Bulldozing a junction forgets its lanes")


## The commute search and the route search must agree on forbidden turns.
static func _test_commuters_obey(assert_fn: Callable) -> void:
	var world: SimWorld = _town()
	world.command_bus.set_lanes(MID, [[], [], [], [A, A | R]])
	var rg: RoadGraph = world.road_graph
	var job: Vector2i = Vector2i(20, 16)
	var eid: int = rg.get_edge_for_tile(job)
	var home: Vector2i = Vector2i(16, 20)
	var found: Dictionary = world.traffic._find_open_jobs_ranked(home, 1, {job: 10}, {eid: [job]}, {}, rg, 60.0)
	var hits: Array = found["candidates"] as Array
	assert_fn.call(not hits.is_empty(), "Commuters still reach the job")
	if hits.is_empty():
		return
	var eids: Array[int] = world.traffic._materialize_edges(hits[0] as Dictionary, home, found["prev_node"] as Dictionary, found["prev_edge"] as Dictionary)
	var tiles: Array[Vector2i] = world.traffic._materialize_tiles(hits[0] as Dictionary, home, eids, rg)
	assert_fn.call(tiles[0] == home and tiles[tiles.size() - 1] == job and not _turns(tiles, Vector2i(19, 20), Vector2i(20, 19)), "And do not turn left at the crossing")
	assert_fn.call(absf(float((hits[0] as Dictionary)["minutes"]) - float(rg.find_shortest_path(home, job)["minutes"])) < 0.001, "Both searches find the same journey")


static func _test_window(assert_fn: Callable) -> void:
	var world: SimWorld = _town()
	var rg: RoadGraph = world.road_graph
	var panel: LanePanel = LanePanel.new()
	panel.setup(world)
	panel.show_junction(Vector2i(16, 20))
	assert_fn.call(not panel.get_window_control().visible, "The window opens for junctions only")
	panel.show_junction(MID)
	assert_fn.call(panel.get_window_control().visible, "Clicking a junction opens its lanes")
	var row_count: int = panel._rows.get_child_count()
	panel.change_lane(3, 0)
	assert_fn.call(panel._rows.get_child_count() == row_count, "Changing a lane replaces old controls immediately without duplicate rows")
	assert_fn.call(LaneControl.lanes(rg, MID, LaneControl.arms(rg, MID), 3) == [RIGHT_ONLY, A | R], "A click moves a lane on to its next arrows")
	assert_fn.call(not rg.may_turn(MID, rg.get_edge_for_tile(Vector2i(16, 20)), rg.get_edge_for_tile(Vector2i(20, 16))), "Which can forbid a turn")
	for _i: int in range(6):
		panel.change_lane(3, 0)
	assert_fn.call(LaneControl.bans(rg, MID).is_empty(), "Clicking on goes round to where it began")
	assert_fn.call(rg.extras.lanes.is_empty(), "And the usual lanes are the game's own again")
	world.command_bus.bulldoze(Rect2i(20, 20, 1, 1))
	assert_fn.call(not panel.get_window_control().visible, "The window closes when its junction is gone")
	panel.free()
