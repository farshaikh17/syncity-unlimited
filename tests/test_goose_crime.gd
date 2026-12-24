class_name TestGooseCrime extends RefCounted
## Tests for sim/crime.gd: step_month(), step_rows().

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

	# 1. step_month() runs without error
	CrimeSystem.step_month(world)
	assert_fn.call(true, "Crime: step_month() executes")

	# 2. step_rows() runs without error for full range
	CrimeSystem.step_rows(world, 0, 32)
	assert_fn.call(true, "Crime: step_rows() executes for full range")

	# 3. step_rows() runs without error for partial range
	CrimeSystem.step_rows(world, 0, 16)
	assert_fn.call(true, "Crime: step_rows() executes for partial range")

	# 4. step_month() can be called multiple times
	CrimeSystem.step_month(world)
	CrimeSystem.step_month(world)
	assert_fn.call(true, "Crime: step_month() can be called repeatedly")

	# 5. step_rows() with y_start == y_end runs without error
	CrimeSystem.step_rows(world, 5, 5)
	assert_fn.call(true, "Crime: step_rows() with empty range executes")

	# 6. step_rows() with y_start > y_end runs without error
	CrimeSystem.step_rows(world, 10, 5)
	assert_fn.call(true, "Crime: step_rows() with inverted range executes")

	# 7. world.month_count is an int after step_month
	assert_fn.call(world.month_count is int, "Crime: month_count is an int after step_month()")

	# 8. step_month() does not crash with a fresh world
	var world2: SimWorld = SimWorld.new(99, 20, 20)
	CrimeSystem.step_month(world2)
	assert_fn.call(true, "Crime: step_month() works with different world seed")

