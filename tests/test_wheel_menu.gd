class_name TestWheelMenu
extends RefCounted
## Every tool in the build menus is on the wheel, and picking it there takes the same tool in hand.


static func run(assert_fn: Callable) -> void:
	_test_catalogue(assert_fn)
	_test_pick(assert_fn)
	_test_keys(assert_fn)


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
