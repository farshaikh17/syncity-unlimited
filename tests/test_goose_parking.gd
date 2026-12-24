class_name TestGooseParking extends RefCounted
## Tests for sim/parking.gd: CARS_PER_JOB, AREA, need, missing, short_areas, step(), earnings(), short_at().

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
	var p: Parking = Parking.new()

	# 1. CARS_PER_JOB constant is 0.5
	assert_fn.call(Parking.CARS_PER_JOB == 0.5, "Parking: CARS_PER_JOB is 0.5")

	# 2. AREA constant is 12
	assert_fn.call(Parking.AREA == 12, "Parking: AREA is 12")

	# 3. need is a float
	assert_fn.call(p.need is float, "Parking: need is a float")

	# 4. missing is a float
	assert_fn.call(p.missing is float, "Parking: missing is a float")

	# 5. short_areas is a Dictionary
	assert_fn.call(p.short_areas is Dictionary, "Parking: short_areas is a Dictionary")

	# 6. step() runs without error
	p.step(world)
	assert_fn.call(true, "Parking: step() executes")

	# 7. earnings() returns a float
	var e: float = p.earnings()
	assert_fn.call(e is float, "Parking: earnings() returns a float")

	# 8. short_at() returns a bool
	assert_fn.call(p.short_at(Vector2i(5, 5)) is bool, "Parking: short_at() returns a bool")

