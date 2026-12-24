class_name TestGooseTransitPlanner
extends RefCounted
## Tests for sim/transit_planner.gd: best, forget.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.milestones.enforce_unlocks = false
	world.terrain.heights.fill(2.0)
	world.funds = 1000000

	# A road for the bus stops to sit on.
	world.command_bus.place_road(Vector2i(2, 10), Vector2i(20, 10), "road")

	# A bus line with two stops.
	assert_fn.call(world.command_bus.build_transit_line("bus", [Vector2i(4, 10), Vector2i(16, 10)], 2, "Test Line"), "Transit planner: bus line built")

	world.tick(60)

	var planner: TransitPlanner = TransitPlanner.new()

	# best() finds a journey between two stops on the same line.
	var journey: Dictionary = planner.best(world, Vector2i(4, 10), Vector2i(16, 10))
	assert_fn.call(not journey.is_empty(), "Transit planner: best() finds a route between two stops on the line")
	assert_fn.call(journey.has("minutes") and journey.has("rides"), "Transit planner: best() result has minutes and rides")
	assert_fn.call(float(journey["minutes"]) > 0.0, "Transit planner: best() reports positive minutes")

	# best() returns {} when home has no nearby stops.
	var nowhere: Dictionary = planner.best(world, Vector2i(30, 30), Vector2i(16, 10))
	assert_fn.call(nowhere.is_empty(), "Transit planner: best() returns {} when home has no nearby stop")

	# best() returns {} when goal has no nearby stops.
	var nowhere2: Dictionary = planner.best(world, Vector2i(4, 10), Vector2i(30, 30))
	assert_fn.call(nowhere2.is_empty(), "Transit planner: best() returns {} when goal has no nearby stop")

	# forget() clears the cache but best() still works afterwards.
	planner.forget(false)
	var journey2: Dictionary = planner.best(world, Vector2i(4, 10), Vector2i(16, 10))
	assert_fn.call(not journey2.is_empty(), "Transit planner: best() still works after forget(false)")

	# forget(true) clears links too but best() still works afterwards.
	planner.forget(true)
	var journey3: Dictionary = planner.best(world, Vector2i(4, 10), Vector2i(16, 10))
	assert_fn.call(not journey3.is_empty(), "Transit planner: best() still works after forget(true)")

	# rides is an array of [line, from_stop, to_stop] entries.
	var rides: Array = journey3.get("rides", []) as Array
	assert_fn.call(rides.size() >= 1, "Transit planner: rides array has at least one entry")

