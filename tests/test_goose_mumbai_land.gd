class_name TestGooseMumbaiLand extends RefCounted
## Tests for sim/mumbai_land.gd: shared(), size, height(), PATH.

static func run(assert_fn: Callable) -> void:
	var sim_dir = DirAccess.open("res://sim")
	if sim_dir != null:
		load("res://sim/noise_pollution.gd")
		for f in sim_dir.get_files():
			if f.ends_with(".gd") and f != "noise_pollution.gd" and f != "sim_world.gd":
				load("res://sim/" + f)
		load("res://sim/sim_world.gd")
		sim_dir = null

	# 1. PATH constant is set
	assert_fn.call(MumbaiLand.PATH == "res://assets/maps/mumbai.bin", "MumbaiLand: PATH points to mumbai.bin")

	# 2. shared() returns a MumbaiLand instance
	var ml: MumbaiLand = MumbaiLand.shared()
	assert_fn.call(ml is MumbaiLand, "MumbaiLand: shared() returns a MumbaiLand instance")

	# 3. size is a Vector2i
	assert_fn.call(ml.size is Vector2i, "MumbaiLand: size is a Vector2i")

	# 4. height() returns a float
	var h: float = ml.height(0, 0)
	assert_fn.call(h is float, "MumbaiLand: height() returns a float")

	# 5. height() returns a finite value
	assert_fn.call(h >= -50.0 and h <= 50.0, "MumbaiLand: height() is within reasonable range at origin")

	# 6. height() at a different position returns a value
	var h2: float = ml.height(10, 10)
	assert_fn.call(h2 is float, "MumbaiLand: height() returns a float at (10,10)")

	# 7. shared() returns the same instance on second call
	var ml2: MumbaiLand = MumbaiLand.shared()
	assert_fn.call(ml == ml2, "MumbaiLand: shared() returns the same instance")

	# 8. size has non-zero dimensions
	assert_fn.call(ml.size.x > 0 and ml.size.y > 0, "MumbaiLand: size has non-zero dimensions")

