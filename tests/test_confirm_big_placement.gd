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
	scene.queue_free()


static func _place(tool: ToolController, service: String, tile: Vector2i) -> void:
	tool.tool_state.set_mode(ToolState.Mode.UTILITY)
	tool.tool_state.service_id = service
	tool.tool_state.begin_drag(tile)
	tool._commit_drag()
