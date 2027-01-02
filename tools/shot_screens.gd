extends SceneTree
## Takes pictures of many screens in ONE run (loading the game takes minutes). Run:
## xvfb-run -a godot --path . --script res://tools/shot_screens.gd -- <out dir> <width> <dark|light> [page,page,...]
## Pages: hall0..hall12, graphs, advisor0, guide, demand, cheats, views, viewlist, settings, newcity,
## load, help, controls, options, home. Each page is opened, photographed and closed again.

func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "/tmp/shots"
	var width: int = int(args[1]) if args.size() > 1 else 1366
	var dark: bool = args.size() < 3 or args[2] == "dark"
	var pages: PackedStringArray = args[3].split(",") if args.size() > 3 else PackedStringArray(["hall0", "hall3", "hall4", "graphs", "advisor0", "guide", "demand", "viewlist", "views", "settings", "newcity", "load", "help", "controls", "options"])
	DirAccess.make_dir_recursive_absolute(out)
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(width, width * 9 / 16)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var main: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	vp.add_child(main)
	for i: int in range(10):
		await process_frame
	main.call("bind_world", ShowcaseBuilder.build_showcase_world())
	main.set("_sim_speed", 0)
	(main.get_node("DayNightController") as DayNightController).cycle_enabled = false
	UiTheme.set_dark_mode(dark)
	var menu: MainMenu = main.get_node("MainMenu") as MainMenu
	menu.close()
	var w: SimWorld = main.get("sim_world") as SimWorld
	w.tick(w.ticks_per_month * 3)
	for i: int in range(6):
		await process_frame
	for page: String in pages:
		var close: Callable = func() -> void: pass
		if page.begins_with("hall"):
			var hall: BudgetPanel = main.get_node("BudgetPanel") as BudgetPanel
			hall.open_tab(int(page.substr(4)))
			close = hall.close
		elif page == "graphs":
			var gp: GraphPanel = main.get_node("GraphPanel") as GraphPanel
			gp.toggle_visible()
			close = gp.close
		elif page.begins_with("advisor"):
			var ap: AdvisorPanel = main.get_node("AdvisorPanel") as AdvisorPanel
			ap.toggle(int(page.substr(7)))
			close = func() -> void: ap.toggle(int(page.substr(7)))
		elif page == "guide":
			var gd: GuidePanel = main.get("guide") as GuidePanel
			gd.replay()
			close = gd.skip
		elif page == "demand":
			var dp: DemandPanel = main.get_node("DemandPanel") as DemandPanel
			dp.toggle_visible()
			close = dp.close
		elif page == "cheats":
			var cp: CheatPanel = main.get_node("CheatPanel") as CheatPanel
			cp.toggle_visible()
			close = cp.close
		elif page == "viewlist":
			var ib: InfoViewBar = main.get_node("InfoViewBar") as InfoViewBar
			ib._toggle.visible = true
			ib.map_toggle = Callable()
			ib._list.visible = true
			close = func() -> void: ib._list.visible = false
		elif page == "views":
			var ib2: InfoViewBar = main.get_node("InfoViewBar") as InfoViewBar
			ib2._toggle.visible = true
			ib2.map_toggle = Callable()
			ib2._list.visible = false
			ib2._select(InfoViewBar.VIEWS[11])
			close = func() -> void: ib2._select(InfoViewBar.VIEWS[0])
		elif page == "region":
			var host: WorldHost = main.get("world_host") as WorldHost
			host.region_screen.open(host.region, host.world)
			close = host.region_screen.close
		elif page == "options":
			menu._is_start = false
			menu._open("options")
			close = menu.close
		elif page == "newcity":
			menu._open("new")
			close = menu.close
		elif page == "home":
			menu._open("home")
			close = menu.close
		else:
			menu._open(page)
			close = menu.close
		for i: int in range(24):
			await process_frame
		vp.get_texture().get_image().save_png("%s/%s_%d_%s.png" % [out, page, width, "dark" if dark else "light"])
		print("SHOT ", page)
		close.call()
		for i: int in range(4):
			await process_frame
	quit()
