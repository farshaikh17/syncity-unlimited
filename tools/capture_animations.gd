extends SceneTree
## Captures screenshots of the living animations (roaming animals near parks,
## spinning wind turbines, moving traffic) with the simulation running normally.
## Adds the main scene to the root tree so _process drives the sim, then
## repositions the camera and saves PNGs from the root viewport.
## Run: godot --path . --script res://tools/capture_animations.gd -- [out_dir] [width] [frames]

var _out_dir: String = "res://docs/captures/V3-931"
var _width: int = 1280
var _frames: int = 300

var _main: Node3D
var _cam_rig: Node3D
var _day_night: Node3D
var _animal_view: Node3D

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
	var scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if scene == null:
		printerr("[ANIM] Could not load res://scenes/main.tscn")
		quit(1)
		return
	_main = scene.instantiate() as Node3D
	root.add_child(_main)
	print("[ANIM] main added")
	await process_frame
	print("[ANIM] first frame done")

	var world = ShowcaseBuilder.build_showcase_world()
	var gs: GameSettings = GameSettings.new()
	gs.apply_preset(GameSettings.QualityPreset.HIGH)
	gs.auto_performance = false
	_main.set("settings", gs)
	_main.call("bind_world", world)

	var animal_view: AnimalView = AnimalView.new()
	animal_view.setup(world, gs)
	root.add_child(animal_view)
	_animal_view = animal_view

	# Inject a park and a farm near the world origin so animals spawn close to
	# the camera (AnimalView only spawns within VISIBLE_M of tile (0, 0)).
	world.services.service_buildings[100] = {
		"id": 100, "def_id": "park", "category": "park",
		"origin": Vector2i(8, 8), "size": Vector2i(1, 1),
	}
	world.utilities.utility_buildings[200] = {
		"id": 200, "def_id": "farm_estate", "origin": Vector2i(12, 12), "size": Vector2i(3, 3),
	}

	_cam_rig = _main.get_node("CameraRig") as Node3D
	_day_night = _main.get_node("DayNightController") as Node3D
	_day_night.set("cycle_enabled", false)
	_main.set("_sim_speed", 1.0)
	_cam_rig.set("edge_pan_enabled", false)
	_cam_rig.set("input_enabled", false)
	_cam_rig.set("idle_spin", 0.0)
	await process_frame

	print("[ANIM] driving %d frames so animals spawn and move" % _frames)
	var delta: float = 1.0 / 60.0
	for i in range(_frames):
		await process_frame
		if i > 0 and i % 100 == 0:
			print("[ANIM] frame %d / %d | animals=%d" % [i, _frames, _animal_view.get("_animals").size()])

	print("[ANIM] frames done, taking shots")
	var ts: float = world.terrain.tile_size
	var shots: Array[Dictionary] = [
		{"name": "animals_park", "focus": Vector3(10.0 * ts, 2.5, 10.0 * ts), "dist": 45.0, "yaw": -30.0, "pitch": 34.0, "time": 0.50},
		{"name": "wind_turbines", "focus": Vector3(64.0 * ts, 14.0, 28.0 * ts), "dist": 150.0, "yaw": 0.0, "pitch": 20.0, "time": 0.50},
		{"name": "street_traffic", "focus": Vector3(64.0 * ts, 2.5, 60.0 * ts), "dist": 34.0, "yaw": -38.0, "pitch": 30.0, "time": 0.50},
	]

	for shot: Dictionary in shots:
		_apply_shot(shot)
		await process_frame
		await process_frame
		await process_frame
		var img: Image = root.get_texture().get_image()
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
