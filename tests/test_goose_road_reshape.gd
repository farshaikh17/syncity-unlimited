class_name TestGooseRoadReshape extends RefCounted
## Tests for sim/road_reshape.gd: USES, side_lanes, fits, can_reshape, room_kept, plan.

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
	var rg: RoadGraph = world.road_graph

	# 1. USES has "park".
	assert_fn.call(RoadReshape.USES.has("park"), "Road Reshape: USES has park")

	# 2. USES["park"]["cost"] is 60.
	assert_fn.call(int(RoadReshape.USES["park"]["cost"]) == 60, "Road Reshape: park cost is 60")

	# 3. USES has 5 entries.
	assert_fn.call(RoadReshape.USES.size() == 5, "Road Reshape: USES has 5 uses")

	# 4. side_lanes returns >= 1 for a known road type.
	assert_fn.call(RoadReshape.side_lanes("road", false) >= 1, "Road Reshape: side_lanes returns >= 1 for road")

	# 5. fits() is false on a tile with no road.
	assert_fn.call(RoadReshape.fits(rg, Vector2i(5, 5)) == false, "Road Reshape: fits() is false with no road")

	# 6. room_kept() returns 1.0 for "open" use.
	assert_fn.call(RoadReshape.room_kept("road", false, "open") == 1.0, "Road Reshape: room_kept() is 1.0 for open")

	# 7. room_kept() returns a value in [0, 1] for a real use.
	var kept: float = RoadReshape.room_kept("road", false, "park")
	assert_fn.call(kept >= 0.0 and kept <= 1.0, "Road Reshape: room_kept() is in [0, 1] for park")

	# 8. plan() returns a Dictionary with expected keys.
	var p: Dictionary = RoadReshape.plan(rg, Vector2i(5, 5), Vector2i(5, 5), "park")
	assert_fn.call(p.has("problem") and p.has("edges") and p.has("tiles") and p.has("cost"), "Road Reshape: plan() returns expected keys")

	# 9. plan() on a roadless area reports a problem.
	assert_fn.call(not p["problem"].is_empty(), "Road Reshape: plan() reports problem with no road")

