class_name AiPlayer
extends CanvasLayer
## V3-221 Lets an AI program on this computer play the open city. Off every time the game starts, and on only while the player
## wants it. While it is on, a sign on the screen says what the AI does, with a button that stops it.

signal switched(on: bool)

const COPY_ENDING: String = " (before the AI)"
const MAX_MONTHS: int = 12
## AI programs give up on an answer after about a minute, so a long wait is answered in pieces.
const MAX_WAIT_MSEC: int = 40_000
const PICTURE_WIDTH: int = 1100
## What the sign says for each tool.
const DOING: Dictionary = {
	"city_report": "reading the city's numbers", "look_at_map": "looking at the map", "look_at_tile": "looking at a building", "list_things_to_build": "looking at what it can build",
	"traffic_report": "looking at the traffic", "take_picture": "looking at the city", "build_road": "building a road", "zone": "planning homes and work", "build": "building",
	"bulldoze": "clearing land", "undo": "taking something back", "set_tax": "changing a tax", "set_funding": "changing the budget", "set_rule": "changing a city rule", "take_loan": "taking a loan",
	"trade_with_neighbours": "trading with a neighbour", "change_junction": "changing a junction", "build_transport_line": "opening a transport line", "remove_transport_line": "closing a transport line",
	"let_time_pass": "letting time pass", "set_speed": "changing the speed",
}

var server: AiServer = AiServer.new()
## True while let_time_pass runs the days, so the game's own clock stands still.
var runs_the_clock: bool = false
var _main: Node3D
var _sign: PanelContainer
var _sign_label: Label
var _saved_world: int = 0
var _quiet_seconds: float = 0.0


func setup(main: Node3D) -> void:
	_main = main
	layer = 14
	server.name = "Server"
	server.handler = call_tool
	add_child(server)
	_build_sign()
	# A game that crashed could not tidy up. The address in the old file leads nowhere, but it should not lie around.
	AiSetup.forget_connection()


func is_on() -> bool:
	return server.is_running()


func switch_on() -> bool:
	if is_on():
		return true
	if not server.start():
		return false
	if not AiSetup.write_connection(server.port, server.secret):
		server.stop()
		return false
	_saved_world = 0
	_say("AI player is on. Waiting for the AI")
	switched.emit(true)
	return true


func switch_off() -> void:
	if not is_on():
		return
	server.stop()
	AiSetup.forget_connection()
	runs_the_clock = false
	_sign.visible = false
	_make_room()
	switched.emit(false)


func _exit_tree() -> void:
	switch_off()


func _process(delta: float) -> void:
	if not is_on():
		return
	# The menu pauses the city and turns the AI away, and its AI Player page has the switch.
	var show_sign: bool = not (_main.get("main_menu") as MainMenu).is_open()
	if _sign.visible != show_sign:
		_sign.visible = show_sign
		_make_room()
	_quiet_seconds += delta
	if _quiet_seconds > 20.0 and not runs_the_clock:
		_say("AI player is on. Waiting for the AI")


## Answers one request of the AI: {"text"}, perhaps with {"image"}, or {"error"}.
func call_tool(tool_name: String, a: Dictionary) -> Dictionary:
	if not DOING.has(tool_name):
		return {"error": "Unknown tool: %s" % tool_name}
	var problem: String = _not_now()
	if not problem.is_empty():
		return {"error": problem}
	_say("AI is playing: " + str(DOING[tool_name]))
	var world: SimWorld = _main.get("sim_world") as SimWorld
	if not AiTools.only_looks(tool_name) and _saved_world != world.get_instance_id():
		SaveFiles.ensure_dir()
		if not SaveLoad.save_to_file(world, copy_path(world.city_name), world.city_name + COPY_ENDING):
			return {"error": "The game could not save a copy of the city first, so nothing was changed. Tell the player the disk may be full."}
		_saved_world = world.get_instance_id()
	match tool_name:
		"let_time_pass":
			return await _let_time_pass(world, a)
		"set_speed":
			var speed: int = clampi(int(AiTools._number(a, "speed", 1.0)), 0, 3)
			(_main.get("top_bar") as TopBar).select_speed(speed)
			return {"text": ["The city is paused", "Normal speed", "Fast", "Fastest"][speed]}
		"take_picture":
			return await _picture(world, a)
	var tools: AiTools = AiTools.new()
	tools.world = world
	return tools.call_tool(tool_name, a)


static func copy_path(city_name: String) -> String:
	return SaveFiles.path_for(city_name + COPY_ENDING)


func _not_now() -> String:
	if (_main.get("main_menu") as MainMenu).is_open():
		return "No city is being played: the game's menu is open. Ask the player to press Continue, or to start a new city, and then to tell you."
	if (_main.get("resign_panel") as ResignPanel).is_open():
		return "The state asks the mayor to resign, because the city could not pay its debts for a year. The player has to answer that letter on the screen."
	return ""


func _let_time_pass(world: SimWorld, a: Dictionary) -> Dictionary:
	var months: int = clampi(int(AiTools._number(a, "months", 1.0)), 1, MAX_MONTHS)
	var people: int = world.demand_model.pop_total
	var money: int = world.funds
	var first: int = world.month_count
	var began: int = Time.get_ticks_msec()
	var stopped: String = ""
	runs_the_clock = true
	world.finish_day()
	while world.month_count < first + months:
		# The city runs fast, but the picture keeps moving and the Stop button keeps working.
		var frame: int = Time.get_ticks_usec()
		var share: float = clampf(get_process_delta_time() * 0.5, 0.014, 0.1) * 1_000_000.0
		while world.month_count < first + months and Time.get_ticks_usec() - frame < share:
			world.advance_part()
		_say("AI is playing: letting time pass, %s" % UiTheme.date_text(world.month_count))
		await get_tree().process_frame
		if not is_on() or _main.get("sim_world") != world:
			runs_the_clock = false
			return {"error": "The player stopped you or opened another city."}
		stopped = _not_now()
		if stopped.is_empty() and Time.get_ticks_msec() - began > MAX_WAIT_MSEC:
			stopped = "That is as far as the game got in one go. Call let_time_pass again for more."
		if not stopped.is_empty():
			break
	runs_the_clock = false
	var tools: AiTools = AiTools.new()
	tools.world = world
	var text: String = "%d months passed. People %d, before %d. Money $%d, before $%d. The report now:\n%s" % [world.month_count - first, world.demand_model.pop_total, people, world.funds, money, JSON.stringify(AiTools.tidy(tools.report()))]
	return {"text": text if stopped.is_empty() else stopped + "\n" + text}


func _picture(world: SimWorld, a: Dictionary) -> Dictionary:
	if DisplayServer.get_name() == "headless":
		return {"error": "The game runs without a screen, so there is no picture. Use look_at_map."}
	if a.has("x") and a.has("y"):
		var t: Vector2i = AiTools._tile_of(a)
		if not world.terrain.in_tile_bounds(t.x, t.y):
			return {"error": "That is not on the map"}
		(_main.get("camera_rig") as CameraRig).look_at_point(world.terrain.tile_to_world(t.x, t.y), clampf(AiTools._number(a, "distance", 250.0), 60.0, 1500.0))
		# The camera glides there.
		await get_tree().create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		return {"error": "No picture now. Is the game's window minimised?"}
	if image.get_width() > PICTURE_WIDTH:
		image.resize(PICTURE_WIDTH, image.get_height() * PICTURE_WIDTH / image.get_width(), Image.INTERPOLATE_BILINEAR)
	return {"text": "The game's window", "image": Marshalls.raw_to_base64(image.save_jpg_to_buffer(0.8))}


func _say(text: String) -> void:
	_quiet_seconds = 0.0
	_sign_label.text = text


## Warnings in the middle of the top move down to make room for the sign.
func _make_room() -> void:
	var bar: TopBar = _main.get("top_bar") as TopBar
	if bar != null and bar.banners != null:
		bar.banners.offset_top = UiTheme.WINDOW_TOP + (44.0 if _sign.visible else 0.0)


func _build_sign() -> void:
	_sign = PanelContainer.new()
	_sign.name = "Sign"
	_sign.theme = UiTheme.get_theme()
	_sign.add_theme_stylebox_override("panel", UiTheme.window_box(6))
	_sign.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_sign.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_sign.offset_top = UiTheme.WINDOW_TOP
	add_child(_sign)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_sign.add_child(row)
	_sign_label = UiTheme.label("", 14, UiTheme.AMBER)
	row.add_child(_sign_label)
	var stop: Button = UiTheme.button("Stop the AI", switch_off, "The AI can do nothing more until you switch it on again in the menu")
	stop.name = "Stop"
	row.add_child(stop)
	_sign.visible = false
