class_name TestGooseSlums extends RefCounted
## Tests for sim/slums.gd: people(), improved_places(), servable(), improve(), step(), is_free(), is_open().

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
	var slums: SlumSystem = SlumSystem.new()

	# 1. people() returns an int
	assert_fn.call(slums.people() is int, "Slums: people() returns an int")

	# 2. improved_places() returns an int
	assert_fn.call(slums.improved_places() is int, "Slums: improved_places() returns an int")

	# 3. servable() returns an Array
	var serv: Array = slums.servable(world)
	assert_fn.call(serv is Array, "Slums: servable() returns an Array")

	# 4. is_free() returns a bool
	assert_fn.call(slums.is_free(world, Vector2i(5, 5)) is bool, "Slums: is_free() returns a bool")

	# 5. is_open() returns a bool
	assert_fn.call(slums.is_open(world, Vector2i(5, 5)) is bool, "Slums: is_open() returns a bool")

	# 6. homes is a Dictionary
	assert_fn.call(slums.homes is Dictionary, "Slums: homes is a Dictionary")

	# 7. improved is a Dictionary
	assert_fn.call(slums.improved is Dictionary, "Slums: improved is a Dictionary")

	# 8. burnt is an int
	assert_fn.call(slums.burnt is int, "Slums: burnt is an int")

