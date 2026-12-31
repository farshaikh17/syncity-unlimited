extends SceneTree
## CPU/frame timing on the same showcase scene. Headless does not measure GPU shader compilation.
## godot --headless --path . --script res://tools/benchmark_settings_changes.gd
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(1366,768)
	vp.own_world_3d = true
	root.add_child(vp)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	vp.add_child(main)
	for i: int in range(3): await process_frame
	var w: SimWorld = ShowcaseBuilder.build_showcase_world()
	var s := GameSettings.new()
	s.auto_performance = false
	s.apply_preset(GameSettings.QualityPreset.MEDIUM)
	s.time_of_day_mode = "day"
	main.set("settings",s)
	main.call("bind_world", w)
	main.set("_sim_speed",0)
	var menu: MainMenu = main.get_node("MainMenu")
	menu.setup(s)
	menu._open("settings")
	for i: int in range(40): await process_frame
	print("BENCH city buildings ",w.buildings.size())
	for test: String in ["quality","palette","quality","palette","quality","palette"]:
		var start: int = Time.get_ticks_usec()
		if test == "quality":
			s.apply_preset(GameSettings.QualityPreset.HIGH if s.quality_preset == GameSettings.QualityPreset.MEDIUM else GameSettings.QualityPreset.MEDIUM)
		else:
			s.colour_blind = not s.colour_blind
		main.call("_apply_settings",s)
		var elapsed: float = (Time.get_ticks_usec()-start)/1000.0
		var longest: float = 0.0
		var last: int = Time.get_ticks_usec()
		for i: int in range(35):
			await process_frame
			var now: int = Time.get_ticks_usec()
			longest = maxf(longest,(now-last)/1000.0)
			last = now
		print("BENCH ",test," immediate ms ",elapsed," biggest subsequent frame ms ",longest)
	vp.free()
	quit()
