extends SceneTree
## Pictures of a played city from the normal playing camera, at chosen zoom steps (1 to 6) and hours of the day. Run:
## VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --script res://tools/shot_played.gd -- <save> <out dir> <name> <steps like 2,3,4> <hours like 0.42,0.95> [width] [yaw turns 0-3]
## Make a themed city first: THEME=european YEARS=8 godot --headless --path . --script res://tools/playtest.gd -- /tmp/eu.json

func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var world: SimWorld = SaveLoad.load_from_file(args[0])
	var out: String = args[1]
	var tag: String = args[2]
	var steps: PackedStringArray = args[3].split(",")
	var hours: PackedStringArray = args[4].split(",")
	var width: int = int(args[5]) if args.size() > 5 else 1280
	var turns: int = int(args[6]) if args.size() > 6 else 0
	DirAccess.make_dir_recursive_absolute(out)
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(width, width * 9 / 16)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	vp.add_child(main)
	for i: int in range(6):
		await process_frame
	world.wide.weather.enabled = false
	main.call("bind_world", world)
	main.set("_sim_speed", 0)
	(main.get_node("MainMenu") as MainMenu).close()
	var settings: GameSettings = main.get("settings") as GameSettings
	settings.apply_preset(GameSettings.QualityPreset.MEDIUM)
	settings.auto_performance = false
	main.call("_apply_settings", settings)
	var day_night: DayNightController = main.get_node("DayNightController") as DayNightController
	day_night.cycle_enabled = false
	var rig: CameraRig = main.get_node("CameraRig") as CameraRig
	rig.set_city_view(true)
	var focus: Vector3 = _densest(world)
	for h: String in hours:
		day_night.apply_time(float(h))
		for s: String in steps:
			var step: int = int(s) - 1
			rig.start_at(focus, CameraRig.CITY_ZOOMS[step])
			rig._goal_yaw += PI * 0.5 * float(turns)
			rig._yaw_rad = rig._goal_yaw
			rig._apply_transform()
			for i: int in range(10):
				await process_frame
			var file: String = "%s/%s_z%d_%s.png" % [out, tag, step + 1, "night" if float(h) > 0.8 or float(h) < 0.2 else "day"]
			vp.get_texture().get_image().save_png(file)
			print("shot ", file)
	quit(0)


func _densest(world: SimWorld) -> Vector3:
	var sums: Dictionary = {}
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		var cell: Vector2i = (b["origin"] as Vector2i) / 24
		sums[cell] = float(sums.get(cell, 0.0)) + 6.0 + float(b.get("height_m", 6.0))
	var best: Vector2i = Vector2i(world.width, world.height) / 48
	for cell_v: Variant in sums.keys():
		if float(sums[cell_v]) > float(sums.get(best, 0.0)):
			best = cell_v as Vector2i
	return world.terrain.tile_to_world(best.x * 24 + 12, best.y * 24 + 12)
