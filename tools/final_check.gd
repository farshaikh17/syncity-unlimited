extends SceneTree
## Last check of the big push, through the real main scene: start a new city from the region map (it opens paused), build roads,
## zones, power, water and a service, run several months, save as on quit, load it again; then open all four sample plots once.
## godot --headless --path . --script res://tools/final_check.gd
const SEED: int = 918275
var main: Node3D
var problems: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _frames(n: int) -> void:
	for i: int in range(n):
		await process_frame


func _wait_loaded(old: Object) -> void:
	var waited: int = 0
	while (main.get("sim_world") == old or bool(main.get("_loading_in_progress"))) and waited < 4000:
		await process_frame
		waited += 1
	await _frames(5)


func _ok(cond: bool, msg: String) -> void:
	print(("OK   " if cond else "FAIL ") + msg)
	if not cond:
		problems.append(msg)


func _run() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _frames(5)
	var host: Node = main.get("world_host")
	var region: RegionMap = RegionMap.load_or_create(SEED)
	host.set("region", region)
	var free_plot: int = -1
	for p: Dictionary in region.plots:
		if str(p["status"]) == "free" and region.plot_dims(int(p["id"])).x >= 256:
			free_plot = int(p["id"])
			break
	_ok(free_plot >= 0, "the new region has an empty plot to found a city on")
	(main.get("top_bar") as TopBar).select_speed(1)
	var before: Object = main.get("sim_world")
	MainMenu.new_city_plot = free_plot
	MainMenu.new_city_own_land = false
	await main.call("_start_new_city", 1, 128, "Final Check City")
	var w: SimWorld = main.get("sim_world") as SimWorld
	_ok(w != before and w.wide.plot_id == free_plot, "a new city starts on the empty plot")
	_ok(int(main.get("_sim_speed")) == 0, "the new city opens paused")
	# Roads, zones, power, water, one service: a street that touches the starting highway, like a new player's first street.
	var cb: CommandBus = w.command_bus
	var from: Vector2i = Vector2i(-1, -1)
	var dir: Vector2i = Vector2i.ZERO
	var bestd: float = INF
	var middle: Vector2 = Vector2(w.width, w.height) * 0.5
	for t_v: Variant in w.road_graph.extras.historic.keys():
		var t: Vector2i = t_v
		if w.transit.is_historic_rail(t):
			continue
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if w.road_graph.extras.historic.has(t + d):
				continue
			var clear: bool = true
			for i: int in range(1, 30):
				for sd: int in range(-4, 5):
					var q: Vector2i = t + d * i + Vector2i(d.y, d.x) * sd
					if not w.terrain.in_tile_bounds(q.x, q.y) or w.terrain.is_water_tile(q.x, q.y) or (i > 1 and w.road_graph.has_road(q)) or (q != t and w.transit.is_historic_rail(q)):
						clear = false
						break
				if not clear:
					break
			if clear and Vector2(t).distance_to(middle) < bestd:
				bestd = Vector2(t).distance_to(middle)
				from = t
				dir = d
	_ok(from.x >= 0, "there is a clear strip beside the starting highway")
	var side: Vector2i = Vector2i(absi(dir.y), absi(dir.x))
	_ok(cb.place_road(from, from + dir * 20, "road"), "a road can be built from the highway")
	for i: int in [6, 13, 20]:
		cb.place_road(from + dir * i - side * 3, from + dir * i + side * 3, "street")
	var zones: Array = [Zones.Type.RESIDENTIAL_LOW, Zones.Type.COMMERCIAL_LOW, Zones.Type.INDUSTRIAL_LOW]
	var spans: Array = [[2, 12], [13, 17], [18, 20]]
	for z: int in range(3):
		var za: Vector2i = from + dir * int(spans[z][0])
		var zb: Vector2i = from + dir * int(spans[z][1])
		for sd: int in [-3, 1]:
			var r: Rect2i = Rect2i(za + side * sd, Vector2i.ONE).expand(zb + side * (sd + 2))
			r.size += Vector2i.ONE
			cb.zone_area(r, zones[z])
	for id: String in ["coal_plant", "water_tower", "police_station"]:
		var done: bool = false
		for i: int in range(2, 20):
			for sd: int in [-8, 5, -10, 7, -6, 4]:
				if not done and w.get_placement_problem(id, from + dir * i + side * sd) == "":
					done = cb.place_service(from + dir * i + side * sd, id)
		_ok(done, "%s can be built" % id)
	(main.get("top_bar") as TopBar).select_speed(1)
	var pop0: int = w.demand_model.pop_total
	for m: int in range(12):
		w.tick(30)
		await process_frame
	_ok(w.buildings.size() > 0, "buildings grew in 12 months (%d buildings, %d people, %d money)" % [w.buildings.size(), w.demand_model.pop_total, w.funds])
	# Save as on quit, then load it again.
	var saved: bool = bool(main.call("_save_on_quit"))
	_ok(saved, "Save and Quit wrote the city and its automatic copy")
	var path: String = SaveFiles.path_for(w.city_name)
	var pop: int = w.demand_model.pop_total
	var funds: int = w.funds
	var count: int = w.buildings.size()
	var old: Object = main.get("sim_world")
	main.call("_load_city", path)
	await _wait_loaded(old)
	var back: SimWorld = main.get("sim_world") as SimWorld
	_ok(back != old and back.city_name == w.city_name, "the saved city opens again")
	_ok(back.buildings.size() == count and back.demand_model.pop_total == pop and back.funds == funds, "it is the same city after loading (%d buildings, %d people, %d money)" % [back.buildings.size(), back.demand_model.pop_total, back.funds])
	for i: int in range(3):
		back.tick(30)
		await process_frame
	_ok(not back.buildings.is_empty(), "it keeps running after loading")
	# Every sample plot, once.
	var live: RegionMap = host.get("region") as RegionMap
	for p: Dictionary in live.plots:
		if not p.has("sample") or str(p["status"]) == "player":
			continue
		var prev: Object = main.get("sim_world")
		host.call("open_sample", int(p["id"]))
		await _wait_loaded(prev)
		var s: SimWorld = main.get("sim_world") as SimWorld
		_ok(s != prev and s.wide.plot_id == int(p["id"]), "sample %s opens on its plot" % str(p["sample"]))
		_ok(int(main.get("_sim_speed")) == 0, "sample %s opens paused" % str(p["sample"]))
		var p0: int = s.demand_model.pop_total
		for i: int in range(3):
			s.tick(30)
			await process_frame
		_ok(s.demand_model.pop_total > 0 and s.funds > -100000, "sample %s runs three months (%d -> %d people, %d money)" % [str(p["sample"]), p0, s.demand_model.pop_total, s.funds])
	# Clean up what this check wrote.
	for entry: Dictionary in SaveFiles.list():
		var n: String = str(entry.get("name", ""))
		if n.begins_with("Final Check") or RegionSamples.KINDS.any(func(k: Dictionary) -> bool: return str(SaveLoad.read_header(str(k["path"])).get("name", "")) == n.get_slice(" (", 0)):
			for f: String in SaveFiles.newest_paths(str(entry["path"])):
				DirAccess.remove_absolute(f)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(RegionMap.store_path(SEED)))
	print("PROBLEMS: %d" % problems.size())
	quit(1 if not problems.is_empty() else 0)
