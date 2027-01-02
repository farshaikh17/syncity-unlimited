extends RefCounted


static func run(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 96, 96)
	world.terrain.heights.fill(2.0)
	world.deposits.ensure()
	for kind: String in ResourceSystem.KINDS:
		var layer: PackedByteArray = world.deposits.layers[kind]
		layer.fill(0)
		world.deposits.layers[kind] = layer
	var panel: CheatPanel = CheatPanel.new()
	panel.setup(world, null, null)
	panel.toggle_visible()
	var changes: Array[bool] = []
	panel.brush_changed.connect(func(active: bool) -> void: changes.append(active))
	var view: ResourceView = ResourceView.new()
	view.setup(world)
	view.deposit_brush = panel.active_deposit_brush
	check.call(not view._wanted(), "Deposit overlay is off before a brush is chosen")
	panel.choose_deposit_brush("coal")
	check.call(panel.active_deposit_brush() == "coal" and view._wanted() and not panel._stop_brush.disabled and not world.cheats.used, "Choosing coal activates only the brush, not the cheat itself")
	var tile: Vector2i = Vector2i(16, 16)
	panel._brush_radius = 0
	check.call(panel.paint_at(tile) and world.deposits.amount("coal", tile) == 150 and world.cheats.used, "Actual coal brush paints the clicked tile and retains cheat lock")
	world.deposits.paint("oil", tile, 0, 25)
	view._process(0.0)
	var key: Vector2i = Vector2i.ZERO
	check.call(view._pending.size() == 5 and view._chunks.has(key), "Large overlay prepares at most four 32x32 chunks in a frame")
	var mesh: MultiMesh = (view._chunks[key] as MultiMeshInstance3D).multimesh
	check.call(mesh.instance_count == 1 and view._kind == "coal", "Brush overlay includes coal but not oil at the same location")
	while not view._pending.is_empty():
		view._process(0.0)
	check.call(panel.paint_at(tile + Vector2i(1, 0)) and view._urgent.keys() == [key] and view._pending.is_empty(), "One new deposit invalidates just its own chunk")
	view._process(0.0)
	check.call(mesh.instance_count == 2 and view._urgent.is_empty(), "Next frame adds the second painted tile to the visible overlay")
	panel.choose_deposit_brush("oil")
	view._process(0.0)
	check.call(view._kind == "oil" and mesh.instance_count == 1, "Switching brush immediately removes coal from its display")
	panel.cancel_deposit_brush()
	view._process(0.0)
	check.call(not view._wanted() and not (view._chunks[key] as MultiMeshInstance3D).visible and panel._stop_brush.disabled and changes == [true, true, false], "Stop painting clears selection and hides the overlay")
	view.forced_on = true
	view._process(0.0)
	check.call(view._kind.is_empty() and mesh.instance_count == 3, "Existing Resources tab still displays all deposit types")
	view.forced_on = false
	panel.choose_deposit_brush("farmland")
	panel.close()
	check.call(panel.active_deposit_brush().is_empty() and not view._wanted(), "Closing the menu cancels the brush")
	panel.choose_deposit_brush("ore")
	var next: SimWorld = SimWorld.new(7, 32, 32)
	panel.setup(next, null, null)
	view.setup(next)
	check.call(panel.active_deposit_brush().is_empty() and view._chunks.is_empty() and not view._wanted(), "Changing cities drops brush and old overlay geometry")
	view.free()
	panel.free()
