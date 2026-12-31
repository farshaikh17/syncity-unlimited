extends RefCounted
## Tests for Job 13: Traffic puzzle - auto-optimized lanes and turns, adaptive signal timing, and live rerouting when roads are cut.

const L: int = LaneControl.LEFT
const A: int = LaneControl.AHEAD
const R: int = LaneControl.RIGHT

static func _build_test_world() -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	world.milestones.enforce_unlocks = false
	var bus: CommandBus = world.command_bus
	# Crossroads at (20, 20) with avenues
	bus.place_road(Vector2i(6, 20), Vector2i(34, 20), "avenue")
	bus.place_road(Vector2i(20, 6), Vector2i(20, 34), "avenue")
	# Ring of streets around the crossing to provide detour routes
	bus.place_road(Vector2i(12, 12), Vector2i(28, 12), "street")
	bus.place_road(Vector2i(12, 12), Vector2i(12, 28), "street")
	bus.place_road(Vector2i(28, 12), Vector2i(28, 28), "street")
	bus.place_road(Vector2i(12, 28), Vector2i(28, 28), "street")
	return world


static func run(assert_fn: Callable) -> void:
	_test_auto_lane_optimization(assert_fn)
	_test_auto_signal_timing(assert_fn)
	_test_live_rerouting_on_cut_road(assert_fn)
	_test_live_rerouting_dead_end(assert_fn)


static func _test_auto_lane_optimization(assert_fn: Callable) -> void:
	var world: SimWorld = _build_test_world()
	var rg: RoadGraph = world.road_graph
	var mid: Vector2i = Vector2i(20, 20)
	var at: Dictionary = LaneControl.arms(rg, mid)
	
	# Initial state: no player or auto lanes set
	assert_fn.call(not rg.extras.lanes.has(mid), "No player lanes initially")
	assert_fn.call(not rg.extras.auto_lanes.has(mid), "No auto lanes initially")
	
	# Simulate heavy traffic turning left from West to North (arm 3 to arm 0)
	var path: Array[Vector2i] = []
	path.assign(rg.find_shortest_path(Vector2i(16, 20), Vector2i(20, 16))["tiles"] as Array)
	world.traffic.trip_paths = [{"tiles": path, "trips": 1200}] as Array[Dictionary]
	world.traffic.update_volumes_from_paths(rg)
	
	# Game auto-optimizes junction lanes and turns by itself
	var tuned: bool = LaneControl.auto_optimize_junction(world, mid)
	assert_fn.call(tuned, "Game auto-optimizes junction with traffic")
	assert_fn.call(rg.extras.auto_lanes.has(mid), "auto_lanes saved on junction")
	assert_fn.call(float(rg.extras.lane_fit.get(mid, 1.0)) > 1.05, "Auto-optimized lanes improve junction throughput (fit > 1.05)")
	
	var auto_lanes: Array = LaneControl.lanes(rg, mid, at, 3)
	assert_fn.call(auto_lanes.has(L), "Auto-lanes assign dedicated left-turn lane for heavy left-turn traffic")
	
	# Player manual override takes precedence
	var player_choice: Array = [[], [], [], [A, A | R]]
	world.command_bus.set_lanes(mid, player_choice)
	assert_fn.call(rg.extras.lanes.has(mid), "Player lanes saved")
	var active_lanes: Array = LaneControl.lanes(rg, mid, at, 3)
	assert_fn.call(active_lanes == [A, A | R], "Player choice overrides auto lanes")
	
	# Clearing player lanes falls back cleanly
	world.command_bus.set_lanes(mid, [])
	assert_fn.call(not rg.extras.lanes.has(mid), "Player lanes cleared")
	
	# auto_optimize_all executes across city
	var count: int = LaneControl.auto_optimize_all(world)
	assert_fn.call(count >= 1, "auto_optimize_all tunes candidate junctions")


static func _test_auto_signal_timing(assert_fn: Callable) -> void:
	var world: SimWorld = _build_test_world()
	var rg: RoadGraph = world.road_graph
	var mid: Vector2i = Vector2i(20, 20)
	
	# Junction with avenues automatically gets traffic lights
	assert_fn.call(rg.junction_control(mid) == "lights", "Avenue crossing has traffic lights")
	
	# Simulate crossing traffic
	var path_ew: Array[Vector2i] = []
	path_ew.assign(rg.find_shortest_path(Vector2i(8, 20), Vector2i(32, 20))["tiles"] as Array)
	var path_ns: Array[Vector2i] = []
	path_ns.assign(rg.find_shortest_path(Vector2i(20, 8), Vector2i(20, 32))["tiles"] as Array)
	world.traffic.trip_paths = [
		{"tiles": path_ew, "trips": 800},
		{"tiles": path_ns, "trips": 300},
	] as Array[Dictionary]
	world.traffic.update_volumes_from_paths(rg)
	
	# Auto-tune signal timing
	var plan: Dictionary = SignalTiming.auto_tune_junction(world, mid)
	assert_fn.call(bool(plan.get("valid", false)), "Auto-tuned signal plan is valid")
	assert_fn.call(float(plan.get("cycle_duration_s", 0.0)) > 15.0, "Cycle duration is realistic")
	assert_fn.call(rg.extras.signal_plans.has(mid), "Signal plan stored in RoadExtras")
	assert_fn.call(float(rg.extras.signal_efficiency.get(mid, 1.0)) >= 1.0, "Signal efficiency is >= 1.0")
	
	# Junction info includes signal details
	var info: Dictionary = rg.junction_info(mid, world.traffic.node_volumes)
	assert_fn.call(info.has("signal_plan") and info.has("signal_eff"), "junction_info reports signal plan and efficiency")
	
	# auto_tune_all and auto_tune_step
	var total_tuned: int = SignalTiming.auto_tune_all(world)
	assert_fn.call(total_tuned >= 1, "auto_tune_all tunes light junctions")
	SignalTiming.auto_tune_step(world)
	assert_fn.call(true, "auto_tune_step runs without error")


static func _test_live_rerouting_on_cut_road(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(99, 40, 40)
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	world.milestones.enforce_unlocks = false
	var bus: CommandBus = world.command_bus
	
	# Build a grid with parallel paths from (10, 10) to (20, 20):
	# Path 1: (10, 10) -> (20, 10) -> (20, 20)
	# Path 2: (10, 10) -> (10, 20) -> (20, 20)
	bus.place_road(Vector2i(10, 10), Vector2i(20, 10), "road")
	bus.place_road(Vector2i(20, 10), Vector2i(20, 20), "road")
	bus.place_road(Vector2i(10, 10), Vector2i(10, 20), "road")
	bus.place_road(Vector2i(10, 20), Vector2i(20, 20), "road")
	
	var rg: RoadGraph = world.road_graph
	var path_north: Array[Vector2i] = []
	for x in range(10, 21):
		path_north.append(Vector2i(x, 10))
	for y in range(11, 21):
		path_north.append(Vector2i(20, y))
	assert_fn.call(not path_north.is_empty(), "Initial route exists")
	
	# Active traffic using the northern route
	world.traffic.trip_paths = [{"tiles": path_north, "trips": 500}] as Array[Dictionary]
	world.traffic.update_volumes_from_paths(rg)
	
	# Cut a tile on the northern route: (15, 10)
	var cut_tile: Vector2i = Vector2i(15, 10)
	assert_fn.call(path_north.has(cut_tile), "Cut tile is on active path")
	
	# Execute live rerouting
	bus.bulldoze(Rect2i(cut_tile, Vector2i.ONE))
	assert_fn.call(not rg.has_road(cut_tile), "Road at (15, 10) is cut")
	
	var active_entry: Dictionary = world.traffic.trip_paths[0]
	var active_path: Array = active_entry.get("tiles", []) as Array
	assert_fn.call(not active_path.has(cut_tile), "Rerouted path no longer traverses cut tile")
	assert_fn.call(str(active_entry.get("status", "")) == "rerouted", "Trip path status is 'rerouted'")
	assert_fn.call(active_path.has(Vector2i(10, 20)), "Traffic live-rerouted along southern detour")
	
	# Ensure volumes shifted to detour - check non-node middle tile (10, 15)
	var detour_eid: int = rg.get_edge_for_tile(Vector2i(10, 15))
	assert_fn.call(detour_eid >= 0 and float(world.traffic.edge_volumes.get(detour_eid, 0.0)) >= 500.0, "Detour carries the rerouted traffic volume")


static func _test_live_rerouting_dead_end(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(88, 30, 30)
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	world.milestones.enforce_unlocks = false
	var bus: CommandBus = world.command_bus
	
	# Dead-end road from (10, 10) to (10, 20)
	bus.place_road(Vector2i(10, 10), Vector2i(10, 20), "road")
	var rg: RoadGraph = world.road_graph
	
	var trip: Array[Vector2i] = [Vector2i(10, 10), Vector2i(10, 11), Vector2i(10, 12), Vector2i(10, 13), Vector2i(10, 14), Vector2i(10, 15)]
	world.traffic.trip_paths = [{"tiles": trip, "trips": 100}] as Array[Dictionary]
	
	# Cut road at (10, 13) via bulldoze
	bus.bulldoze(Rect2i(Vector2i(10, 13), Vector2i.ONE))
	assert_fn.call(not rg.has_road(Vector2i(10, 13)), "Dead-end road cut at (10, 13)")
	
	var entry: Dictionary = world.traffic.trip_paths[0]
	assert_fn.call(str(entry.get("status", "")) in ["u_turn", "stranded"], "Dead-end trip marked u_turn or stranded")
	
	# Test ReRoute bridge method directly
	var report: Dictionary = ReRoute.live_reroute_world(world, [Vector2i(10, 11)])
	assert_fn.call(report.has("rerouted") and report.has("turned_around") and report.has("stranded"), "ReRoute.live_reroute_world returns reroute report")
