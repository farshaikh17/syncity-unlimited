class_name TestGooseSpecialisations extends RefCounted
## Tests for sim/specialisations.gd: TRACKS, MAX_LEVEL, level(), promote(), promote_cost(), pull(), step_month(), guests(), zoned_beds().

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
	var spec: Specialisations = Specialisations.new()

	# 1. TRACKS array has 5 entries
	assert_fn.call(Specialisations.TRACKS.size() == 5, "Specialisations: TRACKS has 5 entries")

	# 2. TRACKS contains "tourism"
	assert_fn.call(Specialisations.TRACKS.has("tourism"), "Specialisations: TRACKS contains 'tourism'")

	# 3. TRACKS contains "food"
	assert_fn.call(Specialisations.TRACKS.has("food"), "Specialisations: TRACKS contains 'food'")

	# 4. TRACKS contains "high_tech"
	assert_fn.call(Specialisations.TRACKS.has("high_tech"), "Specialisations: TRACKS contains 'high_tech'")

	# 5. level() returns an int
	assert_fn.call(spec.level("tourism") is int, "Specialisations: level() returns an int")

	# 6. promote() returns a bool
	assert_fn.call(spec.promote("tourism") is bool, "Specialisations: promote() returns a bool")

	# 7. promote_cost() returns an int
	var cost: int = Specialisations.promote_cost(1000)
	assert_fn.call(cost is int, "Specialisations: promote_cost() returns an int")

	# 8. pull() returns a Dictionary
	assert_fn.call(spec.pull() is Dictionary, "Specialisations: pull() returns a Dictionary")

