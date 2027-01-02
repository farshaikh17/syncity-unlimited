class_name TestWheelMenu
extends RefCounted
## Every tool in the build menus is on the wheel, and picking it there takes the same tool in hand.


static func run(assert_fn: Callable) -> void:
	_test_catalogue(assert_fn)
	_test_pick(assert_fn)
	_test_keys(assert_fn)
	var detached: BottomToolbar = BottomToolbar.new()
	assert_fn.call(is_equal_approx(detached.menu_top(), 720.0 - UiTheme.DESK_HEIGHT), "Detached toolbar reports a safe menu edge")
	detached.free()
	await _test_bubbles(assert_fn)


static func _test_catalogue(assert_fn: Callable) -> void:
	var book: Dictionary = WheelCatalogue.build(false)
	var seen: Dictionary = {}
	var crowded: PackedStringArray = []
	for group: Dictionary in WheelCatalogue.GROUPS:
		for tab: Dictionary in book[str(group["id"])] as Array:
			var entries: Array = tab["entries"] as Array
			for number: int in WheelCatalogue.page_count(entries):
				var shown: Array = WheelCatalogue.page(entries, number)
				if shown.size() + (1 if entries.size() > WheelCatalogue.SLICES else 0) > WheelCatalogue.SLICES:
					crowded.append(str(tab["name"]))
				for entry: Dictionary in shown:
					seen["%s/%d" % [entry["category"], entry["index"]]] = true
	var missing: PackedStringArray = []
	for category: String in BottomToolbar.ITEMS:
		var items: Array = BottomToolbar.ITEMS[category] as Array
		for i: int in items.size():
			if not seen.has("%s/%d" % [category, i]):
				missing.append(str((items[i] as Dictionary)["label"]))
	assert_fn.call(missing.is_empty(), "Every tool is on the wheel (missing: %s)" % ", ".join(missing))
	assert_fn.call(crowded.is_empty(), "No ring has more than eight slices (%s)" % ", ".join(crowded))
	var doubled: PackedStringArray = []
	var silent: PackedStringArray = []
	for tabs: Array in WheelCatalogue.build().values():
		for tab: Dictionary in tabs:
			var names: Dictionary = {}
			for entry: Dictionary in tab["entries"] as Array:
				if names.has(entry["name"]):
					doubled.append(str(entry["name"]))
				names[entry["name"]] = true
				if WheelCatalogue.plain_text(entry["item"] as Dictionary, {}).is_empty():
					silent.append(str(entry["name"]))
	assert_fn.call(doubled.is_empty(), "No ring shows one name twice (%s)" % ", ".join(doubled))
	assert_fn.call(silent.is_empty(), "Every tool has a short text (%s)" % ", ".join(silent))
	var groups: int = WheelCatalogue.GROUPS.size() + 1
	assert_fn.call(groups <= WheelCatalogue.SLICES, "The first ring, with Remove, has at most eight slices")


static func _test_pick(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(7, 32, 32)
	var tc: ToolController = ToolController.new()
	tc.sim_world = world
	var bar: BottomToolbar = BottomToolbar.new()
	bar.setup(tc)
	bar.set_wheel_mode(true)
	var wrong: PackedStringArray = []
	var picked: int = 0
	for category: String in BottomToolbar.ITEMS:
		var items: Array = BottomToolbar.ITEMS[category] as Array
		for i: int in items.size():
			var item: Dictionary = items[i] as Dictionary
			tc.tool_state.set_mode(ToolState.Mode.NONE)
			if not bar.pick(category, i):
				continue # locked, or switched off
			picked += 1
			var ok: bool = bar.current_item() == item and tc.tool_state.mode != ToolState.Mode.NONE
			if item.has("panel"):
				ok = tc.tool_state.mode == ToolState.Mode.NONE
			elif item.has("service") and not WalkPaths.KINDS.has(str(item["service"])):
				ok = ok and tc.tool_state.service_id == str(item["service"])
			elif item.has("road"):
				ok = ok and tc.tool_state.road_type == str(item["road"])
			elif item.has("zone"):
				ok = ok and tc.tool_state.zone_type == int(item["zone"])
			if not ok:
				wrong.append("%s/%s" % [category, item["label"]])
	assert_fn.call(picked > 20 and wrong.is_empty(), "Picking on the wheel takes that tool in hand (%d picked; wrong: %s)" % [picked, ", ".join(wrong)])
	assert_fn.call(not bar.cards_are_open() and not bar._root_box.visible, "The old rail and drawer stay hidden")
	bar.free()
	tc.free()


static func _test_keys(assert_fn: Callable) -> void:
	var bar: BottomToolbar = BottomToolbar.new()
	var tc: ToolController = ToolController.new()
	tc.sim_world = SimWorld.new(7, 32, 32)
	bar.setup(tc)
	bar.set_wheel_mode(true)
	var asked: Array[String] = []
	bar.wheel_wanted.connect(func(category: String) -> void: asked.append(category))
	bar.press_category("homes")
	assert_fn.call(asked == (["homes"] as Array[String]) and not bar.cards_are_open(), "A number key opens the wheel, not the old drawer")
	bar.press_category("bulldoze")
	assert_fn.call(tc.tool_state.mode == ToolState.Mode.BULLDOZE, "Bulldoze is still one key")
	bar.free()
	tc.free()


## Both ways in reach every group, and moving the Build button is not pressing it.
static func _test_bubbles(assert_fn: Callable) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var world: SimWorld = SimWorld.new(7, 32, 32)
	var tc: ToolController = ToolController.new()
	tc.sim_world = world
	var bar: BottomToolbar = BottomToolbar.new()
	tree.root.add_child(bar)
	bar.setup(tc)
	bar.set_wheel_mode(true)
	var menu: WheelMenu = WheelMenu.new()
	tree.root.add_child(menu)
	menu.setup(bar, tc)
	await tree.process_frame
	var build: Button = menu.find_child("BuildButton", true, false) as Button
	build.pressed.emit()
	var bubbles: PackedStringArray = []
	for child: Node in menu._bubbles.get_children():
		bubbles.append(str(child.get_meta("label")))
	menu.open()
	var ring: PackedStringArray = []
	for slice: Dictionary in menu.slices():
		ring.append(str(slice["name"]))
	assert_fn.call(bubbles == ring and bubbles.size() == WheelCatalogue.GROUPS.size() + 1, "Bubbles and the wheel offer the same groups (%s | %s)" % [", ".join(bubbles), ", ".join(ring)])
	var reached: int = 0
	for i: int in WheelCatalogue.GROUPS.size():
		menu.close()
		build.pressed.emit()
		(menu._bubbles.get_child(i) as Button).pressed.emit()
		var from_bubble: bool = menu._ring.visible and menu._group == str(WheelCatalogue.GROUPS[i]["id"]) and menu._bubbles.visible
		menu.back()
		var back_to_groups: bool = menu._ring.visible and menu._group.is_empty()
		menu.press_slice(i)
		if from_bubble and back_to_groups and menu._group == str(WheelCatalogue.GROUPS[i]["id"]):
			reached += 1
	assert_fn.call(reached == WheelCatalogue.GROUPS.size(), "Every group opens from its bubble and from the wheel, and the middle goes back (%d)" % reached)
	menu.close()
	var before: Vector2 = menu.hub()
	var down: InputEventMouseButton = InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.global_position = before
	menu._drag_build(down)
	var move: InputEventMouseMotion = InputEventMouseMotion.new()
	move.global_position = Vector2(-500, -500)
	menu._drag_build(move)
	build.pressed.emit()
	var area: Vector2 = menu._root.get_viewport_rect().size
	var after: Vector2 = menu.hub()
	assert_fn.call(after.distance_to(before) > 50.0 and Rect2(Vector2.ZERO, area).has_point(after) and not menu.is_open(), "Dragging moves Build, keeps it on screen and does not open it")
	var outside: PackedStringArray = []
	var total: int = bubbles.size()
	for share: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0.5, 0.5)]:
		menu._spot = share
		for i: int in total:
			var at: Vector2 = WheelBubbles.spot(i, total, menu.hub(), Vector2(1280, 720))
			if not Rect2(0, 0, 1280, 720).grow(-WheelBubbles.SIZE * 0.5 + 1.0).has_point(at):
				outside.append("%s %d %s" % [share, i, at])
	if area == Vector2(1280, 720):
		assert_fn.call(outside.is_empty(), "Bubbles stay on screen wherever Build is (%s)" % "; ".join(outside))
	menu.free()
	bar.free()
	tc.free()
