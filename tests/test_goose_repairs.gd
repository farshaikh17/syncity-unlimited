class_name TestGooseRepairs
extends RefCounted
## Tests for sim/repairs.gd: break_road, is_hole, count, total_cost, step_day.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)

	# break_road: tile with no road returns false
	assert_fn.call(RepairCrews.break_road(world, Vector2i(5, 5), 5) == false, "Repairs: break_road with no road returns false")

	# count: no jobs on fresh world
	assert_fn.call(RepairCrews.count("road") == 0, "Repairs: count(road) is 0 on fresh world")

	# total_cost: no jobs on fresh world
	assert_fn.call(RepairCrews.total_cost() == 0, "Repairs: total_cost() is 0 on fresh world")

	# step_day: no jobs returns 0
	assert_fn.call(RepairCrews.step_day(world) == 0, "Repairs: step_day returns 0 with no jobs")

	# is_hole: no holes on fresh world
	assert_fn.call(RepairCrews.is_hole(world, Vector2i(5, 5)) == false, "Repairs: is_hole false on fresh world")

	# count: unknown type returns 0
	assert_fn.call(RepairCrews.count("bogus") == 0, "Repairs: count(bogus) is 0")

	# Try placing a road and breaking it
	world.command_bus.place_road(Vector2i(5, 5), Vector2i(7, 5), "street")
	var broke: bool = RepairCrews.break_road(world, Vector2i(6, 5), 5)
	assert_fn.call(broke == true, "Repairs: break_road on placed road returns true")

	# is_hole: true after breaking a road
	assert_fn.call(RepairCrews.is_hole(world, Vector2i(6, 5)) == true, "Repairs: is_hole true after breaking road")

	# count: one road job after breaking
	assert_fn.call(RepairCrews.count("road") == 1, "Repairs: count(road) is 1 after breaking one road")

	# total_cost: non-zero after breaking a road
	assert_fn.call(RepairCrews.total_cost() > 0, "Repairs: total_cost() > 0 after breaking road")
