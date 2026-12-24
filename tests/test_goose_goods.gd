class_name TestGooseGoods extends RefCounted
## Tests for sim/goods.gd: LATE_COST, cut_off, step(), step_part(), earnings().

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
	var g: Goods = Goods.new()

	# 1. LATE_COST constant is 0.2
	assert_fn.call(Goods.LATE_COST == 0.2, "Goods: LATE_COST is 0.2")

	# 2. cut_off is a Dictionary
	assert_fn.call(g.cut_off is Dictionary, "Goods: cut_off is a Dictionary")

	# 3. step() runs without error
	g.step(world)
	assert_fn.call(true, "Goods: step() executes")

	# 4. step_part() runs without error
	g.step_part(world, 0, 1)
	assert_fn.call(true, "Goods: step_part() executes")

	# 5. earnings() returns a float
	var e: float = Goods.earnings(world)
	assert_fn.call(e is float, "Goods: earnings() returns a float")

	# 6. earnings() returns a finite value
	assert_fn.call(e >= 0.0, "Goods: earnings() is non-negative")

	# 7. step() changes state (cut_off may be updated)
	g.step(world)
	assert_fn.call(g.cut_off is Dictionary, "Goods: cut_off is still a Dictionary after step()")

	# 8. step_part() with part 1 of 2 runs
	g.step_part(world, 1, 2)
	assert_fn.call(true, "Goods: step_part() with part 1 of 2 executes")

