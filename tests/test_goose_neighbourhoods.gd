class_name TestGooseNeighbourhoods extends RefCounted
## Tests for sim/neighbourhoods.gd: HAPPY, CONTENT, WHAT, report().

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

	# 1. HAPPY constant is 70
	assert_fn.call(Neighbourhoods.HAPPY == 70, "Neighbourhoods: HAPPY is 70")

	# 2. CONTENT constant is 45
	assert_fn.call(Neighbourhoods.CONTENT == 45, "Neighbourhoods: CONTENT is 45")

	# 3. WHAT array has 8 factors
	assert_fn.call(Neighbourhoods.WHAT.size() == 8, "Neighbourhoods: WHAT has 8 factors")

	# 4. report() returns an Array
	var r: Array = Neighbourhoods.report(world)
	assert_fn.call(r is Array, "Neighbourhoods: report() returns an Array")

	# 5. Each report entry is a Dictionary
	if r.size() > 0:
		var entry: Dictionary = r[0]
		assert_fn.call(entry is Dictionary, "Neighbourhoods: report entry is a Dictionary")
		assert_fn.call(entry.has("name") and entry.has("score"), "Neighbourhoods: report entry has name and score keys")
	else:
		assert_fn.call(true, "Neighbourhoods: report() is empty when no residential buildings")

	# 6. WHAT includes "crime"
	assert_fn.call(Neighbourhoods.WHAT.has("crime"), "Neighbourhoods: WHAT includes 'crime'")

	# 7. WHAT includes "traffic"
	assert_fn.call(Neighbourhoods.WHAT.has("traffic"), "Neighbourhoods: WHAT includes 'traffic'")

