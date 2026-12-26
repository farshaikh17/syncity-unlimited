extends RefCounted
## V3-881 T04: verify every menu button and card does what it says across ui/.
## Covers:
## - TopBar navigation, speed controls, and city wants card
## - BottomToolbar 9 dock groups, sub-tab switching, and tray fold/unfold
## - BottomToolbar build cards: all categories, item modes, tool state, and locking
## - UndoBar undo/redo action triggers and UI states
## - PlanBar planning mode, build, and discard
## - MainMenu in-game actions (Save, Photo, Cheats, Quit, Back) and page traversal


static func run(check: Callable) -> void:
	print("--- Test T04: Menu Buttons and Cards ---")
	_test_top_bar(check)
	_test_dock_groups_and_subtabs(check)
	_test_every_build_card(check)
	_test_undo_redo_bar(check)
	_test_plan_bar(check)
	_test_main_menu_actions(check)


static func _test_top_bar(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.city_name = "Oakhaven"
	world.funds = 250000
	var bar: TopBar = TopBar.new()
	bar.setup(world)

	# 1. Speeds
	var speeds_seen: Array[int] = []
	bar.speed_selected.connect(func(spd: int) -> void: speeds_seen.append(spd))
	check.call(bar.get_speed() == 1, "T04 TopBar: starts at speed 1")
	for s: int in [0, 2, 3, 1]:
		bar.select_speed(s)
		check.call(bar.get_speed() == s, "T04 TopBar: select_speed(%d) updates speed" % s)
		check.call(not speeds_seen.is_empty() and speeds_seen[-1] == s, "T04 TopBar: speed_selected emitted %d" % s)

	# 2. Nav buttons: City Hall, Graphs, World, Menu
	var toggled: Dictionary = {
		"budget": false,
		"graphs": false,
		"world": false,
		"menu": false,
	}
	bar.budget_toggled.connect(func() -> void: toggled["budget"] = true)
	bar.graphs_toggled.connect(func() -> void: toggled["graphs"] = true)
	bar.world_toggled.connect(func() -> void: toggled["world"] = true)
	bar.menu_requested.connect(func() -> void: toggled["menu"] = true)

	check.call(bar._nav_buttons.size() == 4, "T04 TopBar: has exactly 4 navigation buttons")
	bar._nav_buttons[0].pressed.emit()
	check.call(toggled["budget"], "T04 TopBar: City Hall button emits budget_toggled")
	bar._nav_buttons[1].pressed.emit()
	check.call(toggled["graphs"], "T04 TopBar: Graphs button emits graphs_toggled")
	bar._nav_buttons[2].pressed.emit()
	check.call(toggled["world"], "T04 TopBar: World button emits world_toggled")
	bar._nav_buttons[3].pressed.emit()
	check.call(toggled["menu"], "T04 TopBar: Menu button emits menu_requested")

	# 3. Wants card
	var demand_emitted: Array[bool] = [false]
	bar.demand_toggled.connect(func() -> void: demand_emitted[0] = true)
	check.call(bar._cards.size() >= 2, "T04 TopBar: cards include city wants")
	var wants_card: PanelContainer = bar._cards[1]
	var click_ev: InputEventMouseButton = InputEventMouseButton.new()
	click_ev.pressed = true
	click_ev.button_index = MOUSE_BUTTON_LEFT
	wants_card.gui_input.emit(click_ev)
	check.call(demand_emitted[0], "T04 TopBar: clicking City wants card emits demand_toggled")

	# 4. Status and weather
	bar.set_weather("Sunny", "Heatwave warning")
	check.call(bar._alarm_panel.visible and bar._alarm_label.text == "Heatwave warning", "T04 TopBar: set_weather updates alarm banner")
	bar.show_status("Road connected")
	check.call(bar.get_status_message() == "Road connected", "T04 TopBar: show_status updates status banner")

	bar.free()


static func _test_dock_groups_and_subtabs(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	var tool: ToolController = ToolController.new()
	tool.setup(world, null)
	var bar: BottomToolbar = BottomToolbar.new()
	bar.setup(tool)

	# Verify 9 dock groups
	check.call(bar._category_buttons.size() == 9, "T04 BottomToolbar: dock has 9 group buttons")
	for g: Dictionary in BottomToolbar.DOCK_GROUPS:
		var gid: String = str(g["id"])
		var btn: Button = bar._category_buttons[gid] as Button
		check.call(btn != null, "T04 BottomToolbar: dock button '%s' exists" % gid)
		var cats: Array = g["cats"] as Array
		var default_cat: String = str(cats[0])

		btn.pressed.emit()
		check.call(bar.get_open_category() == default_cat, "T04 BottomToolbar: dock '%s' opens default category '%s'" % [gid, default_cat])
		check.call(btn.button_pressed, "T04 BottomToolbar: dock button '%s' is pressed" % gid)

		# Sub-tab checks for multi-category groups
		if cats.size() > 1:
			check.call(bar._subtab_row.visible, "T04 BottomToolbar: group '%s' shows sub-tabs" % gid)
			check.call(bar._subtab_buttons.size() == cats.size(), "T04 BottomToolbar: group '%s' has %d sub-tab buttons" % [gid, cats.size()])
			for cat_v: Variant in cats:
				var cid: String = str(cat_v)
				var sub_btn: Button = bar._subtab_buttons.get(cid, null) as Button
				check.call(sub_btn != null, "T04 BottomToolbar: sub-tab '%s' exists in group '%s'" % [cid, gid])
				sub_btn.pressed.emit()
				check.call(bar.get_open_category() == cid, "T04 BottomToolbar: sub-tab '%s' opens category" % cid)
				var active_sub: Button = bar._subtab_buttons.get(cid, null) as Button
				check.call(active_sub != null and active_sub.button_pressed, "T04 BottomToolbar: sub-tab '%s' is pressed" % cid)

	# Category direct modes: select and bulldoze
	bar.open_category("select")
	check.call(tool.tool_state.mode == ToolState.Mode.NONE, "T04 Category 'select' sets mode NONE")
	bar.open_category("bulldoze")
	check.call(tool.tool_state.mode == ToolState.Mode.BULLDOZE, "T04 Category 'bulldoze' sets mode BULLDOZE")

	# Test tray fold and un-fold
	bar.open_category("roads")
	bar.fold_tray()
	check.call(bar.is_folded() and not bar._tray.visible, "T04 BottomToolbar: fold_tray() hides cards tray")
	var open_cat: String = bar.get_open_category()
	bar.press_category(open_cat)
	check.call(not bar.is_folded() and bar._tray.visible, "T04 BottomToolbar: pressing open category un-folds tray")

	bar.free()
	tool.free()


static func _test_every_build_card(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.milestones.enforce_unlocks = false # ensure all tools are unlocked for card testing
	var tool: ToolController = ToolController.new()
	tool.setup(world, null)
	var bar: BottomToolbar = BottomToolbar.new()
	bar.setup(tool)

	var jams_emitted: Array[bool] = [false]
	var lines_emitted: Array[bool] = [false]
	bar.jams_panel_requested.connect(func() -> void: jams_emitted[0] = true)
	bar.lines_panel_requested.connect(func() -> void: lines_emitted[0] = true)

	var card_count: int = 0
	for cat_id_v: Variant in BottomToolbar.ITEMS.keys():
		var cat_id: String = str(cat_id_v)
		var items: Array = BottomToolbar.ITEMS[cat_id] as Array
		bar.open_category(cat_id)
		check.call(bar._cards.size() == items.size(), "T04 Cards: category '%s' tray contains %d cards" % [cat_id, items.size()])

		for btn_v: Variant in bar._cards.keys():
			var btn: Button = btn_v as Button
			var item: Dictionary = bar._cards[btn] as Dictionary
			var label_str: String = str(item["label"])
			card_count += 1

			# Validate label and text
			check.call(not label_str.is_empty(), "T04 Card '%s' has non-empty label" % label_str)
			check.call(not str(item.get("text", "")).is_empty(), "T04 Card '%s' has non-empty description" % label_str)

			# Validate CardPicture id
			var pic_id: String = CardPicture.id_of(item)
			check.call(not pic_id.is_empty(), "T04 Card '%s' resolves picture id '%s'" % [label_str, pic_id])

			# Unlocked state check
			check.call(not btn.disabled, "T04 Card '%s' is enabled when unlocks unenforced" % label_str)
			check.call(btn.tooltip_text.contains(label_str), "T04 Card '%s' tooltip contains label" % label_str)

			# Click/select card and verify it does what it says
			bar._select_card(btn)
			var state: ToolState = tool.tool_state

			if item.has("panel"):
				var p: String = str(item["panel"])
				if p == "jams":
					check.call(jams_emitted[0], "T04 Card '%s' emitted jams_panel_requested" % label_str)
					jams_emitted[0] = false
				elif p == "lines":
					check.call(lines_emitted[0], "T04 Card '%s' emitted lines_panel_requested" % label_str)
					lines_emitted[0] = false
			elif WalkPaths.KINDS.has(str(item.get("service", ""))):
				check.call(state.mode == ToolState.Mode.PATH and state.path_kind == str(item["service"]), "T04 Card '%s' sets mode PATH (%s)" % [label_str, state.path_kind])
			elif item.has("tool"):
				var tid: String = str(item["tool"])
				var expected_mode: ToolState.Mode = ToolState.Mode.NONE
				match tid:
					"roundabout": expected_mode = ToolState.Mode.ROUNDABOUT
					"footbridge": expected_mode = ToolState.Mode.FOOTBRIDGE
					"flyover": expected_mode = ToolState.Mode.FLYOVER
					"reshape": expected_mode = ToolState.Mode.RESHAPE
					"bus_lane": expected_mode = ToolState.Mode.BUS_LANE
					"lanes": expected_mode = ToolState.Mode.LANES
					"trucks": expected_mode = ToolState.Mode.TRUCKS
					"toll": expected_mode = ToolState.Mode.TOLL
					"interchange", "cloverleaf", "trumpet": expected_mode = ToolState.Mode.INTERCHANGE
					"flip": expected_mode = ToolState.Mode.FLIP
					"junction_lights", "junction_stop": expected_mode = ToolState.Mode.JUNCTION
					_: expected_mode = ToolState.Mode.RAMP
				check.call(state.mode == expected_mode, "T04 Card '%s' sets mode for tool '%s'" % [label_str, tid])
			elif item.has("transit"):
				check.call(state.mode == ToolState.Mode.TRANSIT and state.transit_mode == str(item["transit"]), "T04 Card '%s' sets mode TRANSIT (%s)" % [label_str, state.transit_mode])
			elif item.has("road"):
				check.call(state.mode == ToolState.Mode.ROAD and state.road_type == str(item["road"]), "T04 Card '%s' sets mode ROAD (%s)" % [label_str, state.road_type])
			elif item.has("zone"):
				check.call(state.mode == ToolState.Mode.ZONE and state.zone_type == int(item["zone"]), "T04 Card '%s' sets mode ZONE (%d)" % [label_str, state.zone_type])
			elif item.has("waterfront"):
				check.call(state.mode == ToolState.Mode.WATERFRONT and state.waterfront_kind == BottomToolbar.WATERFRONT_KINDS[str(item["waterfront"])], "T04 Card '%s' sets mode WATERFRONT" % label_str)
			elif item.has("service"):
				var sid: String = str(item["service"])
				var is_util: bool = world.utilities.has_def(sid)
				var exp_mode: ToolState.Mode = ToolState.Mode.UTILITY if is_util else ToolState.Mode.SERVICE
				check.call(state.mode == exp_mode and state.service_id == sid, "T04 Card '%s' sets mode %s (%s)" % [label_str, "UTILITY" if is_util else "SERVICE", sid])

			# Verify description explanation
			bar._explain(btn)
			check.call(bar._info_name.text == label_str, "T04 Card '%s' explains name" % label_str)
			check.call(not bar._info.text.is_empty(), "T04 Card '%s' explains details" % label_str)

	check.call(card_count >= 140, "T04 Cards: verified all %d cards across all categories" % card_count)

	# Verify card locking with milestones enforced
	world.milestones.enforce_unlocks = true
	world.options.beginner = false
	bar.open_category("future")
	var locked_found: bool = false
	for btn_v: Variant in bar._cards.keys():
		var btn: Button = btn_v as Button
		if btn.disabled:
			locked_found = true
			var item: Dictionary = bar._cards[btn] as Dictionary
			check.call(btn.tooltip_text.contains("Opens at ") or btn.tooltip_text.contains("Locked"), "T04 Locked card '%s' tooltip explains lock requirement" % str(item["label"]))
	check.call(locked_found, "T04 Cards: locked cards are disabled and explain lock condition")

	bar.free()
	tool.free()


static func _test_undo_redo_bar(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.funds = 100000
	world.milestones.enforce_unlocks = false
	var bar: UndoBar = UndoBar.new()
	bar.setup(world)

	var messages: Array[String] = []
	bar.message.connect(func(msg: String) -> void: messages.append(msg))

	check.call(bar._undo_btn.disabled, "T04 UndoBar: undo initially disabled")
	check.call(not bar._redo_btn.visible, "T04 UndoBar: redo initially hidden")

	# Place a street to create an undo step
	world.command_bus.place_road(Vector2i(5, 5), Vector2i(15, 5), "street")
	check.call(not bar._undo_btn.disabled, "T04 UndoBar: undo enabled after placing road")

	# Undo
	bar.do_undo()
	check.call(world.road_graph.road_tiles.is_empty(), "T04 UndoBar: do_undo() takes back the road")
	check.call(bar._undo_btn.disabled, "T04 UndoBar: undo disabled after taking back only step")
	check.call(bar._redo_btn.visible and not bar._redo_btn.disabled, "T04 UndoBar: redo visible and enabled after undo")
	check.call(not messages.is_empty(), "T04 UndoBar: undo emits feedback message")

	# Redo
	bar.do_redo()
	check.call(not world.road_graph.road_tiles.is_empty(), "T04 UndoBar: do_redo() restores the road")
	check.call(not bar._undo_btn.disabled, "T04 UndoBar: undo re-enabled after redo")
	check.call(not bar._redo_btn.visible or bar._redo_btn.disabled, "T04 UndoBar: redo finished")

	bar.free()


static func _test_plan_bar(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.funds = 100000
	world.milestones.enforce_unlocks = false
	var tool: ToolController = ToolController.new()
	var camera: CameraRig = CameraRig.new()
	var view: PlanView = PlanView.new()
	var bar: PlanBar = PlanBar.new()
	bar.setup(world, tool, camera, view)

	check.call(bar.plan == null, "T04 PlanBar: starts outside planning mode")
	check.call(bar._button.visible, "T04 PlanBar: Plan button visible initially")
	check.call(not bar._panel.visible, "T04 PlanBar: plan details panel hidden initially")

	# Start planning
	bar.start()
	check.call(bar.plan != null, "T04 PlanBar: start() creates PlanMode")
	check.call(not bar._button.visible, "T04 PlanBar: Plan button hidden while planning")
	check.call(bar._panel.visible, "T04 PlanBar: plan details panel visible while planning")

	# Plan a road
	bar.plan.draft.command_bus.place_road(Vector2i(5, 10), Vector2i(15, 10), "road")
	bar._refresh()
	check.call(bar.plan.commands.size() == 1, "T04 PlanBar: road added to plan commands")
	check.call(world.road_graph.road_tiles.is_empty(), "T04 PlanBar: real city has no roads yet")

	# Discard
	bar.discard()
	check.call(bar.plan == null, "T04 PlanBar: discard() clears plan")
	check.call(world.road_graph.road_tiles.is_empty(), "T04 PlanBar: real city unchanged after discard")
	check.call(bar._button.visible, "T04 PlanBar: Plan button restored after discard")

	# Start again and build
	bar.start()
	bar.plan.draft.command_bus.place_road(Vector2i(5, 10), Vector2i(15, 10), "road")
	var plan_cost: int = bar.plan.cost()
	var start_funds: int = world.funds
	bar.build()
	check.call(bar.plan == null, "T04 PlanBar: build() completes planning")
	check.call(not world.road_graph.road_tiles.is_empty(), "T04 PlanBar: real city has the built road")
	check.call(world.funds == start_funds - plan_cost, "T04 PlanBar: world funds charged exactly plan cost")

	bar.free()
	view.free()
	camera.free()
	tool.free()


static func _test_main_menu_actions(check: Callable) -> void:
	var settings: GameSettings = GameSettings.new()
	var menu: MainMenu = MainMenu.new()
	menu.setup(settings)
	menu.ai_player = AiPlayer.new()
	menu.city_name = func() -> String: return "Oakhaven"
	menu.city_options = func() -> Dictionary: return CityOptions.DEFAULTS.duplicate()

	var signals: Dictionary = {
		"save": false,
		"photo": false,
		"cheats": false,
		"quit": false,
		"closed": false,
	}
	menu.save_requested.connect(func() -> void: signals["save"] = true)
	menu.photo_requested.connect(func() -> void: signals["photo"] = true)
	menu.cheats_requested.connect(func() -> void: signals["cheats"] = true)
	menu.quit_requested.connect(func() -> void: signals["quit"] = true)
	menu.closed.connect(func() -> void: signals["closed"] = true)

	# In-game pause menu
	menu.toggle_visible()
	check.call(menu.is_open(), "T04 MainMenu: toggle_visible() opens in-game pause menu")

	# Test Save City
	var save_btn: Button = _find_button(menu, "Save City")
	check.call(save_btn != null, "T04 MainMenu: 'Save City' button exists")
	if save_btn != null:
		save_btn.pressed.emit()
		check.call(signals["save"], "T04 MainMenu: 'Save City' button emits save_requested")

	# Test Take a Photo
	var photo_btn: Button = _find_button(menu, "Take a Photo")
	check.call(photo_btn != null, "T04 MainMenu: 'Take a Photo' button exists")
	if photo_btn != null:
		photo_btn.pressed.emit()
		check.call(signals["photo"], "T04 MainMenu: 'Take a Photo' button emits photo_requested")

	# Test Cheats
	var cheats_btn: Button = _find_button(menu, "Cheats")
	check.call(cheats_btn != null, "T04 MainMenu: 'Cheats' button exists")
	if cheats_btn != null:
		cheats_btn.pressed.emit()
		check.call(signals["cheats"] and not menu.is_open(), "T04 MainMenu: 'Cheats' button emits cheats_requested and closes")

	# Re-open and test Back to City
	menu.toggle_visible()
	var back_btn: Button = _find_button(menu, "Back to Oakhaven")
	check.call(back_btn != null, "T04 MainMenu: 'Back to Oakhaven' button exists")
	if back_btn != null:
		back_btn.pressed.emit()
		check.call(signals["closed"] and not menu.is_open(), "T04 MainMenu: 'Back to City' closes menu")

	# Test Start screen Quit button
	menu.show_start(false)
	var quit_btn: Button = _find_button(menu, "Quit")
	check.call(quit_btn != null, "T04 MainMenu: 'Quit' button exists on start screen")
	if quit_btn != null:
		quit_btn.pressed.emit()
		check.call(signals["quit"], "T04 MainMenu: 'Quit' button emits quit_requested")

	if menu.ai_player != null:
		menu.ai_player.free()
	menu.free()


static func _find_button(node: Node, words: String) -> Button:
	var b: Button = node as Button
	if b != null and (b.text == words or str(b.get_meta("label", "")) == words):
		return b
	for child: Node in node.get_children():
		var found: Button = _find_button(child, words)
		if found != null:
			return found
	return null
