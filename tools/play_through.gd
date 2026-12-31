extends SceneTree
## Plays the game the way a person would start it: region, a plot, roads, zones, services, a bus line, save and load,
## with a screenshot of each step. Run under a display: --script res://tools/play_through.gd -- <out folder>

var _main: Node
var _out: String = "/tmp/play"


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	call_deferred("_run")


func _wait(n: int) -> void:
	for i: int in range(n):
		await process_frame


func _shot(name: String) -> void:
	await _wait(8)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("[PLAY] shot ", name, " at ", Time.get_ticks_msec(), " ms")


func _say(what: String, ok: Variant) -> void:
	print("[PLAY] ", what, " -> ", ok)


func _run() -> void:
	print("[PLAY] script start ", Time.get_ticks_msec(), " ms")
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await _wait(3)
	print("[PLAY] main ready ", Time.get_ticks_msec(), " ms")
	await _shot("01-start")
	var host: WorldHost = _main.get("world_host") as WorldHost
	var menu: MainMenu = _main.get("main_menu") as MainMenu
	var plot: int = -1
	var dry: float = -1.0
	for p: Dictionary in host.region.plots:
		var id: int = int(p["id"])
		if str(p["status"]) != "free":
			continue
		var share: float = float(host.region_screen.call("_profile", id).get("buildable", 0.0))
		if share > dry:
			dry = share
			plot = id
	_say("driest free plot", [plot, dry])
	menu.show_new_on_plot(plot, str(host.region.plots[plot]["name"]))
	await _shot("02-new-city")
	var began: int = Time.get_ticks_msec()
	var world: SimWorld = host.new_world_on_plot(plot, "Play Test")
	_say("new city on plot %d in %d ms" % [plot, Time.get_ticks_msec() - began], world != null)
	menu.close()
	_main.call("bind_world", world)
	_main.set("_is_players_city", true)
	_main.set("_sim_speed", 0)
	_say("render loop on", RenderingServer.render_loop_enabled)
	await _shot("03-land")
	_say("money", world.funds)
	var historic: Array = world.road_graph.extras.historic.keys()
	_say("historic highway tiles", historic.size())
	# The first street: out from the historic highway to flat dry ground.
	var from: Vector2i = Vector2i(-1, -1)
	var dir: Vector2i = Vector2i.ZERO
	var best: float = INF
	var middle: Vector2 = Vector2(world.width, world.height) * 0.5
	for t_v: Variant in historic:
		var t: Vector2i = t_v
		if world.transit.is_historic_rail(t):
			continue # the street starts on the highway, never on the historic railway
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if world.road_graph.extras.historic.has(t + d):
				continue # the street has to leave the highway, not run along it
			var clear: bool = true
			for i: int in range(1, 30):
				var at: Vector2i = t + d * i
				var side: Vector2i = Vector2i(d.y, d.x)
				for s: int in range(-4, 5):
					var q: Vector2i = at + side * s
					if not world.terrain.in_tile_bounds(q.x, q.y) or world.terrain.is_water_tile(q.x, q.y) or (i > 1 and world.road_graph.has_road(q)) or (q != t and world.transit.is_historic_rail(q)):
						clear = false
						break
				if not clear:
					break
			if clear and Vector2(t).distance_to(middle) < best:
				best = Vector2(t).distance_to(middle)
				from = t
				dir = d
	_say("a clear strip beside the highway", from)
	var side: Vector2i = Vector2i(absi(dir.y), absi(dir.x))
	var bus: CommandBus = world.command_bus
	_say("main street", bus.place_road(from, from + dir * 28, "road"))
	_say("why not", world.last_action_error if "last_action_error" in world else "")
	for i: int in [8, 16, 24]:
		bus.place_road(from + dir * i - side * 4, from + dir * i + side * 4, "street")
	var zoned: Array = []
	var zones: Array = [Zones.Type.RESIDENTIAL_LOW, Zones.Type.COMMERCIAL_LOW, Zones.Type.INDUSTRIAL_LOW]
	var spans: Array = [[2, 14], [17, 22], [25, 28]]
	for z: int in range(3):
		var a: Vector2i = from + dir * int(spans[z][0])
		var b: Vector2i = from + dir * int(spans[z][1])
		for s: int in [-3, 1]:
			var p: Vector2i = a + side * s
			var q: Vector2i = b + side * (s + 2)
			var r: Rect2i = Rect2i(p, Vector2i.ONE).expand(q)
			r.size += Vector2i.ONE
			zoned.append(bus.zone_area(r, zones[z]))
	_say("zone areas accepted", zoned)
	world.funds += 400000 # a test player with deep pockets, so the imported buildings can be tried too
	var placed: Array = []
	for id: String in ["coal_plant", "water_tower", "police_station", "fire_station", "health_clinic", "elementary_school", "park", "landfill"]:
		var done: bool = false
		for i: int in range(2, 27):
			for s: int in [-7, 5, -9, 7, -6, 4]:
				if not done and world.get_placement_problem(id, from + dir * i + side * s) == "":
					done = bus.place_service(from + dir * i + side * s, id)
		placed.append("%s:%s" % [id, done])
	_say("services at the start (others are unlocked by growing)", placed)
	world.milestones.unlock_all()
	placed = []
	for id: String in ["police_station", "fire_station", "health_clinic", "elementary_school", "landfill"]:
		var done: bool = false
		for i: int in range(2, 27):
			for k: int in [-10, 10, -12, 12, -14, 14, -16, 16]:
				if not done and world.get_placement_problem(id, from + dir * i + side * k) == "":
					done = bus.place_service(from + dir * i + side * k, id)
		placed.append("%s:%s" % [id, done])
	_say("services after unlocking", placed)
	# Imported models (data/imported): place a few of each kind and make sure they stand and draw.
	placed = []
	for id: String in ["b6_church", "l4_4_civic_library", "l4_1_town_hall_small", "sc63_performing_arts_conservatory", "sc74_japanese_zen_garden", "utility_solar_park", "utility_wind_farm", "utility_water_treatment_plant"]:
		var done2: bool = false
		for i: int in range(2, 27):
			for k: int in [-10, 10, -13, 13, -16, 16, -19, 19, -22, 22, -26, 26, -30, 30]:
				if not done2 and world.get_placement_problem(id, from + dir * i + side * k) == "":
					done2 = bus.place_service(from + dir * i + side * k, id)
		placed.append("%s:%s" % [id, done2] if done2 else "%s:no (%s)" % [id, world.get_placement_problem(id, from + dir * 10 + side * 10)])
	_say("imported buildings placed", placed)
	_say("bus line", bus.build_transit_line("bus", [from + dir * 2, from + dir * 14, from + dir * 26]))
	for month: int in range(12):
		world.tick(30)
		await process_frame
	_say("after a year: people, jobs, funds, buildings", [world.demand_model.pop_total, world.demand_model.jobs_total if "jobs_total" in world.demand_model else -1, world.funds, world.buildings.size()])
	var cam: CameraRig = _main.get_node("CameraRig") as CameraRig
	var centre: Vector2i = from + dir * 14
	var ts: float = world.terrain.tile_size
	cam.look_at_point(world.terrain.tile_to_world(centre.x, centre.y), 260.0)
	await _wait(20)
	await _shot("04-town")
	(_main.get_node("BottomToolbar") as BottomToolbar).open_tool("services", "Police Station")
	await _wait(10)
	await _shot("04b-build-drawer")
	(_main.get_node("BottomToolbar") as BottomToolbar).fold_tray()
	for id: int in range(Advisors.Id.size()):
		pass
	(_main.get_node("AdvisorPanel") as AdvisorPanel).toggle_next()
	await _shot("05-adviser")
	(_main.get_node("AdvisorPanel") as AdvisorPanel).toggle_next()
	for name: String in ["BudgetPanel", "TransitPanel", "DemandPanel", "GraphPanel"]:
		var panel: Node = _main.get_node_or_null(name)
		if panel != null and panel.has_method("toggle_visible"):
			panel.call("toggle_visible")
			await _shot("06-" + name)
			panel.call("toggle_visible")
	var people: int = world.demand_model.pop_total
	_say("save", _main.call("save_city"))
	var path: String = SaveFiles.path_for(world.city_name)
	began = Time.get_ticks_msec()
	_main.call("_load_city", path)
	await _wait(5)
	var loaded: SimWorld = _main.get("sim_world") as SimWorld
	_say("load in %d ms, same people" % (Time.get_ticks_msec() - began), loaded != world and loaded.demand_model.pop_total == people)
	menu.close()
	await _shot("07-loaded")
	_main.call("_return_to_region")
	await _shot("08-region")
	quit()
