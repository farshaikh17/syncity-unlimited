extends RefCounted
## Tests that the flyover tool reports refusals in plain words before the player lets go.


static func run(assert_true: Callable) -> void:
	var world: SimWorld = SimWorld.new(7, 48, 48)
	world.terrain.heights.fill(2.0)
	world.milestones.enforce_unlocks = false
	world.funds = 500_000
	# Build a flat horizontal road with a crossing road to form a junction at (20, 20).
	assert_true.call(world.command_bus.place_road(Vector2i(10, 20), Vector2i(30, 20), "avenue"), "Built horizontal avenue")
	assert_true.call(world.command_bus.place_road(Vector2i(20, 14), Vector2i(20, 26), "avenue"), "Built crossing avenue")

	var tc: ToolController = ToolController.new()
	tc.sim_world = world
	tc.tool_state = ToolState.new()
	tc.tool_state.mode = ToolState.Mode.FLYOVER

	# 1. Hovering off-road before dragging is blocked with plain words.
	tc.tool_state.is_dragging = false
	tc.tool_state.hovered_tile = Vector2i(5, 5)
	var offroad_msg: String = tc._describe_flyover()
	assert_true.call(not tc._preview_ok and offroad_msg.contains("ground road"),
		"Off-road hover blocks flyover with plain message (%s)" % offroad_msg)

	# 2. Hovering a junction before dragging is blocked with plain words.
	tc.tool_state.hovered_tile = Vector2i(20, 20)
	var junc_msg: String = tc._describe_flyover()
	assert_true.call(not tc._preview_ok and junc_msg.contains("junction"),
		"Junction hover blocks flyover with plain message (%s)" % junc_msg)

	# 3. Hovering a clear straight ground road is allowed.
	tc.tool_state.hovered_tile = Vector2i(12, 20)
	var ok_msg: String = tc._describe_flyover()
	assert_true.call(tc._preview_ok and not ok_msg.is_empty(),
		"Clear ground road hover allows dragging (%s)" % ok_msg)

	# 4. Dragging too short is blocked before release.
	tc.tool_state.is_dragging = true
	tc.tool_state.drag_start = Vector2i(12, 20)
	tc.tool_state.hovered_tile = Vector2i(15, 20)
	var short_msg: String = tc._describe_flyover()
	assert_true.call(not tc._preview_ok and short_msg.contains("Too short"),
		"Too-short drag blocks flyover before release (%s)" % short_msg)

	# 5. Dragging a valid span with no money is blocked before release.
	world.funds = 0
	tc.tool_state.drag_start = Vector2i(12, 20)
	tc.tool_state.hovered_tile = Vector2i(28, 20)
	var broke_msg: String = tc._describe_flyover()
	assert_true.call(not tc._preview_ok and broke_msg.contains("Not enough money"),
		"Insufficient funds blocks flyover before release (%s)" % broke_msg)

	# 6. Same valid span with enough money shows ok preview with cost.
	world.funds = 500_000
	var good_msg: String = tc._describe_flyover()
	assert_true.call(tc._preview_ok and good_msg.contains("Flyover"),
		"Valid funded drag allows flyover (%s)" % good_msg)

	tc.free()
