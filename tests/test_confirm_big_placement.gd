class_name TestConfirmBigPlacement
extends RefCounted
## Drive the actual placement tool and dialog connections in the main scene.


static func run(assert_fn: Callable) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var scene: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	tree.root.add_child(scene)
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(12.0)
	world.funds = 1000000
	world.command_bus.place_road(Vector2i(2, 10), Vector2i(35, 10), "street")
	scene.call("bind_world", world)
	(scene.get_node("MainMenu") as MainMenu).close()
	var tool: ToolController = scene.get("tool_controller")
	var card: ConsequenceCard = scene.get_node_or_null("ConsequenceCard") as ConsequenceCard
	assert_fn.call(card != null, "The main scene creates the placement card")
	if card == null:
		scene.queue_free()
		return
	var funds: int = world.funds
	var refusal: Array[String] = []
	world.action_failed.connect(func(reason: String) -> void: refusal.append(reason))
	world.funds = 0
	_place(tool, "nuclear_plant", Vector2i(15, 11))
	assert_fn.call(not card.visible and world.funds == 0 and world.utilities.utility_buildings.is_empty()
		and not refusal.is_empty() and "Not enough funds" in refusal.back(),
		"A plant the city cannot afford explains why instead of opening a confirmation")
	world.funds = funds
	_place(tool, "water_tower", Vector2i(7, 9))
	assert_fn.call(not card.visible and world.funds == funds - 1500, "A cheap, safe tower builds immediately")
	funds = world.funds
	var upkeep: int = world.utilities.total_upkeep()
	var plant: Vector2i = Vector2i(15, 11)
	_place(tool, "nuclear_plant", plant)
	assert_fn.call(card.visible and "Nuclear Power Plant" in card.title and card.dialog_text.contains(UiTheme.money(60000))
		and card.dialog_text.contains(UiTheme.money(1500)) and card.dialog_text.contains(UiTheme.number(3200)),
		"The placement tool opens a card showing the plant's cost, upkeep and power")
	assert_fn.call(world.funds == funds and world.utilities.utility_buildings.size() == 1, "Opening the card leaves the city's funds and buildings alone")
	card.get_cancel_button().pressed.emit()
	assert_fn.call(not card.visible and not tool.place_confirmed("nuclear_plant", plant) and world.funds == funds,
		"Cancel closes the card and clears the pending build")

	_place(tool, "nuclear_plant", plant)
	card.get_ok_button().pressed.emit()
	var balance: Dictionary = world.utilities.get_balance(world, "power_plant")
	assert_fn.call(not card.visible and world.funds == funds - 60000 and world.utilities.total_upkeep() == upkeep + 1500
		and int(balance["supply"]) == 3200, "Build places the plant once with the previewed cost, upkeep and supply")
	card.confirmed.emit()
	assert_fn.call(world.funds == funds - 60000, "A repeated confirmation cannot spend again")

	funds = world.funds
	_place(tool, "gas_plant", Vector2i(25, 11))
	assert_fn.call(card.visible and card.dialog_text.contains("Fire (medium)") and world.funds == funds,
		"A lower-cost fire risk still needs confirmation")
	card.get_cancel_button().pressed.emit()
	_check_bulldoze(assert_fn, world, tool, card)
	scene.queue_free()


static func _place(tool: ToolController, service: String, tile: Vector2i) -> void:
	tool.tool_state.set_mode(ToolState.Mode.UTILITY)
	tool.tool_state.service_id = service
	tool.tool_state.begin_drag(tile)
	tool._commit_drag()


static func _check_bulldoze(check: Callable, world: SimWorld, tool: ToolController, card: ConsequenceCard) -> void:
	var first: Vector2i = Vector2i(2, 9)
	var last: Vector2i = Vector2i(5, 11)
	var funds: int = world.funds
	_bulldoze(tool, first, last)
	check.call(card.visible and card.title == "Confirm demolition" and card.get_cancel_button().has_focus(), "Large bulldoze opens a confirmation with Cancel focused")
	check.call(card.dialog_text.contains("12 tiles") and card.dialog_text.contains("Refund  $0") and card.dialog_text.contains("Clearance cost  $0"), "Shows actual area, refund and clearance fee")
	check.call(world.road_graph.has_road(Vector2i(3, 10)) and world.funds == funds, "Opening confirms before removing roads or changing funds")
	card.get_cancel_button().pressed.emit()
	check.call(not card.visible and world.road_graph.has_road(Vector2i(3, 10)) and not tool.bulldoze_confirmed(Rect2i(first, Vector2i(4, 3))), "Cancel leaves the road and clears pending demolition")
	_bulldoze(tool, first, last)
	card.get_ok_button().pressed.emit()
	check.call(not card.visible and not world.road_graph.has_road(Vector2i(3, 10)) and world.funds == funds, "Confirm performs the existing demolition with no fictional refund")
	check.call(not tool.bulldoze_confirmed(Rect2i(first, Vector2i(4, 3))), "Repeated confirmation cannot demolish a second time")
	_bulldoze(tool, Vector2i(8, 10), Vector2i(8, 10))
	check.call(not card.visible and not world.road_graph.has_road(Vector2i(8, 10)), "An ordinary single tile bulldoze stays immediate")
	var landfill: Vector2i = Vector2i(30, 24)
	check.call(world.command_bus.place_service(landfill, "landfill"), "Build a landfill for the clearance fee test")
	for site: Dictionary in world.services.service_buildings.values():
		if str(site["def_id"]) == "landfill":
			site["landfill_fill"] = float(world.services.get_def("landfill")["fill_capacity"])
	var fee: int = world.services.landfill_clearance_cost(Rect2i(landfill, Vector2i.ONE))
	funds = world.funds
	_bulldoze(tool, landfill, landfill)
	check.call(fee > 0 and card.visible and card.dialog_text.contains("Clearance cost  " + UiTheme.money(fee)) and world.funds == funds, "Even one tile of a full landfill confirms the actual fee before payment")
	card.get_cancel_button().pressed.emit()
	check.call(world.funds == funds and world.services.landfill_clearance_cost(Rect2i(landfill, Vector2i.ONE)) == fee, "Cancel keeps the full landfill and funds")
	_bulldoze(tool, landfill, landfill)
	card.get_ok_button().pressed.emit()
	check.call(world.funds == funds - fee and world.services.landfill_clearance_cost(Rect2i(landfill, Vector2i.ONE)) == 0, "The confirmed landfill fee is charged exactly once")
	_place(tool, "gas_plant", Vector2i(25, 11))
	check.call(card.visible and card.ok_button_text == "Build", "Placement confirmation still shows Build after demolition")
	card.get_cancel_button().pressed.emit()


static func _bulldoze(tool: ToolController, first: Vector2i, last: Vector2i) -> void:
	tool.tool_state.set_mode(ToolState.Mode.BULLDOZE)
	tool.tool_state.begin_drag(first)
	tool.tool_state.update_hover(last)
	tool._commit_drag()
