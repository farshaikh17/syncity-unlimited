extends SceneTree
## Pictures of one sample city through the day, and how much of each picture is pure black or pure white.
## Run under a display: --resolution 1920x1080 --script res://tools/day_shots.gd -- <out folder>

const TIMES: Dictionary = {"1-dawn-630": 0.27, "2-morning-830": 0.354, "3-noon": 0.5, "4-afternoon-4pm": 0.667, "5-evening-530": 0.729, "6-night-9pm": 0.875}


func _init() -> void:
	call_deferred("_run")


func _wait(n: int) -> void:
	for i: int in range(n):
		await process_frame


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _wait(3)
	(main.get("main_menu") as MainMenu).close()
	main.call("_load_city", str(SaveFiles.SAMPLE_CITIES["Large"]))
	await _wait(10)
	(main.get("main_menu") as MainMenu).close()
	main.set("_sim_speed", 0)
	var sky: DayNightController = main.get_node("DayNightController") as DayNightController
	sky.time_of_day_mode = "cycle"
	sky.cycle_enabled = false
	for name: String in TIMES:
		sky.apply_time(float(TIMES[name]))
		# Skip drawing frames nobody keeps; the last ones are drawn so the sky and shadows are right.
		RenderingServer.render_loop_enabled = false
		await _wait(20)
		RenderingServer.render_loop_enabled = true
		await _wait(6)
		await RenderingServer.frame_post_draw
		var img: Image = root.get_texture().get_image()
		img.save_png(out.path_join(name + ".png"))
		var black: int = 0
		var white: int = 0
		var total: int = 0
		for y: int in range(160, img.get_height() - 140, 3):
			for x: int in range(120, img.get_width() - 120, 3):
				var c: Color = img.get_pixel(x, y)
				total += 1
				if c.get_luminance() < 0.03:
					black += 1
				elif c.r > 0.97 and c.g > 0.97 and c.b > 0.97:
					white += 1
		print("[DAY] %s black %.1f%% white %.1f%%" % [name, 100.0 * black / total, 100.0 * white / total])
	quit()
