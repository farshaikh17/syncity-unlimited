class_name TestGooseTransitPlanner
extends RefCounted
## Tests for sim/transit_planner.gd: best, forget.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	var planner: TransitPlanner = TransitPlanner.new()

	# best with no transit lines returns an empty dictionary.
	var result: Dictionary = planner.best(world, Vector2i(10, 10), Vector2i(20, 20))
	assert_fn.call(result.is_empty(), "TransitPlanner: best with no transit lines returns empty")

	# best with no nearby stops at either end returns an empty dictionary.
	var result2: Dictionary = planner.best(world, Vector2i(0, 0), Vector2i(31, 31))
	assert_fn.call(result2.is_empty(), "TransitPlanner: best with no stops nearby returns empty")

	# forget clears the cache; calling best after forget still works.
	planner.forget(true)
	var result3: Dictionary = planner.best(world, Vector2i(5, 5), Vector2i(10, 10))
	assert_fn.call(result3.is_empty(), "TransitPlanner: best after forget still returns empty with no transit")

	# forget with lines_changed=false keeps links ready.
	planner.forget(false)
	var result4: Dictionary = planner.best(world, Vector2i(5, 5), Vector2i(10, 10))
	assert_fn.call(result4.is_empty(), "TransitPlanner: best after forget(false) still returns empty with no transit")

	# best on a different seed world also returns empty with no transit.
	var world2: SimWorld = SimWorld.new(77, 16, 16)
	var result5: Dictionary = planner.best(world2, Vector2i(8, 8), Vector2i(12, 12))
	assert_fn.call(result5.is_empty(), "TransitPlanner: best on different seed with no transit returns empty")
