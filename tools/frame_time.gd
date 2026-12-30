extends SceneTree
## Average time per drawn frame on an empty 128x128 map at 1920x1009, for comparing revisions on a software renderer.
## xvfb-run -a godot --path . --script res://tools/frame_time.gd -- <quality 0-3> [save file | empty]
func _init() -> void:
	call_deferred("_go")

func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var q: int = int(args[0]) if args.size() > 0 else 0
	var world: SimWorld = SimWorld.new(801, 128, 128) if args.size() < 2 or args[1] == "empty" else SaveLoad.load_from_file(args[1])
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1920, 1009)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	vp.add_child(main)
	for i: int in range(6):
		await process_frame
	world.wide.weather.enabled = false
	main.call("bind_world", world)
	(main.get_node("MainMenu") as MainMenu).close()
	var settings: GameSettings = main.get("settings") as GameSettings
	settings.apply_preset(q as GameSettings.QualityPreset)
	settings.auto_performance = false
	main.call("_apply_settings", settings)
	var rig: CameraRig = main.get_node("CameraRig") as CameraRig
	rig.set_city_view(true)
	for i: int in range(20):
		await process_frame
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	var results: Array[float] = []
	var proc: Array[float] = []
	var cpu: Array[float] = []
	var gpu: Array[float] = []
	for pass_i: int in range(3):
		var t0: int = Time.get_ticks_usec()
		for i: int in range(15):
			await RenderingServer.frame_post_draw
			proc.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
			cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp.get_viewport_rid()))
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid()))
		results.append(float(Time.get_ticks_usec() - t0) / 15000.0)
	print("FRAME_MS q%d %s" % [q, str(results)])
	print("PARTS_MS process %.1f render_cpu %.1f render_gpu(raster) %.1f" % [_avg(proc), _avg(cpu), _avg(gpu)])
	quit(0)

func _avg(a: Array[float]) -> float:
	var t: float = 0.0
	for v: float in a:
		t += v
	return t / maxf(1.0, float(a.size()))
