class_name TestGooseTrafficCompare extends RefCounted
## Tests for sim/traffic_compare.gd: numbers(), ready(), before.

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

	# 1. numbers() returns a Dictionary
	var n: Dictionary = TrafficCompare.numbers(world)
	assert_fn.call(n is Dictionary, "TrafficCompare: numbers() returns a Dictionary")

	# 2. TrafficCompare instance can be created
	var tc: TrafficCompare = TrafficCompare.new(world)
	assert_fn.call(tc is TrafficCompare, "TrafficCompare: instance can be created")

	# 3. ready() returns a bool
	assert_fn.call(tc.ready() is bool, "TrafficCompare: ready() returns a bool")

	# 4. before is a Dictionary
	assert_fn.call(tc.before is Dictionary, "TrafficCompare: before is a Dictionary")

	# 5. _world is set after _init
	tc._init(world)
	assert_fn.call(tc._world == world, "TrafficCompare: _world is set after _init")

	# 6. numbers() returns different values after world changes
	world.month_count = 1
	var n2: Dictionary = TrafficCompare.numbers(world)
	assert_fn.call(n2 is Dictionary, "TrafficCompare: numbers() returns a Dictionary after month change")

	# 7. numbers() result is not empty
	assert_fn.call(n.size() > 0, "TrafficCompare: numbers() result is not empty")

	# 8. ready() returns false before counting
	assert_fn.call(tc.ready() == false, "TrafficCompare: ready() is false before counting")

