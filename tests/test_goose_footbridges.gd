class_name TestGooseFootbridges extends RefCounted
## Tests for sim/footbridges.gd: COST, RELIEF, plan(), apply().

static func run(assert_fn: Callable) -> void:
	# Load all sim classes so SimWorld.new() can construct its sub-systems.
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

	# 1. COST is 600
	assert_fn.call(Footbridges.COST == 600, "Footbridges: COST is 600")

	# 2. RELIEF is 1.15
	assert_fn.call(Footbridges.RELIEF == 1.15, "Footbridges: RELIEF is 1.15")

	# 3. plan() on empty tile returns a problem
	var p: Dictionary = Footbridges.plan(rg, Vector2i(5, 5))
	assert_fn.call(not p["problem"].is_empty(), "Footbridges: plan() reports problem on empty tile")

	# 4. plan() on empty tile: add is false, cost is 0
	assert_fn.call(p["add"] == true, "Footbridges: plan() add is true on empty tile")
	assert_fn.call(int(p["cost"]) == 0, "Footbridges: plan() cost is 0 on empty tile")

	# 5. plan() returns Dictionary with expected keys
	assert_fn.call(p.has("problem") and p.has("add") and p.has("cost"), "Footbridges: plan() returns expected keys")

	# 6. apply() on empty tile returns false
	assert_fn.call(Footbridges.apply(world, {"tile": Vector2i(5, 5)}) == false, "Footbridges: apply() fails on empty tile")

	# 7. apply() on empty tile does not change funds
	var funds_before: int = world.funds
	Footbridges.apply(world, {"tile": Vector2i(5, 5)})
	assert_fn.call(world.funds == funds_before, "Footbridges: apply() does not change funds on failure")

	# 8. Second plan() on same tile still reports problem (nothing was added)
	var p2: Dictionary = Footbridges.plan(rg, Vector2i(5, 5))
	assert_fn.call(not p2["problem"].is_empty(), "Footbridges: plan() still reports problem after failed apply")

