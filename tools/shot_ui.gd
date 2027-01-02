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
	elif page == "inspect" or page == "inspect_road" or page == "inspect_land":
		menu.close()
		var w: SimWorld = main.get("sim_world") as SimWorld
		var target: Vector2i = Vector2i.ZERO
		for b_v: Variant in w.buildings.values():
			var b: Dictionary = b_v as Dictionary
			if page == "inspect" and int(b["zone_cat"]) == Zones.Category.RESIDENTIAL and not Query.commute_route(w, b).is_empty():
				target = b["origin"] as Vector2i
				break
		if page == "inspect_road":
			for ty: int in range(w.height):
				for tx: int in range(w.width):
					if w.traffic.edge_volumes.size() > 0 and w.road_graph.get_edge_for_tile(Vector2i(tx, ty)) >= 0 and target == Vector2i.ZERO and tx > 60 and ty > 60:
						target = Vector2i(tx, ty)
		if page == "inspect_land":
			target = Vector2i(20, 20)
		(main.get_node("BuildingInfoPanel") as BuildingInfoPanel).inspect_tile(target)
		(main.get_node("CameraRig") as CameraRig).start_at(w.terrain.tile_to_world(target.x, target.y), 140.0)
	elif page == "trade":
		menu.close()
		var w3: SimWorld = main.get("sim_world") as SimWorld
		if w3.neighbours.connected.is_empty():
			w3.neighbours.connected.append("east")
			w3.neighbours.city_names["east"] = "Eastwick"
		var side3: String = w3.neighbours.connected[0]
		w3.command_bus.trade_deal("make", {"side": side3, "direction": "sell", "good": "coal", "amount": 100})
		w3.command_bus.trade_deal("make", {"side": side3, "direction": "buy", "good": "food", "amount": 100})
		(main.get_node("BudgetPanel") as BudgetPanel).open_tab(4)
	elif page.begins_with("hall"):
		menu.close()
		var w2: SimWorld = main.get("sim_world") as SimWorld
		w2.command_bus.take_loan(BudgetSystem.LOAN_SIZES[0])
		(main.get_node("BudgetPanel") as BudgetPanel).open_tab(int(page.substr(4)))
	elif page == "money":
		menu.close()
		var wm: SimWorld = main.get("sim_world") as SimWorld
		wm.demand_model.pop_total = maxi(wm.demand_model.pop_total, 5000)
		wm.budget.take_loan(wm, BudgetSystem.LOAN_SIZES[0])
		wm.command_bus.debt("bond", DebtMarket.BOND_SIZES[0])
		wm.budget.step_month(wm)
		(main.get_node("BudgetPanel") as BudgetPanel).open_tab(2)
	elif page == "utilities":
		menu.close()
		var wu: SimWorld = main.get("sim_world") as SimWorld
		wu.cheats.unlimited_power = false
		for b_v: Variant in wu.buildings.values():
			(b_v as Dictionary)["has_power"] = false
		wu.civics.sewage_warning = true
		wu.civics.sewage_made = 2000.0
		wu.civics.sewage_capacity = 1600.0
		(main.get_node("BudgetPanel") as BudgetPanel).open_tab(1)
	elif page == "responders":
		menu.close()
		var wr: SimWorld = main.get("sim_world") as SimWorld
		wr.milestones.enforce_unlocks = false
		for b_v: Variant in wr.buildings.values():
			wr.fires.ignite(wr, int((b_v as Dictionary)["id"]))
			break
		for d: int in range(16):
			wr.fires.step_day(wr)
		(main.get_node("BudgetPanel") as BudgetPanel).open_tab(1)
		for i: int in range(5):
			await process_frame
		for sc_v: Node in main.get_node("BudgetPanel").find_children("*", "ScrollContainer", true, false):
			(sc_v as ScrollContainer).scroll_vertical = 100000
	elif page.begins_with("graphs"):
		menu.close()
		var w3: SimWorld = main.get("sim_world") as SimWorld
		w3.tick(w3.ticks_per_month * 40)
		var gp: GraphPanel = main.get_node("GraphPanel") as GraphPanel
		gp.toggle_visible()
		gp.select_stat("funds" if page == "graphs_money" else "population")
	elif page == "cheats":
		menu.close()
		(main.get_node("CheatPanel") as CheatPanel).toggle_visible()
	elif page == "region" or page == "region_alone":
		menu.close()
		var host: WorldHost = main.get("world_host") as WorldHost
		if page == "region_alone":
			host.set_computer_towns(false)
		host.region_screen.open(host.region, host.world)
	elif page.begins_with("tray_"):
		menu.close()
		(main.get_node("BottomToolbar") as BottomToolbar).open_category(page.trim_prefix("tray_"))
	elif page == "demand":
		menu.close()
		(main.get_node("DemandPanel") as DemandPanel).toggle_visible()
	elif page == "hidden":
		menu.close()
		main.call("set_ui_hidden", true)
	elif page == "speedtest":
		menu.close()
		var st_main: Node3D = main as Node3D
		var cfg: GameSettings = st_main.get("settings") as GameSettings
		var rig: CameraRig = st_main.get_node("CameraRig") as CameraRig
		var before: String = "%d %s %s" % [int(cfg.quality_preset), str(rig.position), str(rig.get("_zoom_distance"))]
		var sp: SpeedTestPanel = st_main.get("speed_test_panel") as SpeedTestPanel
		sp.start()
		var guard: int = 0
		while not (sp._test == null and sp.is_open() and sp._copy_btn.visible) and guard < 6000:
			await process_frame
			guard += 1
		var after: String = "%d %s %s" % [int(cfg.quality_preset), str(rig.position), str(rig.get("_zoom_distance"))]
		print("RESTORED: ", before == after, " | ", before, " | ", after)
		print(sp._report)
	elif page == "settings":
		menu._open("settings")
	elif page == "plotstart":
		MainMenu.new_city_plot = 3
		await main.call("_start_new_city", 1, 256, "Plot Town")
		menu.close()
		var w: SimWorld = main.get("sim_world") as SimWorld
		print("PLOTSTART ", w.city_name, " ", w.width, "x", w.height, " plot=", w.wide.plot_id, " region_land=", w.wide.land_from_region)
		MainMenu.new_city_plot = -1
	elif page == "newcity":
		menu._open("new")
	elif page == "options":
		menu._is_start = false
		menu._open("options")
	elif page == "menuhome":
		menu._open("home")
	elif page == "help":
		menu._open("help")
	elif page == "controls":
		menu._open("controls")
	for i: int in range(20):
		await process_frame
	vp.get_texture().get_image().save_png(out)
	quit()
