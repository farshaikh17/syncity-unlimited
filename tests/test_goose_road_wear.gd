class_name TestGooseRoadWear
extends RefCounted

## Tests for sim/road_wear.gd: step_month, step_day, clear, apply.

static func run(assert_fn: Callable) -> void:
	var wear: RoadWear = RoadWear.new()

	var w: SimWorld = SimWorld.new(42, 32, 32)
	w.terrain.heights.fill(2.0)
	w.funds = 1000000
	w.milestones.enforce_unlocks = false

	# Place a straight road in the interior.
	w.command_bus.place_road(Vector2i(5, 10), Vector2i(15, 10), "road")
	var rg: RoadGraph = w.road_graph

	# Empty world: no roads to wear, step_month returns 0.
	var empty: SimWorld = SimWorld.new(42, 32, 32)
	assert_fn.call(wear.step_month(empty) == 0, "Road wear: step_month on empty world returns 0")

	# With road_wear on, step_month runs and returns a cost.
	var cost: int = wear.step_month(w)
	assert_fn.call(cost >= 0, "Road wear: step_month returns a non-negative cost")

	# apply sets wear_minutes on edges that have worn tiles.
	wear.worn[Vector2i(10, 10)] = 0
	wear.apply(rg)
	var edge_id: int = rg.get_edge_for_tile(Vector2i(10, 10))
	assert_fn.call(edge_id >= 0, "Road wear: road edge found at (10,10)")
	assert_fn.call(rg.edges[edge_id].has("wear_minutes"), "Road wear: apply sets wear_minutes on worn edge")
	assert_fn.call(float(rg.edges[edge_id]["wear_minutes"]) > 0, "Road wear: wear_minutes is positive after apply")

	# step_day clears accidents one day at a time.
	wear.accidents[Vector2i(10, 10)] = 3
	wear.step_day(w)
	assert_fn.call(wear.accidents.has(Vector2i(10, 10)), "Road wear: accident remains after 1 day")
	wear.step_day(w)
	wear.step_day(w)
	assert_fn.call(not wear.accidents.has(Vector2i(10, 10)), "Road wear: accident cleared after 3 days")

	# clear removes worn and accidents.
	wear.worn[Vector2i(11, 10)] = 1
	wear.accidents[Vector2i(11, 10)] = 5
	wear.clear(w)
	assert_fn.call(wear.worn.is_empty(), "Road wear: clear empties worn")
	assert_fn.call(wear.accidents.is_empty(), "Road wear: clear empties accidents")

	# Road wear off: step_month returns 0.
	w.options.road_wear = false
	assert_fn.call(wear.step_month(w) == 0, "Road wear: step_month returns 0 when road_wear is off")

