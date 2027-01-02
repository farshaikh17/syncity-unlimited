extends SceneTree
## Makes the two sample cities the region needs: a farming town and an industrial city. Only player commands, no cheats for
## power, water or money; the city is played for YEARS years (default 5) and saved as a sample.
## godot --headless --path . --script res://tools/make_region_samples.gd            (MODE=farm or MODE=industrial, YEARS=5)
## Set SAVE=1 to write the file into assets/showcase/; without it only the numbers are printed.

const FUNDS_KEPT: int = 150000


func _init() -> void:
	call_deferred("_run")


func _w(seed_value: int) -> SimWorld:
	var w: SimWorld = SimWorld.new(seed_value, 128, 128)
	w.terrain.heights.fill(2.0)
	w.milestones.enforce_unlocks = false
	return w


func _grid(w: SimWorld) -> void:
	w.command_bus.place_road(Vector2i(0, 60), Vector2i(127, 60), "road")
	w.command_bus.place_road(Vector2i(60, 0), Vector2i(60, 127), "road")
	for y: int in [40, 50, 70, 80]:
		w.command_bus.place_road(Vector2i(10, y), Vector2i(110, y), "road")
	for x: int in [30, 90]:
		w.command_bus.place_road(Vector2i(x, 40), Vector2i(x, 80), "road")


func _put(w: SimWorld, tile: Vector2i, id: String) -> void:
	if not w.command_bus.place_service(tile, id):
		print("[make] could not place ", id, " at ", tile)


func _services(w: SimWorld, spots: Array[Vector2i]) -> void:
	var ids: Array[String] = ["elementary_school", "health_clinic", "police_station", "fire_station", "park"]
	for i: int in range(mini(spots.size(), ids.size())):
		_put(w, spots[i], ids[i])


func _farm() -> SimWorld:
	var w: SimWorld = _w(5)
	w.city_name = "Harvest Vale"
	_grid(w)
	for y: int in [41, 46, 51, 56, 61, 66, 71, 76]:
		w.command_bus.zone_area(Rect2i(10, y, 18, 4), Zones.Type.RESIDENTIAL_LOW, false, false)
		w.command_bus.zone_area(Rect2i(64, y, 24, 4), Zones.Type.INDUSTRIAL_LOW, false, false)
	for y: int in [46, 51, 66, 71]:
		w.command_bus.zone_area(Rect2i(34, y, 24, 4), Zones.Type.COMMERCIAL_LOW, false, false)
	for x: int in [36, 42, 48]:
		w.utilities.place_utility(Vector2i(x, 55), "wind_turbine", w)
	_put(w, Vector2i(93, 43), "coal_plant")
	for y: int in [53, 58, 63, 68]:
		_put(w, Vector2i(31, y), "water_tower")
	_put(w, Vector2i(62, 43), "food_plant")
	_put(w, Vector2i(62, 48), "farmers_market")
	_services(w, [Vector2i(12, 82), Vector2i(20, 82), Vector2i(28, 82), Vector2i(36, 82), Vector2i(44, 82)])
	return w


func _industrial() -> SimWorld:
	var w: SimWorld = _w(9)
	w.city_name = "Ironworks"
	_grid(w)
	for y: int in [41, 46, 51, 56, 61, 66, 71, 76]:
		w.command_bus.zone_area(Rect2i(10, y, 18, 4), Zones.Type.RESIDENTIAL_MEDIUM, false, false)
		w.command_bus.zone_area(Rect2i(64, y, 24, 4), Zones.Type.INDUSTRIAL_MEDIUM, false, false)
	for y: int in [46, 51, 66, 71]:
		w.command_bus.zone_area(Rect2i(34, y, 24, 4), Zones.Type.COMMERCIAL_LOW, false, false)
	_put(w, Vector2i(93, 43), "coal_plant")
	_put(w, Vector2i(93, 53), "coal_plant")
	_put(w, Vector2i(93, 63), "coal_plant")
	for y: int in [53, 58, 63, 68, 73]:
		_put(w, Vector2i(31, y), "water_tower")
	_services(w, [Vector2i(12, 82), Vector2i(20, 82), Vector2i(28, 82), Vector2i(36, 82), Vector2i(44, 82)])
	_put(w, Vector2i(112, 70), "landfill")
	return w


func _run() -> void:
	var mode: String = OS.get_environment("MODE") if OS.has_environment("MODE") else "farm"
	var years: int = int(OS.get_environment("YEARS")) if OS.has_environment("YEARS") else 5
	var w: SimWorld = _farm() if mode == "farm" else _industrial()
	if OS.get_environment("CHEATS") == "1":
		for flag: String in ["unlimited_power", "unlimited_water"]:
			w.cheats.set_flag(w, flag, true)
	var started: int = w.funds
	for m: int in range(years * 12):
		w.tick(30)
		if m % 6 == 5:
			print("[%s] month %d: people %d, money %d, net %d, buildings %d" % [mode, m + 1, w.demand_model.pop_total, w.funds, int(w.budget.last_net), w.buildings.size()])
	var pw: Dictionary = w.utilities.get_balance(w, "power_plant")
	var wt: Dictionary = w.utilities.get_balance(w, "water_source")
	print("[%s] power use %s / supply %s, water use %s / supply %s, held back %s, bars R%.2f C%.2f I%.2f" % [mode, str(pw["use"]), str(pw["supply"]), str(wt["use"]), str(wt["supply"]), str(w.demand_model.held_back), w.demand_model.bar_r, w.demand_model.bar_c, w.demand_model.bar_i])
	w.funds = mini(w.funds, FUNDS_KEPT)
	print("[%s] done: %s, people %d, money %d (started %d), bankrupt=%s" % [mode, w.city_name, w.demand_model.pop_total, w.funds, started, str(w.budget.bankruptcy_triggered)])
	if mode == "farm":
		var r: Dictionary = FarmReport.describe(w)
		print("[farm] farms %d, farm jobs %d, fed share %.2f, problem: %s" % [r["farms"], r["jobs"], r["fed_share"], str(r["problem"])])
	if OS.get_environment("SAVE") == "1":
		var out: String = "res://assets/showcase/%s.city" % ("grown_harvest_vale" if mode == "farm" else "grown_ironworks")
		print("[", mode, "] saved=", SaveLoad.save_to_file(w, out, w.city_name))
	quit()
