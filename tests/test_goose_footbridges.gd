class_name TestGooseFootbridges extends RefCounted
## Tests for sim/footbridges.gd: COST, RELIEF, plan, apply.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	var rg: RoadGraph = world.road_graph

	# 1. COST is 600.
	assert_fn.call(Footbridges.COST == 600, "Footbridges: COST is 600")

	# 2. RELIEF is above 1.0.
	assert_fn.call(Footbridges.RELIEF > 1.0, "Footbridges: RELIEF is above 1.0")

	# 3. plan() on a tile with no road reports a problem.
	var p: Dictionary = Footbridges.plan(rg, Vector2i(5, 5))
	assert_fn.call(not p["problem"].is_empty(), "Footbridges: plan() on empty tile reports a problem")

	# 4. Place roads forming a junction at (10, 10).
	world.command_bus.place_road(Vector2i(10, 5), Vector2i(10, 15), "street")
	world.command_bus.place_road(Vector2i(5, 10), Vector2i(15, 10), "street")

	# 5. plan() on the junction accepts a footbridge.
	p = Footbridges.plan(rg, Vector2i(10, 10))
	assert_fn.call(p["add"] == true and int(p["cost"]) == 600 and p["problem"].is_empty(), "Footbridges: plan() accepts junction footbridge")

	# 6. apply() fails when not enough funds.
	world.funds = 0
	assert_fn.call(Footbridges.apply(world, {"tile": Vector2i(10, 10)}) == false, "Footbridges: apply() fails without funds")

	# 7. apply() succeeds with enough funds.
	world.funds = 10000
	assert_fn.call(Footbridges.apply(world, {"tile": Vector2i(10, 10)}) == true, "Footbridges: apply() succeeds with funds")

	# 8. plan() after footbridge exists returns add=false, cost=0.
	p = Footbridges.plan(rg, Vector2i(10, 10))
	assert_fn.call(p["add"] == false and int(p["cost"]) == 0, "Footbridges: plan() after footbridge returns add=false and cost=0")

	# 9. The footbridge is registered in rg.extras.footbridge after apply.
	assert_fn.call(rg.extras.footbridge.has(Vector2i(10, 10)), "Footbridges: footbridge registered in extras after apply")
