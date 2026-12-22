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
	var cs: CarSampler = _main.get_node("CarSampler") as CarSampler
	_cam_rig._zoom_distance = 160.0
	_cam_rig._pitch_rad = deg_to_rad(55.0)
	_cam_rig.look_at_point(Vector3(float(ORIGIN_X) * ts, 0.0, float(ORIGIN_Y) * ts), 160.0)
	await _wait(40)
	print("[CLICK] cars=", cs.get_car_count(), " paths=", _world.traffic.trip_paths.size())
	var cam: Camera3D = _cam_rig.camera
	var tried: int = 0
	var hits: int = 0
	var panel: VehiclePanel = _main.get("vehicle_panel") as VehiclePanel
	var tc: ToolController = _main.get_node("ToolController") as ToolController
	print("[CLICK] unhandled=", tc.is_processing_unhandled_input(), " mode=", tc.tool_state.mode, " sampler_set=", tc.car_sampler != null, " menu_open=", (_main.get("main_menu") as Node).call("is_open"))
	var fired: Array[int] = [0]
	tc.vehicle_clicked.connect(func(_i: int) -> void: fired[0] += 1)
	var tile_fired: Array[int] = [0]
	tc.tile_clicked.connect(func(_t: Vector2i) -> void: tile_fired[0] += 1)
	var probe: int = cs.pick_car(cam, cam.unproject_position(cs.get_car_position(0) + Vector3(0.0, 0.8, 0.0)))
	print("[CLICK] direct pick of car 0 -> ", probe)
	for i: int in range(mini(cs.get_car_count(), 12)):
		var p: Vector3 = cs.get_car_position(i)
		var sp: Vector2 = cam.unproject_position(p + Vector3(0.0, 0.8, 0.0))
		if sp.x < 20 or sp.y < 20 or sp.x > _vp.size.x - 20 or sp.y > _vp.size.y - 20:
			continue
		tried += 1
		panel.close()
		for pressed: bool in [true, false]:
			var ev: InputEventMouseButton = InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = pressed
			ev.position = sp
			ev.global_position = sp
			_vp.push_input(ev)
			await _wait(1)
		await _wait(2)
		var ok: bool = panel.is_open()
		if ok:
			hits += 1
		print("[CLICK] vehicle_clicked=", fired[0], " tile_clicked=", tile_fired[0], " hovered=", tc.tool_state.hovered_tile, " gui=", _vp.gui_get_hovered_control())
		print("[CLICK] car ", i, " at ", sp, " panel=", ok)
		if tried == 1 and ok:
			var img: Image = _vp.get_texture().get_image()
			img.save_png("captures/click_car.png")
	print("[CLICK] tried=", tried, " hits=", hits)
	quit(0)


func _wait(frames: int) -> void:
	for _i: int in range(frames):
		await process_frame


func _build_world() -> SimWorld:
	var w: SimWorld = SaveLoad.load_from_file("/tmp/played_city.json")
	w.traffic.step(w)
	print("[CLICK] buildings=", w.buildings.size(), " paths=", w.traffic.trip_paths.size())
	return w
