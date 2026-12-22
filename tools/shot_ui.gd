extends SceneTree
## Takes a picture of the running game's interface. Run:
## xvfb-run -a godot --path . --script res://tools/shot_ui.gd -- <output.png> <menu page: home|settings|none|advisorN> [width] [city]

func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp/ui.png"
	var page: String = args[1] if args.size() > 1 else "none"
	var width: int = int(args[2]) if args.size() > 2 else 1280
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(width, width * 9 / 16)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	vp.add_child(main)
	for i: int in range(10):
		await process_frame
	var showcase: bool = args.size() > 3 and args[3] == "city"
	if showcase:
		main.call("bind_world", ShowcaseBuilder.build_showcase_world())
		main.set("_sim_speed", 0)
		(main.get_node("DayNightController") as DayNightController).cycle_enabled = false
		for i: int in range(6):
			await process_frame
	var menu: MainMenu = main.get_node("MainMenu") as MainMenu
	if page == "none":
		menu.close()
	elif page.begins_with("advisor"):
		menu.close()
		(main.get_node("AdvisorPanel") as AdvisorPanel).toggle(int(page.substr(7)))
	elif page.begins_with("graphs"):
		menu.close()
		var w3: SimWorld = main.get("sim_world") as SimWorld
		w3.tick(w3.ticks_per_month * 40)
		var gp: GraphPanel = main.get_node("GraphPanel") as GraphPanel
		gp.toggle_visible()
		gp.select_stat("funds" if page == "graphs_money" else "population")
	elif page == "settings":
		menu._open("settings")
	for i: int in range(20):
		await process_frame
	vp.get_texture().get_image().save_png(out)
	quit()
