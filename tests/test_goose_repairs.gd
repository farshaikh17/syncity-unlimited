class_name TestGooseRepairs
extends RefCounted

## Tests for sim/repairs.gd: break_road, step_day, is_hole, count, total_cost.

static func run(assert_fn: Callable) -> void:
	var crews: RepairCrews = RepairCrews.new()

	var w: SimWorld = SimWorld.new(42, 32, 32)
	w.terrain.heights.fill(2.0)
	w.funds = 1000000
	w.milestones.enforce_unlocks = false

	# Place a straight road in the interior.
	w.command_bus.place_road(Vector2i(5, 10), Vector2i(15, 10), "road")

	var tile: Vector2i = Vector2i(10, 10)
	assert_fn.call(w.road_graph.has_road(tile), "Repairs: road tile exists at (10,10)")

	# break_road on a plain road tile succeeds.
	assert_fn.call(crews.break_road(w, tile, 5), "Repairs: break_road breaks a plain road tile")
	assert_fn.call(crews.is_hole(w, tile), "Repairs: is_hole true right after break_road")
	assert_fn.call(crews.count("road") == 1, "Repairs: count road jobs is 1")
	assert_fn.call(crews.total_cost() > 0, "Repairs: total_cost is positive after a break")

	# break_road on a boundary tile is refused.
	assert_fn.call(not crews.break_road(w, Vector2i(0, 10), 5), "Repairs: break_road refuses a boundary tile")
	# break_road on a tile with no road is refused.
	assert_fn.call(not crews.break_road(w, Vector2i(10, 20), 5), "Repairs: break_road refuses a tile without road")

	# step_day runs for 5 days until the road is repaired.
	var i: int = 0
	while i < 5:
		crews.step_day(w)
		i += 1
	assert_fn.call(i == 5, "Repairs: step_day runs for 5 days")
	assert_fn.call(not crews.is_hole(w, tile), "Repairs: road is repaired after days run out")
	assert_fn.call(crews.count("road") == 0, "Repairs: no road jobs left after repair")
	assert_fn.call(crews.total_cost() == 0, "Repairs: total_cost is 0 when no jobs remain")

	# Empty world: step_day on no jobs returns 0.
	var empty: SimWorld = SimWorld.new(42, 32, 32)
	assert_fn.call(crews.step_day(empty) == 0, "Repairs: step_day on empty world returns 0")
	assert_fn.call(crews.count("road") == 0, "Repairs: count road jobs is 0 on empty world")
	assert_fn.call(crews.total_cost() == 0, "Repairs: total_cost is 0 on empty world")

