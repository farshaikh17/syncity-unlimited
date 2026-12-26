extends SceneTree
## Captures screenshots of the living animations (roaming animals near parks,
## spinning wind turbines, moving traffic) with the simulation running.
## Run: godot --headless --path . --script res://tools/capture_animations.gd -- [out_dir] [width] [frames]

var _out_dir: String = "res://docs/captures/V3-931"
var _width: int = 1280
var _frames: int = 300

var _vp: SubViewport
var _main: Node3D
var _cam_rig: Node3D
var _day_night: Node3D
var _done: bool = false

func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out_dir = args[0]
	if args.size() > 1:
		_width = clampi(int(args[1]), 320, 2560)
	if args.size() > 2:
		_frames = clampi(int(args[2]), 60, 3600)
	DirAccess.make_dir_recursive_absolute(_out_dir)
	call_deferred("_run")


func _run() -> void:
	print("[ANIM] start")
	_vp = SubViewport.new()
	_vp.size = Vector2i(_width, _width * 9 / 16)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.own_world_3d = true
	root.add_child(_vp)

	var scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if scene == null:
		printerr("[ANIM] Could not load res://scenes/main.tscn")
		quit(1)
		return
	_main = scene.instantiate() as Node3D
	_vp.add_child(_main)
	await _wait_frames(3)

	var world = ShowcaseBuilder.build_showcase_world()
	var gs: GameSettings = GameSettings.new()
	gs.apply_preset(GameSettings.QualityPreset.HIGH)
	gs.auto_performance = false
	_main.set("settings", gs)
	_main.call("bind_world", world)

	var animal_view: AnimalView = AnimalView.new()
	animal_view.setup(world, gs)
	_main.add_child(animal_view)

	_cam_rig = _main.get_node("CameraRig") as Node3D
	_day_night = _main.get_node("DayNightController") as Node3D
	_day_night.set("cycle_enabled", false)
	_main.set("_sim_speed", 1.0)
	_cam_rig.set("edge_pan_enabled", false)
	_cam_rig.set("input_enabled", false)
	_cam_rig.set("idle_spin", 0.0)
	await _wait_frames(6)

	print("[ANIM] running %d frames so animals spawn and move" % _frames)
	for i in range(_frames):
		await process_frame
		await RenderingServer.frame_post_draw
		if i > 0 and i % 100 == 0:
			print("[ANIM] frame %d / %d" % [i, _frames])
		if _done:
			break

	print("[ANIM] frames done, taking shots")
	var ts: float = world.terrain.tile_size
	var shots: Array[Dictionary] = [
		{"name": "animals_park", "focus": Vector3(60.0 * ts, 2.5, 57.0 * ts), "dist": 60.0, "yaw": -30.0, "pitch": 34.0, "time": 0.50},
		{"name": "wind_turbines", "focus": Vector3(64.0 * ts, 14.0, 28.0 * ts), "dist": 150.0, "yaw": 0.0, "pitch": 20.0, "time": 0.50},
		{"name": "street_traffic", "focus": Vector3(64.0 * ts, 2.5, 60.0 * ts), "dist": 34.0, "yaw": -38.0, "pitch": 30.0, "time": 0.50},
	]

	for shot: Dictionary in shots:
		_apply_shot(shot)
		await _wait_frames(12)
		await RenderingServer.frame_post_draw
		var img: Image = _vp.get_texture().get_image()
		var path: String = _out_dir.path_join(str(shot["name"]) + ".png")
		if img == null or img.is_empty() or img.save_png(path) != OK:
			printerr("[ANIM] Could not save %s" % path)
			quit(1)
			return
		print("[ANIM] Saved %s" % path)

	print("[ANIM] Complete")
	quit(0)


func _apply_shot(shot: Dictionary) -> void:
	var focus: Vector3 = shot["focus"] as Vector3
	_cam_rig.set("position", focus)
	_cam_rig.set("_zoom_distance", float(shot["dist"]))
	_cam_rig.set("_yaw_rad", deg_to_rad(float(shot["yaw"])))
	_cam_rig.set("_pitch_rad", deg_to_rad(float(shot["pitch"])))
	_cam_rig.call("_apply_transform")
	_day_night.call("apply_time", float(shot["time"]))
	_day_night.call("_update_shadow_distance")


func _wait_frames(count: int) -> void:
	for _i in range(count):
		await process_frame
		await RenderingServer.frame_post_draw
