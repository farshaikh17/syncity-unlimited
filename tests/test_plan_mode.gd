class_name TestPlanMode
extends RefCounted
## Planning shows cost and effect and spends nothing until it is built.


static func run(assert_fn: Callable) -> void:
	print("--- TestPlanMode ---")
	var world: SimWorld = SimWorld.new(7, 64, 64)
	world.terrain.heights.fill(3.0)
	world.funds = 10000000
	world.milestones.enforce_unlocks = false
	world.command_bus.place_road(Vector2i(8, 20), Vector2i(40, 20), "road")
	var funds: int = world.funds
	var roads: int = world.road_graph.road_tiles.size()
	var plan: PlanMode = PlanMode.new(world)
	assert_fn.call(plan.draft.road_graph.road_tiles.size() == roads and plan.cost() == 0, "A plan starts as the city is")
	assert_fn.call(plan.draft.command_bus.place_road(Vector2i(8, 24), Vector2i(40, 24), "road"), "A road can be planned")
	assert_fn.call(world.command_bus.place_road(Vector2i(8, 28), Vector2i(40, 28), "road"), "A window acting on the city is planned too")
	assert_fn.call(world.funds == funds and world.road_graph.road_tiles.size() == roads, "Nothing is spent or built while planning")
	assert_fn.call(plan.commands.size() == 2 and plan.cost() > 0 and plan.upkeep_change() > 0, "The plan knows its cost and upkeep")
	assert_fn.call(PlanView.differences(world, plan.draft).has(Vector2i(10, 24)), "Planned roads are marked on the ground")
	assert_fn.call((plan.effect()["after"] as Dictionary).has("minutes"), "The effect on traffic is counted")
	var cost: int = plan.cost()
	plan.remove_last()
	assert_fn.call(plan.commands.size() == 1 and plan.cost() < cost, "The last change can be taken out")
	cost = plan.cost()
	assert_fn.call(plan.build() == 0 and world.funds == funds - cost and world.road_graph.road_tiles.size() > roads, "Build makes it real at the price shown")
	assert_fn.call(world.command_bus.place_road(Vector2i(8, 32), Vector2i(40, 32), "road") and world.funds < funds - cost, "After building, changes are real again")
