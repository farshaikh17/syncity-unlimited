class_name TestGooseRoadWear
extends RefCounted
## Tests for sim/road_wear.gd: step_month, clear, apply.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)

	# step_month: runs on fresh world, returns non-negative int
	var cost: int = RoadWear.step_month(world)
	assert_fn.call(cost >= 0, "Road Wear: step_month returns non-negative cost")

	# step_month: with road_wear off returns 0
	world.options.road_wear = false
	assert_fn.call(RoadWear.step_month(world) == 0, "Road Wear: step_month returns 0 when road_wear off")

	# clear: runs without crashing on fresh world
	RoadWear.clear(world)

	# clear: empties worn dict
	assert_fn.call(RoadWear.worn.size() == 0, "Road Wear: clear empties worn")

	# clear: empties accidents dict
	assert_fn.call(RoadWear.accidents.size() == 0, "Road Wear: clear empties accidents")

	# apply: runs without crashing
	RoadWear.apply(world.road_graph)

	# step_month: running twice is stable
	var cost2: int = RoadWear.step_month(world)
	assert_fn.call(cost2 >= 0, "Road Wear: step_month second call returns non-negative cost")
