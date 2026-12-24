class_name TestGooseZoneStreets extends RefCounted
## Tests for sim/zone_streets.gd: STREET, CROSS_EVERY, PLOT_DEPTH, MAX_WAITING, plan(), tiles_of(), cost_of().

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

	# 1. STREET constant is "street"
	assert_fn.call(ZoneStreets.STREET == "street", "ZoneStreets: STREET is 'street'")

	# 2. CROSS_EVERY constant is 16
	assert_fn.call(ZoneStreets.CROSS_EVERY == 16, "ZoneStreets: CROSS_EVERY is 16")

	# 3. PLOT_DEPTH array has 4 entries
	assert_fn.call(ZoneStreets.PLOT_DEPTH.size() == 4, "ZoneStreets: PLOT_DEPTH has 4 entries")

	# 4. MAX_WAITING constant is 40
	assert_fn.call(ZoneStreets.MAX_WAITING == 40, "ZoneStreets: MAX_WAITING is 40")

	# 5. plan() returns an Array of Arrays
	var area: Rect2i = Rect2i(0, 0, 32, 32)
	var lines: Array = ZoneStreets.plan(world, area, 0)
	assert_fn.call(lines is Array, "ZoneStreets: plan() returns an Array")

	# 6. tiles_of() returns a Dictionary
	var tiles: Dictionary = ZoneStreets.tiles_of(lines)
	assert_fn.call(tiles is Dictionary, "ZoneStreets: tiles_of() returns a Dictionary")

	# 7. cost_of() returns an int
	var cost: int = ZoneStreets.cost_of(world, lines)
	assert_fn.call(cost is int, "ZoneStreets: cost_of() returns an int")

	# 8. plan() with turned=true returns an Array
	var lines2: Array = ZoneStreets.plan(world, area, 0, true)
	assert_fn.call(lines2 is Array, "ZoneStreets: plan() with turned=true returns an Array")

