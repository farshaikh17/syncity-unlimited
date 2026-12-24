class_name TestGooseFreight extends RefCounted
## Tests for sim/freight.gd: MIN_ROUTES, MAX_ROUTES, PORTS, plan(), road_share(), ways_out().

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

	# 1. MIN_ROUTES constant is 4
	assert_fn.call(Freight.MIN_ROUTES == 4, "Freight: MIN_ROUTES is 4")

	# 2. MAX_ROUTES constant is 16
	assert_fn.call(Freight.MAX_ROUTES == 16, "Freight: MAX_ROUTES is 16")

	# 3. PORTS array has 3 entries
	assert_fn.call(Freight.PORTS.size() == 3, "Freight: PORTS has 3 entries")

	# 4. PORTS contains "seaport"
	assert_fn.call(Freight.PORTS.has("seaport"), "Freight: PORTS contains 'seaport'")

	# 5. PORTS contains "airport"
	assert_fn.call(Freight.PORTS.has("airport"), "Freight: PORTS contains 'airport'")

	# 6. PORTS contains "trade_depot"
	assert_fn.call(Freight.PORTS.has("trade_depot"), "Freight: PORTS contains 'trade_depot'")

	# 7. plan() returns an Array
	var p: Array = Freight.plan(world)
	assert_fn.call(p is Array, "Freight: plan() returns an Array")

	# 8. road_share() returns a float
	assert_fn.call(Freight.road_share(world) is float, "Freight: road_share() returns a float")

