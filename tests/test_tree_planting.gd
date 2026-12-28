class_name TestTreePlanting
extends RefCounted
## Tree planting tool: single tree, dragged row, painted small forest, price preview, placement rules, building removal, and whole-stroke undo.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(11, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 5000
	# Found the city with a road so planting has a real price.
	world.command_bus.place_road(Vector2i(10, 10), Vector2i(20, 10), "street")
	# Carve a water pond at (30, 30).
	TerrainTools.apply(world, TerrainTools.Tool.LAKE, Vector2i(30, 30), 2)
	var undo: UndoHistory = UndoHistory.new(world)
	var funds_start: int = world.funds

	# 1. Single tree: price shows first, plants 1 tree, costs money, and undo takes it back.
	var single_plan: Dictionary = TerrainTools.plan_trees(world, [Vector2i(12, 12)], WideWorld.TREE_SINGLE)
	assert_fn.call(bool(single_plan["ok"]) and int(single_plan["cost"]) > 0, "Single tree shows positive price before planting ($%d)" % int(single_plan["cost"]))
	var single_cost: int = int(single_plan["cost"])
	assert_fn.call(world.command_bus.plant_trees([Vector2i(12, 12)], WideWorld.TREE_SINGLE), "Single tree plants cleanly")
	assert_fn.call(world.wide.tree_kind(Vector2i(12, 12)) == WideWorld.TREE_SINGLE and world.wide.forest_count == 1, "Single tree is recorded on its tile")
	assert_fn.call(world.funds == funds_start - single_cost, "Single tree deducts the shown price")

	# 2. Row along a dragged line: plants every tile along the line as one stroke.
	var row_tiles: Array[Vector2i] = TerrainTools.tree_line_tiles(world, Vector2i(10, 14), Vector2i(16, 14))
	assert_fn.call(row_tiles.size() == 7, "Tree row spans 7 tiles along dragged line")
	var row_plan: Dictionary = TerrainTools.plan_trees(world, row_tiles, WideWorld.TREE_SINGLE)
	var row_cost: int = int(row_plan["cost"])
	assert_fn.call(bool(row_plan["ok"]) and row_cost == single_cost * 7, "Tree row price equals 7 single trees")
	assert_fn.call(world.command_bus.plant_trees(row_tiles, WideWorld.TREE_SINGLE), "Tree row plants in one command")
	assert_fn.call(world.wide.forest_count == 8, "Row added 7 trees to the map")

	# Undo takes back the whole row stroke and refunds its full cost.
	var funds_before_undo: int = world.funds
	undo.undo()
	assert_fn.call(world.wide.forest_count == 1 and world.wide.tree_kind(Vector2i(13, 14)) == WideWorld.TREE_NONE, "Undo removes the entire tree row stroke")
	assert_fn.call(world.funds == funds_before_undo + row_cost, "Undo refunds the full cost of the row stroke")
	undo.redo()
	assert_fn.call(world.wide.forest_count == 8, "Redo restores the tree row stroke")

	# 3. Small forest painted across multiple brush stamps in one stroke: undo removes the whole painted stroke.
	var paint: Array[Vector2i] = TerrainTools.brush_tiles(world, Vector2i(20, 20), 2)
	for t: Vector2i in TerrainTools.brush_tiles(world, Vector2i(22, 20), 2):
		if not paint.has(t):
			paint.append(t)
	var forest_plan: Dictionary = TerrainTools.plan_trees(world, paint, WideWorld.TREE_FOREST)
	assert_fn.call(bool(forest_plan["ok"]) and (forest_plan["tiles"] as Array).size() > 10, "Painted small forest plans multiple tiles")
	var before_forest_count: int = world.wide.forest_count
	var before_forest_funds: int = world.funds
	assert_fn.call(world.command_bus.plant_trees(paint, WideWorld.TREE_FOREST), "Small forest stroke plants cleanly")
	assert_fn.call(world.wide.tree_kind(Vector2i(20, 20)) == WideWorld.TREE_FOREST and world.wide.forest_count > before_forest_count + 10, "Small forest marks tiles as forest")
	undo.undo()
	assert_fn.call(world.wide.forest_count == before_forest_count and world.funds == before_forest_funds, "Undo takes back the whole painted forest stroke")

	# 4. Cannot stand on roads, water, or buildings.
	assert_fn.call(not TerrainTools.can_plant_tree(world, Vector2i(12, 10)), "Trees cannot be planted on roads")
	assert_fn.call(not TerrainTools.can_plant_tree(world, Vector2i(30, 30)), "Trees cannot be planted on water")
	world.command_bus.place_service(Vector2i(12, 11), "water_tower")
	assert_fn.call(not TerrainTools.can_plant_tree(world, Vector2i(12, 11)), "Trees cannot be planted on buildings")

	# 5. A building that grows later removes the tree on its own plot (and leaves nearby trees).
	assert_fn.call(world.command_bus.plant_trees([Vector2i(15, 11), Vector2i(15, 12)], WideWorld.TREE_SINGLE), "Trees can be planted on open dry land")
	world.command_bus.zone_area(Rect2i(14, 11, 2, 1), Zones.Type.RESIDENTIAL_LOW)
	var lot_id: int = -1
	for lid_v: Variant in world.lot_subdivider.lots.keys():
		var lot: Dictionary = world.lot_subdivider.lots[lid_v] as Dictionary
		var o: Vector2i = lot["origin"] as Vector2i
		var s: Vector2i = lot["size"] as Vector2i
		if Rect2i(o, s).has_point(Vector2i(15, 11)):
			lot_id = int(lid_v)
			break
	assert_fn.call(lot_id >= 0, "Zoned plot exists for growing building test")
	if lot_id >= 0:
		var lot: Dictionary = world.lot_subdivider.lots[lot_id] as Dictionary
		var lsz: Vector2i = lot["size"] as Vector2i
		var bdef: Dictionary = {"id": "test_house", "name": "Test House", "size": [lsz.x, lsz.y], "zone_cat": Zones.Category.RESIDENTIAL, "density": 1, "tier": 1, "residents": 6}
		world.spawn_building(lot_id, bdef, false)
		assert_fn.call(world.wide.tree_kind(Vector2i(15, 11)) == WideWorld.TREE_NONE, "Growing building removes the tree on its own plot")
		assert_fn.call(world.wide.tree_kind(Vector2i(15, 12)) == WideWorld.TREE_SINGLE, "Tree on an adjacent plot stays standing")

	# 6. NatureView renders planted trees in MultiMesh and removes them on undo.
	var nv: NatureView = NatureView.new()
	nv.setup(world)
	var c0: int = nv.get_tree_count()
	world.command_bus.plant_trees([Vector2i(25, 25)], WideWorld.TREE_SINGLE)
	nv._rebuild_dirty_cells()
	assert_fn.call(nv.get_tree_count() >= c0, "NatureView keeps MultiMesh trees synced after planting")
	assert_fn.call(nv._tree_records.has(Vector2i(25, 25)) and (nv._tree_records[Vector2i(25, 25)] as Array).size() == 1, "Single planted tile creates 1 tree in NatureView")
	undo.undo()
	nv._rebuild_dirty_cells()
	assert_fn.call(not nv._tree_records.has(Vector2i(25, 25)), "NatureView removes the planted tree on undo")
	nv.free()

	# 7. ToolController preview shows price before planting and toolbar exposes one planting button.
	var tc: ToolController = ToolController.new()
	var cam: CameraRig = CameraRig.new()
	cam._ready()
	tc.setup(world, cam)
	tc.tool_state.set_mode(ToolState.Mode.PLANT_TREES)
	tc.tool_state.tree_mode = "single"
	tc.tool_state.hovered_tile = Vector2i(26, 26)
	var hint: String = tc._describe_preview([Vector2i(26, 26)])
	assert_fn.call("$" in hint and tc._preview_ok, "ToolController preview shows price first: %s" % hint)
	var parks_items: Array = BottomToolbar.ITEMS.get("parks", []) as Array
	var tree_buttons: int = 0
	for it: Variant in parks_items:
		if str((it as Dictionary).get("tool", "")) == "trees":
			tree_buttons += 1
	assert_fn.call(tree_buttons == 1, "Toolbar adds exactly one button for planting trees")
	tc.free()
	cam.free()
