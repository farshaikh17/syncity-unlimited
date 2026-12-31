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


	_test_hud_history(assert_fn)


## The approved HUD Undo button used to undo the real city even while a
## planning draft existed. Exercise the actual buttons, not just PlanMode.
static func _test_hud_history(check: Callable) -> void:
	var w: SimWorld = SimWorld.new(7, 32, 32)
	w.terrain.heights.fill(3.0)
	w.funds = 100000
	w.milestones.enforce_unlocks = false
	check.call(w.command_bus.place_road(Vector2i(3, 5), Vector2i(10, 5), "street"), "Real road gives the city an undo step")
	check.call(w.command_bus.place_road(Vector2i(3, 9), Vector2i(10, 9), "street"), "Second real road can be redone later")
	w.undo_history.undo()
	var funds: int = w.funds
	var roads: Dictionary = w.road_graph.road_tiles.duplicate()
	var undo_count: int = w.undo_history.undo_count()
	var redo_count: int = w.undo_history.redo_count()
	var tc: ToolController = ToolController.new()
	tc.setup(w, null)
	var view: PlanView = PlanView.new()
	var plan_bar: PlanBar = PlanBar.new()
	plan_bar.setup(w, tc, null, view)
	var undo_bar: UndoBar = UndoBar.new()
	undo_bar.setup(w, plan_bar)
	check.call(not undo_bar._undo_btn.disabled and undo_bar._redo_btn.visible, "Ordinary HUD history buttons are available before planning")
	plan_bar.start()
	check.call(undo_bar._undo_btn.disabled and not undo_bar._redo_btn.visible, "Empty draft cannot undo or redo the real city")
	check.call(plan_bar.plan.draft.command_bus.place_road(Vector2i(3, 13), Vector2i(10, 13), "street"), "A real draft command is recorded")
	check.call(not undo_bar._undo_btn.disabled and undo_bar._undo_tip.contains("planned change"), "HUD Undo follows the draft's actual command count")
	undo_bar._undo_btn.pressed.emit()
	check.call(plan_bar.plan.commands.is_empty() and undo_bar._undo_btn.disabled and tc.sim_world == plan_bar.plan.draft, "Pressing HUD Undo removes only the draft change and rebinds the tool")
	undo_bar.do_redo()
	check.call(w.funds == funds and w.road_graph.road_tiles == roads and w.undo_history.undo_count() == undo_count and w.undo_history.redo_count() == redo_count, "Neither Undo nor Redo touches the real city or history in a draft")
	plan_bar.discard()
	check.call(not undo_bar._undo_btn.disabled and undo_bar._redo_btn.visible and tc.sim_world == w, "Discard restores ordinary HUD history and the real tool context")
	undo_bar._redo_btn.pressed.emit()
	check.call(w.road_graph.road_tiles.size() > roads.size() and w.funds < funds, "After planning the same Redo button operates on the real city again")
	undo_bar.free()
	plan_bar.free()
	view.free()
	tc.free()
