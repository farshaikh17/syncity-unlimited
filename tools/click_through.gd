extends SceneTree
## Hunts for crashes and errors by pressing the game's own buttons: the start screen, every build card (with clicks on
## the land), every window and the buttons inside it, building panels, save, reload and the sample cities.
## Headless is enough: --headless --script res://tools/click_through.gd
## Read the log for SCRIPT ERROR; the "[CLICK]" line above it says what was being pressed.

## Buttons that leave the game or throw the city away.
const SKIP: Array[String] = ["Close", "Quit", "Exit", "Delete", "Start over", "Resign", "New City", "Load", "Region", "Save and Quit", "Return to Region", "Remove"]

var _main: Node
var _pressed: int = 0


func _init() -> void:
	call_deferred("_run")


func _wait(n: int) -> void:
	for i: int in range(n):
		await process_frame


func _say(text: String) -> void:
	print("[CLICK] ", text)


func _buttons(node: Node, out: Array[BaseButton]) -> void:
	if node is CanvasLayer and not (node as CanvasLayer).visible:
		return
	if node is CanvasItem and not (node as CanvasItem).visible:
		return
	if node is BaseButton and not (node as BaseButton).disabled:
		out.append(node as BaseButton)
	for child: Node in node.get_children():
		_buttons(child, out)


func _label(b: BaseButton) -> String:
	if b is Button and not (b as Button).text.is_empty():
		return (b as Button).text
	return b.tooltip_text.get_slice("\n", 0)


func _press(b: BaseButton) -> void:
	_pressed += 1
	if b.toggle_mode:
		b.button_pressed = not b.button_pressed
	b.pressed.emit()


func _press_text(node: Node, text: String) -> bool:
	var found: Array[BaseButton] = []
	_buttons(node, found)
	for b: BaseButton in found:
		if _label(b) == text:
			_say("press " + text)
			_press(b)
			await _wait(4)
			return true
	_say("no button called " + text)
	return false


## The top bar's buttons carry their words in a child label.
func _press_nav(node: Node, text: String) -> void:
	var found: Array[BaseButton] = []
	_buttons(node, found)
	for b: BaseButton in found:
		for l: Node in b.find_children("*", "Label", true, false):
			if (l as Label).text == text:
				_say("press " + text)
				_press(b)
				await _wait(4)
				return
	await _press_text(node, text)


## Presses each button that is showing under `node` once, including ones that appear after a press.
func _press_all(node: Node, what: String, limit: int = 60) -> void:
	var done: Dictionary = {}
	for n: int in range(limit):
		if not is_instance_valid(node):
			return
		var found: Array[BaseButton] = []
		_buttons(node, found)
		var next: BaseButton = null
		for b: BaseButton in found:
			var name: String = _label(b)
			var skip: bool = false
			for s: String in SKIP:
				skip = skip or name.begins_with(s)
			if not skip and not done.has(name) and name != "✕" and name != "Close":
				next = b
				done[name] = true
				break
		if next == null:
			return
		_say("%s: press '%s'" % [what, _label(next)])
		_press(next)
		await _wait(3)


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var e: InputEventKey = InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		root.push_input(e)
	await _wait(2)


func _mouse(at: Vector2, down: bool) -> void:
	var move: InputEventMouseMotion = InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	root.push_input(move)
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = at
	e.global_position = at
	e.pressed = down
	root.push_input(e)
	await _wait(2)


func _use_tool_on_land() -> void:
	for pair: Array in [[Vector2(640, 420), Vector2(760, 470)], [Vector2(560, 300), Vector2(560, 300)]]:
		await _mouse(pair[0], true)
		await _mouse(pair[0], false)
		await _mouse(pair[1], true)
		await _mouse(pair[1], false)
	await _key(KEY_ENTER)
	await _key(KEY_ESCAPE)


## A wide dry, flat place to click on.
func _dry_patch(world: SimWorld) -> Vector2i:
	var t: TerrainMap = world.terrain
	for r: int in range(0, t.width / 2, 8):
		for d: Vector2i in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var c: Vector2i = Vector2i(t.width / 2, t.height / 2) + d * r
			var wet: bool = false
			for y: int in range(-12, 13, 3):
				for x: int in range(-12, 13, 3):
					wet = wet or not (c.x + x >= 0 and c.y + y >= 0 and c.x + x < t.width and c.y + y < t.height) or t.is_water_tile(c.x + x, c.y + y) or world.road_graph.has_road(c + Vector2i(x, y))
			if not wet:
				return c
	return Vector2i(t.width / 2, t.height / 2)


## Opens one building of every kind and presses what its panel offers (upgrades included).
func _inspect_all(world: SimWorld) -> void:
	var inspector: BuildingInfoPanel = _main.get("building_info_panel") as BuildingInfoPanel
	for id: String in ["police_station", "fire_station", "health_clinic", "hospital", "elementary_school", "landfill", "coal_plant", "water_tower"]:
		var placed: bool = false
		for y: int in range(20, world.terrain.height - 20, 3):
			for x: int in range(20, world.terrain.width - 20, 3):
				if not placed and world.get_placement_problem(id, Vector2i(x, y)) == "" and world.road_graph.has_road(Vector2i(x, y - 1)):
					placed = world.command_bus.place_service(Vector2i(x, y), id)
					if placed:
						_say("inspect new " + id)
						inspector.inspect_tile(Vector2i(x, y))
						await _wait(3)
						await _press_all(inspector, "building " + id, 25)
		if not placed:
			_say("could not place " + id)
	for n: int in range(3):
		world.tick(30)
	await _wait(2)
	var seen: Dictionary = {}
	for building: Variant in world.buildings.values():
		var data: Dictionary = building as Dictionary
		var kind: String = str(data.get("service_id", data.get("def_id", data.get("type", ""))))
		if seen.has(kind) or not data.has("origin"):
			continue
		seen[kind] = true
		_say("inspect " + kind)
		inspector.inspect_tile(data["origin"] as Vector2i)
		await _wait(3)
		await _press_all(inspector, "building " + kind, 25)
		for n: int in range(3):
			world.tick(30)
		await _wait(2)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await _wait(5)
	var menu: MainMenu = _main.get("main_menu") as MainMenu
	await _press_text(menu, "New City")
	await _press_text(menu, "Start Building")
	await _wait(20)
	var world: SimWorld = _main.get("sim_world") as SimWorld
	_say("city made: %s, %d tiles wide" % [world != null, world.terrain.width])
	world.milestones.unlock_all()
	world.funds = 5000000
	_say("plot %d, road tiles %d" % [MainMenu.new_city_plot, world.road_graph.road_tiles.size()])
	var cam: CameraRig = _main.get_node("CameraRig") as CameraRig
	var dry: Vector2i = _dry_patch(world)
	cam.edge_pan_enabled = false
	cam.look_at_point(world.terrain.tile_to_world(dry.x, dry.y), 120.0)
	await _wait(60)
	var toolbar: BottomToolbar = _main.get_node("BottomToolbar") as BottomToolbar
	for group: Dictionary in BottomToolbar.DOCK_GROUPS:
		for cat: Variant in group["cats"] as Array:
			toolbar.open_category(str(cat))
			await _wait(3)
			var labels: Array[String] = []
			for b: Variant in toolbar.get("_cards").keys():
				labels.append(str((toolbar.get("_cards")[b] as Dictionary)["label"]))
			for label: String in labels:
				_say("tool %s / %s" % [cat, label])
				toolbar.open_tool(str(cat), label)
				await _wait(3)
				await _use_tool_on_land()
				var tc: ToolController = _main.get_node("ToolController") as ToolController
				_say("  mode %d over %s, roads %d, buildings %d %s" % [tc.tool_state.mode, str(tc.tool_state.hovered_tile), world.road_graph.road_tiles.size(), world.buildings.size(), world.last_action_error])
	_say("after every tool: %d buildings, %d road tiles" % [world.buildings.size(), world.road_graph.road_tiles.size()])
	for month: int in range(6):
		world.tick(30)
		await _wait(2)
	for panel_name: String in ["BudgetPanel", "TransitPanel", "DemandPanel", "GraphPanel", "AdvisorPanel", "TrafficPanel"]:
		var panel: Node = _main.get_node_or_null(panel_name)
		if panel == null:
			_say("no " + panel_name)
			continue
		if panel.has_method("toggle_visible"):
			panel.call("toggle_visible")
		elif panel.has_method("toggle_next"):
			panel.call("toggle_next")
		await _wait(5)
		await _press_all(panel, panel_name)
		await _key(KEY_ESCAPE)
	var top: Node = _main.get_node("TopBar")
	for text: String in ["City Hall", "Graphs", "World", "Menu", "Settings"]:
		menu = _main.get("main_menu") as MainMenu
		await _press_nav(top, text)
		await _wait(6)
		for child: Node in _main.get_children():
			if child is CanvasLayer and child != top and child != toolbar and (child as CanvasLayer).visible and str(child.name) in ["MainMenu", "WorldPanel", "BudgetPanel", "GraphPanel"]:
				await _press_all(child, text, 40)
		await _key(KEY_ESCAPE)
		await _key(KEY_ESCAPE)
		if menu.is_open():
			menu.close()
	for month: int in range(12):
		world.tick(30)
		await _wait(1)
	var people: int = world.demand_model.pop_total
	_say("save: %s" % str(_main.call("_save_city_under_name", "Click Test")))
	await _wait(5)
	_say("reload")
	_main.call("_load_city", "")
	await _wait(20)
	var again: SimWorld = _main.get("sim_world") as SimWorld
	_say("reloaded, same people: %s (%d and %d)" % [again.demand_model.pop_total == people, people, again.demand_model.pop_total])
	_main.call("_return_to_region")
	await _wait(10)
	for size_label: String in SaveFiles.SAMPLE_CITIES:
		_say("sample " + size_label)
		_main.call("_load_city", str(SaveFiles.SAMPLE_CITIES[size_label]))
		await _wait(20)
		var sample: SimWorld = _main.get("sim_world") as SimWorld
		for month: int in range(3):
			sample.tick(30)
			await _wait(2)
		_say("sample %s: %d people" % [size_label, sample.demand_model.pop_total])
		sample.milestones.unlock_all()
		sample.funds = 5000000
		await _inspect_all(sample)
	_say("done, %d presses" % _pressed)
	quit()
