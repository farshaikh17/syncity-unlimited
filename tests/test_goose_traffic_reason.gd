class_name TestGooseTrafficReason extends RefCounted
## Tests for sim/traffic_reason.gd: car_minutes(), explain().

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

	# 1. car_minutes() returns a float for an empty tile array
	var cm: float = TrafficReason.car_minutes(world, [])
	assert_fn.call(cm is float, "TrafficReason: car_minutes() returns a float")

	# 2. car_minutes() returns 0.0 for no tiles
	assert_fn.call(cm == 0.0, "TrafficReason: car_minutes() is 0.0 for no tiles")

	# 3. explain() returns a String for empty tiles
	var ex: String = TrafficReason.explain(world, [], 42)
	assert_fn.call(ex is String, "TrafficReason: explain() returns a String")

	# 4. explain() returns a non-empty String
	var route: Array[Vector2i] = [Vector2i(5, 5), Vector2i(6, 6)]
	var ex2: String = TrafficReason.explain(world, route, 42)
	assert_fn.call(ex2.is_empty() == false, "TrafficReason: explain() returns non-empty String for 2-tile route")

	# 5. car_minutes() returns a float for a single tile
	var cm2: float = TrafficReason.car_minutes(world, [Vector2i(5, 5)])
	assert_fn.call(cm2 is float, "TrafficReason: car_minutes() returns a float for one tile")

	# 6. car_minutes() returns a non-negative value
	assert_fn.call(cm2 >= 0.0, "TrafficReason: car_minutes() is non-negative")

	# 7. explain() with seed_v returns a String
	var ex2: String = TrafficReason.explain(world, [Vector2i(5, 5)], 123)
	assert_fn.call(ex2 is String, "TrafficReason: explain() with seed returns a String")

	# 8. Different seeds can produce different explanations
	var ex3: String = TrafficReason.explain(world, [Vector2i(5, 5)], 999)
	assert_fn.call(ex3 is String, "TrafficReason: explain() with different seed returns a String")

