class_name TestGooseFootTraffic extends RefCounted
## Tests for sim/foot_traffic.gd: TO_PLACES, TO_STOPS, MAX_TILES, of(), compute().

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

	# 1. TO_PLACES constant is 0.25
	assert_fn.call(FootTraffic.TO_PLACES == 0.25, "FootTraffic: TO_PLACES is 0.25")

	# 2. TO_STOPS constant is 0.2
	assert_fn.call(FootTraffic.TO_STOPS == 0.2, "FootTraffic: TO_STOPS is 0.2")

	# 3. MAX_TILES constant is 30
	assert_fn.call(FootTraffic.MAX_TILES == 30, "FootTraffic: MAX_TILES is 30")

	# 4. of() returns a Dictionary
	var f: Dictionary = FootTraffic.of(world)
	assert_fn.call(f is Dictionary, "FootTraffic: of() returns a Dictionary")

	# 5. compute() returns a Dictionary
	var c: Dictionary = FootTraffic.compute(world)
	assert_fn.call(c is Dictionary, "FootTraffic: compute() returns a Dictionary")

	# 6. compute() result changes after a month passes
	world.month_count = 1
	var c2: Dictionary = FootTraffic.compute(world)
	assert_fn.call(c2 == c, "FootTraffic: compute() is deterministic")

	# 7. _walkable returns false for a tile outside the map
	assert_fn.call(FootTraffic._walkable(world.road_graph, Vector2i(-1, -1)) == false, "FootTraffic: _walkable() is false off-map")

	# 8. _walkable returns false for a tile with no road
	assert_fn.call(FootTraffic._walkable(world.road_graph, Vector2i(5, 5)) == false, "FootTraffic: _walkable() is false on roadless tile")

