extends SceneTree
## Pictures of the road and transit work, taken in a small test city with the real renderer.
## Run: godot --path . --script res://tools/capture_roads.gd -- <folder name> [width] [shot names, or all]

const FRAMES_PER_SHOT: int = 12
const ORIGIN_X: int = 55
const ORIGIN_Y: int = 25

var _folder: String = "roads"
var _width: int = 1600
var _only: PackedStringArray = PackedStringArray()
var _vp: SubViewport
var _main: Node3D
var _world: SimWorld
var _cam_rig: CameraRig
var _day_night: DayNightController


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_folder = args[0]
	if args.size() > 1:
		_width = clampi(int(args[1]), 320, 3840)
	if args.size() > 2 and args[2] != "all":
		_only = args[2].split(",", false)
	call_deferred("_run")


func _run() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(_width, _width * 9 / 16)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.own_world_3d = true
	root.add_child(_vp)
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	_vp.add_child(_main)
	await _wait(3)
	_world = _build_world()
	var gs: GameSettings = GameSettings.new()
	gs.apply_preset(GameSettings.QualityPreset.MEDIUM)
	gs.auto_performance = false
	_main.set("settings", gs)
	_main.call("bind_world", _world)
	_cam_rig = _main.get_node("CameraRig") as CameraRig
	_day_night = _main.get_node("DayNightController") as DayNightController
	_day_night.cycle_enabled = false
	_main.set("_sim_speed", 0)
	_cam_rig.edge_pan_enabled = false
	await _wait(6)
	var ts: float = _world.terrain.tile_size
	var cam: Camera3D = _cam_rig.camera
	var tc: ToolController = _main.get_node("ToolController") as ToolController
	# An empty patch of ground north-east of the town.
	var o: Vector2i = Vector2i(ORIGIN_X + 6, ORIGIN_Y - 12)
	_cam_rig.look_at_point(Vector3(float(o.x + 6) * ts, 0.0, float(o.y) * ts), 120.0)
	await _wait(40)
	_world.funds = 5000000
	var tb: Node = _find_toolbar(_main)
	print("[INTER] toolbar found=", tb != null)
	# Two straight roads in the empty ground north-east of the town: one to cross (cloverleaf), one that ends (trumpet).
	var c1: Vector2i = o + Vector2i(0, 0)
	_world.command_bus.place_road(c1 + Vector2i(0, -13), c1 + Vector2i(0, 13), "road")
	var c2: Vector2i = o + Vector2i(40, -8)
	_world.command_bus.place_shaped_road(c2 + Vector2i(0, -14), c2, "highway", "straight")
	await _wait(10)
	# Open the Roads menu and the cloverleaf card with real clicks.
	await _click_control(tb.get("_category_buttons")["roads"] as Control)
	await _wait(4)
	var card: Control = null
	for btn_v: Variant in (tb.get("_cards") as Dictionary).keys():
		if str(((tb.get("_cards") as Dictionary)[btn_v] as Dictionary)["label"]) == "Cloverleaf":
			card = btn_v as Control
	print("[INTER] cloverleaf card found=", card != null, " visible=", card != null and card.is_visible_in_tree())
	await _click_control(card)
	await _wait(4)
	print("[INTER] mode=", tc.tool_state.mode, " kind=", tc.tool_state.interchange_kind)
	_vp.get_texture().get_image().save_png("captures/cards_cloverleaf.png")
	_cam_rig.look_at_point(Vector3(float(c1.x) * ts, 0.0, float(c1.y) * ts), 130.0)
	await _wait(30)
	var before: int = _world.road_graph.road_tiles.size()
	await _click_tile(cam, c1)
	await _wait(6)
	print("[INTER] cloverleaf placed by click: new road tiles=", _world.road_graph.road_tiles.size() - before, " err=", _world.last_action_error, " hovered=", tc.tool_state.hovered_tile, " wanted=", c1, " check=", RoadBuilder.check_interchange(_world, tc.tool_state.hovered_tile, 0, "cloverleaf")["reason"])
	tb.call("open_category", "select")
	await _wait(10)
	await _wait(12)
	_vp.get_texture().get_image().save_png("captures/click_cloverleaf.png")
	# Trumpet: open the Roads menu again (the tray was rebuilt).
	await _click_control(tb.get("_category_buttons")["roads"] as Control)
	await _wait(4)
	for btn_v: Variant in (tb.get("_cards") as Dictionary).keys():
		if str(((tb.get("_cards") as Dictionary)[btn_v] as Dictionary)["label"]) == "Trumpet":
			card = btn_v as Control
	await _click_control(card)
	await _wait(4)
	print("[INTER] mode=", tc.tool_state.mode, " kind=", tc.tool_state.interchange_kind)
	_cam_rig.look_at_point(Vector3(float(c2.x) * ts, 0.0, float(c2.y + 5) * ts), 120.0)
	await _wait(30)
	before = _world.road_graph.road_tiles.size()
	await _click_tile(cam, c2)
	await _wait(6)
	print("[INTER] trumpet placed by click: new road tiles=", _world.road_graph.road_tiles.size() - before, " err=", _world.last_action_error)
	tb.call("open_category", "select")
	await _wait(10)
	await _wait(12)
	_vp.get_texture().get_image().save_png("captures/click_trumpet.png")
	quit(0)


func _click_control(ctl: Control) -> void:
	# The tray scrolls sideways: bring the card into view first, as a player would.
	var n: Node = ctl.get_parent()
	while n != null and not (n is ScrollContainer):
		n = n.get_parent()
	if n != null:
		(n as ScrollContainer).ensure_control_visible(ctl)
		await _wait(4)
		print("[INTER] card ", ctl.get("text"), " on screen at ", ctl.get_global_rect())
	var sp: Vector2 = ctl.get_global_rect().get_center()
	await _click_at(sp)


func _click_tile(cam: Camera3D, t: Vector2i) -> void:
	var sp: Vector2 = cam.unproject_position(_world.terrain.tile_to_world(t.x, t.y))
	await _click_at(sp)


func _click_at(sp: Vector2) -> void:
	var mv: InputEventMouseMotion = InputEventMouseMotion.new()
	mv.position = sp
	_vp.push_input(mv)
	await _wait(3)
	for pressed: bool in [true, false]:
		var ev: InputEventMouseButton = InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = sp
		ev.global_position = sp
		_vp.push_input(ev)
		await _wait(1)


func _wait(frames: int) -> void:
	for _i: int in range(frames):
		await process_frame


func _build_world() -> SimWorld:
	var w: SimWorld = SaveLoad.load_from_file("/tmp/played_city.json")
	w.traffic.step(w)
	print("[CLICK] buildings=", w.buildings.size(), " paths=", w.traffic.trip_paths.size())
	return w


func _find_toolbar(n: Node) -> Node:
	if n.get_script() != null and str((n.get_script() as Script).resource_path) == "res://ui/toolbar.gd":
		return n
	for ch: Node in n.get_children():
		var r: Node = _find_toolbar(ch)
		if r != null:
			return r
	return null
