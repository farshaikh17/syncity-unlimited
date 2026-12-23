extends SceneTree
## Clicks a person on foot with real mouse input in a played city and looks at the panel.
## Run: godot --path . --script res://tools/click_person.gd -- <width>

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
	var pv: PedestrianView = _main.get("pedestrian_view") as PedestrianView
	pv.rebuild()
	await _wait(4)
	var tc: ToolController = _main.get_node("ToolController") as ToolController
	var panel: PersonPanel = _main.get("person_panel") as PersonPanel
	var target: Dictionary = {}
	for cc_v: Variant in pv._shown.keys():
		var entry: Dictionary = pv._shown[cc_v] as Dictionary
		var xs: Array[Transform3D] = entry["x"] as Array[Transform3D]
		for i: int in range(xs.size()):
			var tile: Vector2i = Vector2i(floori(xs[i].origin.x / ts), floori(xs[i].origin.z / ts))
			var day: Dictionary = PersonDay.plan(_world, tile, 1)
			if bool(day.get("ok", false)) and (day["stops"] as Array).size() >= 4:
				target = {"pos": xs[i].origin}
				break
		if not target.is_empty():
			break
	print("[PERSON] people=", pv.get_person_count(), " chunks=", pv._shown.size())
	if target.is_empty():
		print("[PERSON] nobody to click")
		quit(1)
		return
	var at: Vector3 = target["pos"] as Vector3
	_cam_rig._zoom_distance = 28.0
	_cam_rig._pitch_rad = deg_to_rad(35.0)
	_cam_rig.look_at_point(at, 28.0)
	await _wait(40)
	var cam: Camera3D = _cam_rig.camera
	var fired: Array[int] = [0]
	tc.person_clicked.connect(func(_i: Dictionary) -> void: fired[0] += 1)
	var tried: int = 0
	var hits: int = 0
	var shot: bool = false
	for cc_v: Variant in pv._shown.keys():
		var entry: Dictionary = pv._shown[cc_v] as Dictionary
		var xs: Array[Transform3D] = entry["x"] as Array[Transform3D]
		var ks: PackedColorArray = entry["k"] as PackedColorArray
		for i: int in range(xs.size()):
			var p: Vector3 = pv.person_position(xs[i], ks[i])
			if cam.is_position_behind(p):
				continue
			var sp: Vector2 = cam.unproject_position(p + Vector3(0.0, 0.85, 0.0))
			if p.distance_to(at) > 12.0 or sp.x < 40 or sp.y < 40 or sp.x > _vp.size.x - 40 or sp.y > _vp.size.y - 340:
				continue
			tried += 1
			panel.close()
			var foot: Vector2 = cam.unproject_position(p)
			print("[PERSON] direct pick=", pv.pick_person(cam, sp, Vector2i(floori(p.x / ts), floori(p.z / ts))), " height_px=", foot.distance_to(sp) * 2.0, " mode=", tc.tool_state.mode, " set=", tc.pedestrian_view != null)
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
			print("[PERSON] click ", sp, " panel=", ok, " title=", panel._title.text if ok else "")
			if ok and not shot:
				shot = true
				print("[PERSON] text: ", panel._body.text)
				var img: Image = _vp.get_texture().get_image()
				img.save_png("captures/click_person.png")
				panel._set_follow(true)
				await _wait(30)
				print("[PERSON] following=", panel.is_following(), " camera at ", _cam_rig.global_position)
				var img2: Image = _vp.get_texture().get_image()
				img2.save_png("captures/click_person_follow.png")
			if tried >= 8:
				break
		if tried >= 8:
			break
	print("[PERSON] tried=", tried, " hits=", hits, " signals=", fired[0])
	quit(0)


func _wait(frames: int) -> void:
	for _i: int in range(frames):
		await process_frame


func _build_world() -> SimWorld:
	var w: SimWorld = SaveLoad.load_from_file("/tmp/town.sav")
	w.traffic.step(w)
	return w
