class_name TestGooseTravellers extends RefCounted
## Tests for sim/travellers.gd: KIND, CARS_PER_COMMUTER, ROUTES, trips(), going_out(), coming_in().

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

	# 1. KIND constant is "visit"
	assert_fn.call(Travellers.KIND == "visit", "Travellers: KIND is 'visit'")

	# 2. CARS_PER_COMMUTER constant is 0.6
	assert_fn.call(Travellers.CARS_PER_COMMUTER == 0.6, "Travellers: CARS_PER_COMMUTER is 0.6")

	# 3. ROUTES constant is 12
	assert_fn.call(Travellers.ROUTES == 12, "Travellers: ROUTES is 12")

	# 4. trips() returns an Array
	var t: Array = Travellers.trips(world)
	assert_fn.call(t is Array, "Travellers: trips() returns an Array")

	# 5. going_out() returns a float
	assert_fn.call(Travellers.going_out(world) is float, "Travellers: going_out() returns a float")

	# 6. coming_in() returns a float
	assert_fn.call(Travellers.coming_in(world) is float, "Travellers: coming_in() returns a float")

	# 7. trips() returns an Array of Dictionaries
	assert_fn.call(t.size() == 0 or t[0] is Dictionary, "Travellers: trips() entries are Dictionaries")

	# 8. going_out() returns a non-negative value
	assert_fn.call(Travellers.going_out(world) >= 0.0, "Travellers: going_out() is non-negative")

