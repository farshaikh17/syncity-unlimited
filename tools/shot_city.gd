extends SceneTree
## The same city from the same camera at several heights, in the real game: godot --path . --resolution 1920x1080 --fixed-fps 60 --script res://tools/shot_city.gd -- <save> <out dir> <name> <zoom steps, e.g. 0,2,4> [settle seconds] [quality 0-3]
## Run under a display (VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1920x1080x24").
## "settle seconds" is how long the models get to load before each picture (the game loads one file at a time).
var _main: Node3D


func _init() -> void:
	call_deferred("_go")


func _wait(n: int) -> void:
	for i: int in range(n):
		await process_frame


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(args[1])
	RenderingServer.render_loop_enabled = false # needs --fixed-fps 60; removed if the game gets GPU particles
	var world: SimWorld = SaveLoad.load_from_file(args[0]) if args[0] != "@look" else LookCity.build()
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(_main)
	await _wait(6)
	world.wide.weather.enabled = false
	_main.call("bind_world", world)
	_main.set("_sim_speed", 0)
	(_main.get_node("MainMenu") as MainMenu).close()
	var settings: GameSettings = _main.get("settings") as GameSettings
	settings.apply_preset((int(args[5]) if args.size() > 5 else 1) as GameSettings.QualityPreset)
	settings.auto_performance = false
	_main.call("_apply_settings", settings)
	var rig: CameraRig = _main.get_node("CameraRig") as CameraRig
	rig.set_city_view(true)
	var focus: Vector3 = _densest(world)
	var settle: int = int(args[4]) if args.size() > 4 else 60
	for z: String in args[3].split(","):
		rig.start_at(focus, CameraRig.CITY_ZOOMS[int(z)])
		# Real time: the models load in the background one file at a time. settle = seconds to wait.
		var end: int = Time.get_ticks_msec() + settle * 1000
		while Time.get_ticks_msec() < end:
			await process_frame
			OS.delay_msec(8)
		RenderingServer.render_loop_enabled = true
		await _wait(8)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_zoom%s.png" % [args[1], args[2], z])
		var layer: Variant = (_main.get("building_view") as BuildingView).get("_owner_layer")
		print("shot ", args[2], " zoom ", z, " buildings ", world.buildings.size(), " layer ", (layer.stats if layer != null else "none"), " detail models ", (layer.detail_count() if layer != null else 0))
		RenderingServer.render_loop_enabled = false
		# BUDGET_AFTER: raise the middle triangle budget and shoot the same view again (to show what the budget holds back).
		if OS.get_environment("BUDGET_AFTER") != "" and args[2] != "raised":
			OwnerBuildingTable.lod()["mid_tri_budget"] = float(OS.get_environment("BUDGET_AFTER"))
			layer.call("refresh", layer.get("_last_cam"), layer.get("_last_fwd"))
			var end2: int = Time.get_ticks_msec() + 90000
			while Time.get_ticks_msec() < end2:
				await process_frame
				OS.delay_msec(8)
			RenderingServer.render_loop_enabled = true
			await _wait(8)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/raised_zoom%s.png" % [args[1], z])
			print("raised ", layer.stats, " detail models ", layer.detail_count())
			RenderingServer.render_loop_enabled = false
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
