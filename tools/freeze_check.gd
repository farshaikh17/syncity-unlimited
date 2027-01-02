extends SceneTree
## Opens a big saved city with drawing on and flies the camera over it, so detailed models load and unload, and reports long frames.
## A freeze shows as the "alive" lines stopping: run it under `timeout` and watch the log.
## xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --script res://tools/freeze_check.gd -- [city file] [run name]
const STOPS: int = 12
const FRAMES_PER_STOP: int = 90
const LONG_FRAME_MS: float = 1000.0


func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var path: String = args[0] if args.size() > 0 else "res://assets/showcase/sample_large.city"
	var run_name: String = args[1] if args.size() > 1 else "run"
	var t_start: int = Time.get_ticks_msec()
	var world: SimWorld = SaveLoad.load_from_file(path)
	if world == null:
		print("FREEZE_CHECK ", run_name, " could not load ", path)
		quit(2)
		return
	print("FREEZE_CHECK ", run_name, " loaded ", path, " people=", world.demand_model.pop_total, " buildings=", world.buildings.size(),
		" in ", Time.get_ticks_msec() - t_start, " ms")
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	vp.add_child(main)
	for i: int in range(6):
		await process_frame
	main.call("bind_world", world)
	(main.get_node("MainMenu") as MainMenu).close()
	var rig: CameraRig = main.get_node("CameraRig") as CameraRig
	var longest: float = 0.0
	var long_frames: int = 0
	var frames: int = 0
	var last: int = Time.get_ticks_usec()
	var last_alive: int = Time.get_ticks_msec()
	var distances: Array[float] = [60.0, 180.0, 340.0, 120.0]
	for stop: int in range(STOPS):
		# Spread the stops over the built part of the map, near and far, so models come and go.
		var tx: int = int(world.width * (0.2 + 0.6 * float((stop * 5) % STOPS) / float(STOPS)))
		var ty: int = int(world.height * (0.2 + 0.6 * float((stop * 7) % STOPS) / float(STOPS)))
		rig.start_at(world.terrain.tile_to_world(tx, ty), distances[stop % distances.size()])
		if stop == STOPS / 2:
			main.set("_sim_speed", 1)
		for i: int in range(FRAMES_PER_STOP):
			await process_frame
			var now: int = Time.get_ticks_usec()
			var ms: float = float(now - last) / 1000.0
			last = now
			frames += 1
			longest = maxf(longest, ms)
			if ms > LONG_FRAME_MS:
				long_frames += 1
				print("LONG_FRAME ", run_name, " stop=", stop, " frame=", i, " ms=", snappedf(ms, 0.1))
			if Time.get_ticks_msec() - last_alive > 5000:
				last_alive = Time.get_ticks_msec()
				print("alive ", run_name, " stop=", stop, " frames=", frames, " longest_ms=", snappedf(longest, 0.1))
	print("FREEZE_CHECK ", run_name, " done frames=", frames, " long_frames=", long_frames, " longest_ms=", snappedf(longest, 0.1),
		" total_s=", (Time.get_ticks_msec() - t_start) / 1000)
	quit(0)
