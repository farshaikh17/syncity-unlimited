class_name TestGooseBusLanes
extends RefCounted
## Tests for sim/bus_lanes.gd: plan, apply, stretches.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	var rg: RoadGraph = world.road_graph

	# stretches() with no road at either tile returns an empty array.
	var empty: Array[int] = BusLanes.stretches(rg, Vector2i(5, 5), Vector2i(10, 5))
	assert_fn.call(empty.is_empty(), "Bus lanes: stretches() is empty with no road")

	# Place a boulevard (wide enough for bus lanes) and a street (too narrow).
	world.command_bus.place_road(Vector2i(2, 5), Vector2i(20, 5), "boulevard")
	world.command_bus.place_road(Vector2i(2, 8), Vector2i(20, 8), "street")

	# stretches() from a tile to itself returns its edge when a road is there.
	var same: Array[int] = BusLanes.stretches(rg, Vector2i(5, 5), Vector2i(5, 5))
	assert_fn.call(same.size() == 1, "Bus lanes: stretches() same tile returns one edge")

	# stretches() between two road tiles returns the path edges.
	var path: Array[int] = BusLanes.stretches(rg, Vector2i(5, 5), Vector2i(15, 5))
	assert_fn.call(path.size() > 0, "Bus lanes: stretches() returns edges between two road tiles")

	# plan() on tiles with no road reports a problem.
	var no_road: Dictionary = BusLanes.plan(rg, Vector2i(30, 5), Vector2i(31, 5))
	assert_fn.call(not str(no_road["problem"]).is_empty(), "Bus lanes: plan() reports problem with no road")

	# plan() on a street reports it is too narrow.
	var street_plan: Dictionary = BusLanes.plan(rg, Vector2i(5, 8), Vector2i(15, 8))
	assert_fn.call(str(street_plan["problem"]).find("narrow") >= 0, "Bus lanes: plan() says street too narrow")

	# plan() on a boulevard has no problem and returns edges.
	var blvd_plan: Dictionary = BusLanes.plan(rg, Vector2i(5, 5), Vector2i(15, 5))
	assert_fn.call(str(blvd_plan["problem"]).is_empty(), "Bus lanes: plan() has no problem on boulevard")
	assert_fn.call(blvd_plan.has("edges") and blvd_plan["edges"].size() > 0, "Bus lanes: plan() returns edges on boulevard")

	# apply() on a valid boulevard stretch returns true.
	var result: bool = BusLanes.apply(world, {"from": Vector2i(5, 5), "to": Vector2i(15, 5)})
	assert_fn.call(result, "Bus lanes: apply() returns true on valid boulevard")
