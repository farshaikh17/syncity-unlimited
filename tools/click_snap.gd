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
	_world.funds = 1000000
	var end_tile: Vector2i = o + Vector2i(10, 0)
	_world.command_bus.place_road(o, end_tile, "street")
	await _wait(10)
	tc.tool_state.set_mode(ToolState.Mode.ROAD)
	tc.tool_state.road_type = "street"
	tc.tool_state.road_shape = RoadShapes.Shape.BEND
	var before: int = _world.road_graph.road_tiles.size()
	# Click one tile off the road end; then a bend point off to the side; then the end.
	var pts: Array[Vector2i] = [end_tile + Vector2i(1, 1), end_tile + Vector2i(5, -6), end_tile + Vector2i(14, -4)]
	for p: Vector2i in pts:
		var sp: Vector2 = cam.unproject_position(_world.terrain.tile_to_world(p.x, p.y))
		var mv: InputEventMouseMotion = InputEventMouseMotion.new()
		mv.position = sp
		_vp.push_input(mv)
		await _wait(2)
		print("[SNAP] hovering ", p, " -> hovered tile ", tc.tool_state.hovered_tile, " snapped=", tc.snapped_to_road, " in_line=", tc.inline_with_road)
		for pressed: bool in [true, false]:
			var ev: InputEventMouseButton = InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = pressed
			ev.position = sp
			ev.global_position = sp
			_vp.push_input(ev)
			await _wait(1)
		await _wait(2)
		print("[SNAP] after click stage=", tc.tool_state.bend_stage, " start=", tc.tool_state.drag_start, " via=", tc.tool_state.bend_via, " new road tiles=", _world.road_graph.road_tiles.size() - before)
	print("[SNAP] end direction at the old end: ", _world.road_graph.end_direction(end_tile), " nodes at end now junction=", _world.road_graph.is_junction(end_tile))
	await _wait(6)
	var img: Image = _vp.get_texture().get_image()
	img.save_png("captures/click_snap.png")
	print("[SNAP] built tiles=", _world.road_graph.road_tiles.size() - before, " err=", _world.last_action_error)
	quit(0)


func _wait(frames: int) -> void:
	for _i: int in range(frames):
		await process_frame


func _build_world() -> SimWorld:
	var w: SimWorld = SaveLoad.load_from_file("/tmp/played_city.json")
	w.traffic.step(w)
	print("[CLICK] buildings=", w.buildings.size(), " paths=", w.traffic.trip_paths.size())
	return w
