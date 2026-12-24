class_name TestGooseWalkPaths
extends RefCounted
## Tests for sim/walk_paths.gd: plan, apply, near, any.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)

	# plan: unknown kind returns problem message
	var p1: Dictionary = WalkPaths.plan(world, Vector2i(0, 0), Vector2i(0, 5), "bogus")
	assert_fn.call(str(p1["problem"]) == "Unknown kind of path", "Walk Paths: plan with unknown kind reports problem")

	# plan: valid kind on empty ground returns tiles with no problem
	var p2: Dictionary = WalkPaths.plan(world, Vector2i(0, 0), Vector2i(0, 5), "footpath")
	assert_fn.call(str(p2["problem"]).is_empty(), "Walk Paths: plan with valid kind has no problem")
	assert_fn.call(p2["tiles"].size() > 0, "Walk Paths: plan returns some tiles")

	# near: no paths on fresh world
	assert_fn.call(WalkPaths.near(world, Vector2i(0, 0), "footpath") == false, "Walk Paths: near returns false on fresh world")

	# any: no paths on fresh world
	assert_fn.call(WalkPaths.any(world) == false, "Walk Paths: any returns false on fresh world")

	# apply: valid plan succeeds
	var payload: Dictionary = {"kind": "footpath", "from": Vector2i(0, 0), "to": Vector2i(0, 5)}
	assert_fn.call(WalkPaths.apply(world, payload) == true, "Walk Paths: apply succeeds on valid plan")

	# any: after apply, returns true
	assert_fn.call(WalkPaths.any(world) == true, "Walk Paths: any returns true after apply")

