extends RefCounted
## Edit a real route, rather than replacing the line or buying its vehicles again.


static func run(check: Callable) -> void:
	var world := SimWorld.new(9, 96, 96)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 5000000
	world.command_bus.place_road(Vector2i(4, 12), Vector2i(84, 12), "road")
	world.command_bus.place_road(Vector2i(4, 32), Vector2i(84, 32), "road")
	var modes: Array[String] = ["bus", "tram", "train", "metro"]
	for i: int in range(modes.size()):
		var mode: String = modes[i]
		var y: int = 12 + i * 20
		var a := Vector2i(8, y)
		var b := Vector2i(80, y)
		var c := Vector2i(40, y)
		var d := Vector2i(50, y)
		var id: int = world.transit.next_line_id
		var original: Array = [a, b]
		var added: Array = [a, c, b]
		var moved: Array = [a, d, b]
		var built: bool = world.command_bus.build_transit_line(mode, original, 3, "Test " + mode)
		check.call(built, mode + " line can be created for editing")
		if not built:
			continue
		world.command_bus.set_transit_line(id, {"fare": 0.65})
		var line: Dictionary = world.transit.lines[id]
		var previous_path: Array = (line["path"] as Array).duplicate()
		var previous_track: Dictionary = (world.transit.tracks.get(mode, {}) as Dictionary).duplicate()
		var quote: Dictionary = world.transit.edit_plan(world, id, added)
		var balance: int = world.funds
		check.call(bool(quote["ok"]) and int(quote["cost"]) == int(world.transit.get_def(mode)["stop_cost"]), mode + " quote charges only the new stop on existing route")
		check.call(world.command_bus.edit_transit_stops(id, added) and line["stops"] == added and world.funds == balance - int(quote["cost"]), mode + " stop added at quote")
		check.call(world.command_bus.edit_transit_stops(id, moved) and line["stops"] == moved, mode + " stop moved")
		var funds: int = world.funds
		check.call(not world.command_bus.edit_transit_stops(id, [a, Vector2i(-1, y), b]) and world.funds == funds and line["stops"] == moved, mode + " invalid stop refuses without mutation")
		check.call(not world.command_bus.edit_transit_stops(id, [a]), mode + " refuses deletion below minimum")
		world.funds = 0
		check.call(not world.command_bus.edit_transit_stops(id, added) and line["stops"] == moved and world.funds == 0, mode + " unaffordable edit refuses cleanly")
		world.funds = funds
		check.call(world.command_bus.edit_transit_stops(id, original) and line["stops"] == original and world.funds == funds, mode + " removal is free with no refund")
		check.call(line["path"] == previous_path and world.transit.tracks.get(mode, {}) == previous_track, mode + " route and track claims restored")
		check.call(int(line["vehicles"]) == 3 and is_equal_approx(float(line["fare"]), 0.65) and line["name"] == "Test " + mode, mode + " retains fleet, fare and name")
		check.call(world.command_bus.edit_transit_stops(id, moved), mode + " changed route can be saved")
	var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	check.call(loaded != null and loaded.transit.lines.size() == modes.size(), "Edited transit lines survive save/load")
	if loaded != null:
		for id: int in range(1, modes.size() + 1):
			if world.transit.lines.has(id) and loaded.transit.lines.has(id):
				check.call(loaded.transit.lines[id]["stops"] == world.transit.lines[id]["stops"], "Saved edited stops retained in line %d" % id)
	_test_panel(world, check)


static func _test_panel(world: SimWorld, check: Callable) -> void:
	if not world.transit.lines.has(1):
		return
	var controller := ToolController.new()
	controller.setup(world, null)
	var report := TransitPanel.new()
	report.setup(world, null, controller)
	report.toggle_visible()
	var card: Node = report._list.get_node("Line1")
	(card.find_child("EditStops", true, false) as Button).pressed.emit()
	card = report._list.get_node("Line1")
	var editor: Node = card.find_child("StopEditor", true, false)
	check.call(editor != null, "Edit stops button opens the inline editor")
	var original: Array = (world.transit.lines[1]["stops"] as Array).duplicate()
	if editor != null:
		(editor.find_child("AddStop", true, false) as Button).pressed.emit()
		check.call(controller.report_tile_pick.is_valid(), "Add after selects a tile on the map")
		controller.report_tile_pick.call(Vector2i(28, 12))
		var apply: Button = editor.find_child("ApplyStops", true, false) as Button
		check.call(not apply.disabled and world.transit.lines[1]["stops"] == original, "Map selection is only a draft")
		apply.pressed.emit()
		check.call(world.transit.lines[1]["stops"] == [original[0], Vector2i(28, 12), original[1], original[2]], "Apply button changes actual bus route")
		card = report._list.get_node("Line1")
		(card.find_child("EditStops", true, false) as Button).pressed.emit()
		editor = report._list.get_node("Line1").find_child("StopEditor", true, false)
		var select: OptionButton = editor.find_child("StopSelect", true, false) as OptionButton
		select.select(1)
		select.item_selected.emit(1)
		(editor.find_child("MoveStop", true, false) as Button).pressed.emit()
		controller.report_tile_pick.call(Vector2i(30, 12))
		check.call(report._edit_stops[1] == Vector2i(30, 12), "Move edits the selected draft stop")
		(editor.find_child("DeleteStop", true, false) as Button).pressed.emit()
		check.call(report._edit_stops == original, "Delete removes the selected draft stop")
		(editor.find_child("MoveStop", true, false) as Button).pressed.emit()
		report.close()
		check.call(not controller.report_tile_pick.is_valid(), "Closing report cancels pending map selection")
	report.free()
	controller.free()
