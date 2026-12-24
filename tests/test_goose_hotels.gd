class_name TestGooseHotels extends RefCounted
## Tests for sim/hotels.gd: NEAR, WANTED, near_sight(), try_open().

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

	# 1. NEAR constant is 16
	assert_fn.call(Hotels.NEAR == 16, "Hotels: NEAR is 16")

	# 2. WANTED constant is 30.0
	assert_fn.call(Hotels.WANTED == 30.0, "Hotels: WANTED is 30.0")

	# 3. near_sight() returns a bool
	assert_fn.call(Hotels.near_sight(world, Vector2i(5, 5)) is bool, "Hotels: near_sight() returns a bool")

	# 4. try_open() returns a bool
	var lot: Dictionary = {"tile": Vector2i(5, 5)}
	var existing: Dictionary = {}
	assert_fn.call(Hotels.try_open(world, lot, 1, existing, 1) is bool, "Hotels: try_open() returns a bool")

	# 5. try_open() returns false for empty lot
	assert_fn.call(Hotels.try_open(world, {}, 1, existing, 1) == false, "Hotels: try_open() returns false for empty lot")

	# 6. try_open() with max_stage 0 returns false
	assert_fn.call(Hotels.try_open(world, lot, 1, existing, 0) == false, "Hotels: try_open() returns false with max_stage 0")

	# 7. try_open() result is consistent for same inputs
	var r1: bool = Hotels.try_open(world, lot, 1, existing, 1)
	var r2: bool = Hotels.try_open(world, lot, 1, existing, 1)
	assert_fn.call(r1 == r2, "Hotels: try_open() is deterministic for same inputs")

	# 8. near_sight() returns false for far-off tile
	assert_fn.call(Hotels.near_sight(world, Vector2i(1000, 1000)) == false, "Hotels: near_sight() is false for distant tile")

