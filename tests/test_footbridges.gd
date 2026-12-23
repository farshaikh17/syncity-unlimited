class_name TestFootbridges
extends RefCounted
## Footbridges: on a junction, which then passes more cars; kept, undone and taken down.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 48, 48)
	world.terrain.heights.fill(2.0)
	world.milestones.enforce_unlocks = false
	world.funds = 100000
	var rg: RoadGraph = world.road_graph
	world.command_bus.place_road(Vector2i(5, 20), Vector2i(40, 20), "avenue")
	world.command_bus.place_road(Vector2i(20, 5), Vector2i(20, 40), "avenue")
	var node: Vector2i = Vector2i(20, 20)
	var before: float = float(rg.junction_info(node, {})["limit"])
	var history: UndoHistory = UndoHistory.new(world)

	assert_fn.call(not world.command_bus.toggle_footbridge(Vector2i(10, 20)), "Only over a junction")
	var funds: int = world.funds
	assert_fn.call(world.command_bus.toggle_footbridge(node) and funds - world.funds == Footbridges.COST, "A footbridge over the junction")
	assert_fn.call(float(rg.junction_info(node, {})["limit"]) > before, "More cars get through")
	var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	assert_fn.call(loaded.road_graph.extras.footbridge.has(node), "Kept in a saved city")
	history.undo()
	assert_fn.call(not rg.extras.footbridge.has(node) and is_equal_approx(float(rg.junction_info(node, {})["limit"]), before), "Undo takes it away")
	world.command_bus.toggle_footbridge(node)
	assert_fn.call(world.command_bus.toggle_footbridge(node) and not rg.extras.footbridge.has(node), "A second click takes it down")
