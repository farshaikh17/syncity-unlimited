extends SceneTree
## Pictures of the road and transit work, taken in a small test city with the real renderer.
## Run: godot --path . --script res://tools/capture_landmarks.gd -- <folder name> [width] [shot names, or all]

const FRAMES_PER_SHOT: int = 12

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
	var shots: Array[Dictionary] = [
		{"name": "airport", "at": Vector2(20, 30), "dist": 130.0, "yaw": -25.0, "pitch": 38.0, "ui": false},
		{"name": "seaport", "at": Vector2(80, 54), "dist": 110.0, "yaw": 25.0, "pitch": 38.0, "ui": false},
		{"name": "nuclear", "at": Vector2(20, 70), "dist": 80.0, "yaw": -25.0, "pitch": 38.0, "ui": false},
	]
	var out_dir: String = ProjectSettings.globalize_path("res://captures/%s" % _folder)
	DirAccess.make_dir_recursive_absolute(out_dir)
	for shot: Dictionary in shots:
		if not _only.is_empty() and not _only.has(str(shot["name"])):
			continue
		var at: Vector2 = shot["at"] as Vector2
		_cam_rig.position = Vector3(at.x * ts, 3.0, at.y * ts)
		_cam_rig._zoom_distance = float(shot["dist"])
		_cam_rig._yaw_rad = deg_to_rad(float(shot["yaw"]))
		_cam_rig._pitch_rad = deg_to_rad(float(shot["pitch"]))
		_cam_rig._apply_transform()
		_day_night.apply_time(0.5)
		var ui: bool = bool(shot["ui"])
		for child_name: String in ["TopBar", "BottomToolbar", "InfoViewBar", "TransitPanel", "GuidePanel", "Notices", "ToolHint"]:
			var cl: CanvasLayer = _main.get_node_or_null(child_name) as CanvasLayer
			if cl != null:
				cl.visible = ui and child_name != "GuidePanel"
		if ui:
			var tb: BottomToolbar = _main.get_node("BottomToolbar") as BottomToolbar
			tb.open_category(str(shot.get("category", "roads")))
			if bool(shot.get("panel", false)):
				(_main.get_node("TransitPanel") as TransitPanel).toggle_visible()
		await _wait(FRAMES_PER_SHOT)
		if bool(shot.get("vehicle", false)):
			var vp_panel: VehiclePanel = _main.get("vehicle_panel") as VehiclePanel
			var cs: CarSampler = _main.get_node("CarSampler") as CarSampler
			if cs.get_car_count() == 0:
				var pts: PackedVector3Array = PackedVector3Array()
				var trip: Array[Vector2i] = []
				for x: int in range(30, 60):
					pts.append(Vector3((float(x) + 0.5) * ts, 2.4, 44.5 * ts))
					trip.append(Vector2i(x, 44))
				cs.populate_synthetic(6, pts)
				cs._routes[0]["tiles"] = trip
			if vp_panel != null and cs.get_car_count() > 0:
				vp_panel.show_vehicle(0)
				vp_panel.visible = true
		await _wait(4)
		var img: Image = _vp.get_texture().get_image()
		img.save_png(out_dir.path_join(str(shot["name"]) + ".png"))
		print("[CAPTURE] ", shot["name"])
		if ui and bool(shot.get("panel", false)):
			(_main.get_node("TransitPanel") as TransitPanel).toggle_visible()
	quit(0)


func _wait(frames: int) -> void:
	for _i: int in range(frames):
		await process_frame


func _build_world() -> SimWorld:
	var w: SimWorld = SimWorld.new(11, 96, 96)
	w.milestones.unlock_all()
	w.milestones.enforce_unlocks = false
	w.terrain.heights.fill(2.0)
	w.funds = 50000000
	for x: int in range(88, 97):
		for y: int in range(0, 97):
			w.terrain.set_corner_height(x, y, -8.0)
	w.command_bus.place_shaped_road(Vector2i(4, 40), Vector2i(86, 40), "road", "straight")
	print("airport ", w.command_bus.place_service(Vector2i(10, 24), "airport"))
	print("seaport ", w.get_placement_problem("seaport", Vector2i(74, 50)), w.command_bus.place_service(Vector2i(74, 50), "seaport"))
	print("nuclear ", w.command_bus.place_service(Vector2i(14, 60), "nuclear_plant"))
	w.tick(5)
	return w
