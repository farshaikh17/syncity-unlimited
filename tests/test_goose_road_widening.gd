class_name TestGooseRoadWidening extends RefCounted
## Tests for sim/road_widening.gd: FULL, STEPS, plan(), apply(), state().

static func run(assert_fn: Callable) -> void:
	var sim_dir = DirAccess.open("res://sim")
	if sim_dir != null:
		load("res://sim/noise_pollution.gd")
		for f in sim_dir.get_files():
			if f.ends_with(".gd") and f != "noise_pollution.gd" and f != "sim_world.gd":
				load("res://sim/" + f)
		load("res://sim/sim_world.gd")
		sim_dir = null

	var world: SimWorld = SimWorld.new(42, 32, 32)

	# 1. FULL constant is 0.9
	assert_fn.call(RoadWidening.FULL == 0.9, "RoadWidening: FULL is 0.9")

	# 2. STEPS array has 5 entries
	assert_fn.call(RoadWidening.STEPS.size() == 5, "RoadWidening: STEPS has 5 entries")

	# 3. STEPS starts with "street"
	assert_fn.call(RoadWidening.STEPS[0] == "street", "RoadWidening: STEPS starts with 'street'")

	# 4. STEPS ends with "grand_boulevard"
	assert_fn.call(RoadWidening.STEPS[4] == "grand_boulevard", "RoadWidening: STEPS ends with 'grand_boulevard'")

	# 5. plan() returns a Dictionary
	var p: Dictionary = RoadWidening.plan(world, 1000)
	assert_fn.call(p is Dictionary, "RoadWidening: plan() returns a Dictionary")

	# 6. state() returns a Dictionary
	var s: Dictionary = RoadWidening.state(world)
	assert_fn.call(s is Dictionary, "RoadWidening: state() returns a Dictionary")

	# 7. apply() returns a bool
	var applied: bool = RoadWidening.apply(world, {})
	assert_fn.call(applied is bool, "RoadWidening: apply() returns a bool")

	# 8. plan() with budget 0 returns a plan (may be empty or have problem)
	var p2: Dictionary = RoadWidening.plan(world, 0)
	assert_fn.call(p2 is Dictionary, "RoadWidening: plan() with budget 0 returns a Dictionary")

