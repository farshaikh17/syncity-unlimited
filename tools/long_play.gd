extends SceneTree
## V3-63 long play: four cities of one region, next door to each other, played year by year for YEARS (default 50) with only player commands.
## Every year each city is saved, closed, opened again and played for 12 months, the way a player travels around the region.
## Prints a table per year and a list of problems. Run: godot --headless --path . --script res://tools/long_play.gd
## Options as environment variables: YEARS=50, REGION_SEED=7, ONLY_ROW=1 prints one line per year (all cities together).

const THEMES: Array[String] = ["indian", "american", "european", "glass"]
const CITIES: int = 4

var region: RegionMap
var plots: Array[int] = []
var worlds: Array[SimWorld] = []
var players: Array[CityPlayer] = []
var paths: Array[String] = []
var signatures: Array[Dictionary] = []
var problems: Array[String] = []
var _last_json: String = ""
var _before_json: Array[String] = ["", "", "", ""]
var slowest_ms: float = 0.0
var slowest_where: String = ""
var _last_pop: Array[int] = [0, 0, 0, 0]
var _slow_days: int = 0 # days over 50 ms once the cities are big
var _slow_month_end: int = 0 # of those, the last day of a month
var _month_end_ms: float = 0.0
var _other_ms: float = 0.0


func _init() -> void:
	var years: int = int(OS.get_environment("YEARS")) if OS.has_environment("YEARS") else 50
	var region_seed: int = int(OS.get_environment("REGION_SEED")) if OS.has_environment("REGION_SEED") else 7
	region = RegionMap.new()
	region.generate(region_seed)
	plots = _pick_chain()
	if plots.size() < CITIES:
		print("PROBLEM: no chain of four big plots in region %d" % region_seed)
		quit(1)
		return
	print("Region %d, plots %s (a chain: each one touches the next)" % [region_seed, str(plots)])
	for i: int in range(CITIES):
		var dims: Vector2i = region.plot_dims(plots[i])
		var w: SimWorld = SimWorld.new(int(region.plots[plots[i]]["seed"]), dims.x, dims.y)
		w.city_name = "Long %d" % (i + 1)
		w.terrain.heights.fill(2.0) # the player levels the ground first, like tools/playtest.gd
		w.wide.region_seed = region_seed
		w.wide.plot_id = plots[i]
		w.wide.set_city_theme(w, THEMES[i])
		paths.append("user://long_play_%d.city" % i)
		var player: CityPlayer = CityPlayer.new(w)
		player.sides = _sides_of(plots[i])
		player.start()
		worlds.append(w)
		players.append(player)
		signatures.append({})
		region.record_world(w, paths[i])
	print("| Year | City | Theme | Pop | Jobs | Funds | Net/mo | Buildings | Visitors | Shoppers | Trade | Commute out/in | Sold | Slowest day ms |")
	print("|---:|---|---|---:|---:|---:|---:|---:|---:|---:|---|---|---:|---:|")
	for year: int in range(1, years + 1):
		for i: int in range(CITIES):
			_play_year(i, year)
		var total: int = 0
		for w2: SimWorld in worlds:
			total += w2.demand_model.pop_total
		if year == 1:
			slowest_ms = 0.0 # the very first days of a game load things once; they say nothing about play
		print("| %d | TOTAL | | %d | | | | | | | | | | |" % [year, total])
	print("Total after %d years: %d people. Slowest day %.1f ms (%s)." % [years, _total_pop(), slowest_ms, slowest_where])
	print("Cities above 10,000 people: %d days over 50 ms, %d of them the last day of a month. Slowest month-end day %.1f ms, slowest other day %.1f ms." % [_slow_days, _slow_month_end, _month_end_ms, _other_ms])
	print("PROBLEMS: %d" % problems.size())
	for p: String in problems:
		print("  - ", p)
	for path: String in paths:
		if OS.get_environment("KEEP_SAVES") == "":
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	quit(0 if problems.is_empty() else 2)


func _total_pop() -> int:
	var total: int = 0
	for w: SimWorld in worlds:
		total += w.demand_model.pop_total
	return total


## Four big plots in a row: every one touches the next. Only plots 256 tiles wide, which the careful player's layout fits (it adapts to their height).
func _pick_chain() -> Array[int]:
	var big: Array[int] = []
	for p: Dictionary in region.plots:
		if region.plot_dims(int(p["id"])).x == 256:
			big.append(int(p["id"]))
	for start: int in big:
		var chain: Array[int] = [start]
		if _extend(chain, big):
			return chain
	return []


func _extend(chain: Array[int], big: Array[int]) -> bool:
	if chain.size() == CITIES:
		return true
	for nb: Dictionary in region.neighbours_of(chain[chain.size() - 1]):
		var id: int = int(nb["id"])
		if big.has(id) and not chain.has(id):
			chain.append(id)
			if _extend(chain, big):
				return true
			chain.pop_back()
	return false


func _sides_of(plot_id: int) -> Array[String]:
	var out: Array[String] = []
	for nb: Dictionary in region.neighbours_of(plot_id):
		if plots.has(int(nb["id"])) and not out.has(str(nb["side"])):
			out.append(str(nb["side"]))
	return out


## The whole save as sorted JSON. With DUMP_DIR set, the text is kept so a difference after reopening can be found with a diff.
func _whole_json(w: SimWorld) -> String:
	var text: String = JSON.stringify(SaveLoad.save_to_dict(w), "", true)
	_last_json = text
	return text


func _signature(w: SimWorld) -> Dictionary:
	var stock: int = 0
	for v: Variant in w.deposits.stock.values():
		stock += int(v)
	return {"pop": w.demand_model.pop_total, "funds": w.funds, "buildings": w.buildings.size(), "month": w.month_count, "stock": stock,
		"deals": str(w.neighbours.deals), "connected": str(w.neighbours.connected), "theme": w.wide.city_theme, "heights": hash(w.terrain.heights), "whole save": hash(_whole_json(w))} # sorted keys: the order Godot keeps keys in changes on reload


func _play_year(i: int, year: int) -> void:
	var w: SimWorld = worlds[i]
	if year > 1:
		# Travel: the city was saved when the player left it. Opening it again must give the same city.
		var reopened: SimWorld = SaveLoad.load_from_file(paths[i])
		if reopened == null:
			problems.append("year %d: city %d did not open again" % [year, i + 1])
			return
		var now: Dictionary = _signature(reopened)
		var dump_dir: String = OS.get_environment("DUMP_DIR")
		if dump_dir != "" and str(now["whole save"]) != str((signatures[i] as Dictionary)["whole save"]):
			for pair: Array in [["before", _before_json[i]], ["after", _last_json]]:
				var out: FileAccess = FileAccess.open("%s/y%d_c%d_%s.json" % [dump_dir, year, i + 1, pair[0]], FileAccess.WRITE)
				out.store_string(str(pair[1]))
				out.close()
		for k: String in (signatures[i] as Dictionary).keys():
			if str(now[k]) != str((signatures[i] as Dictionary)[k]):
				problems.append("year %d: city %d reopened with a different %s (%s, was %s)" % [year, i + 1, k, str(now[k]), str((signatures[i] as Dictionary)[k])])
		worlds[i] = reopened
		w = reopened
		players[i].world = w
	region.apply_to_world(w)
	for month: int in range(12):
		for day: int in range(30):
			var t0: int = Time.get_ticks_usec()
			w.tick(1)
			var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
			if w.demand_model.pop_total > 10000:
				if ms > 50.0:
					_slow_days += 1
					_slow_month_end += 1 if day == 29 else 0
				if day == 29:
					_month_end_ms = maxf(_month_end_ms, ms)
				else:
					_other_ms = maxf(_other_ms, ms)
			if ms > slowest_ms:
				slowest_ms = ms
				slowest_where = "year %d, city %d, %d people" % [year, i + 1, w.demand_model.pop_total]
		region.step_month()
		for step: int in range(1 + clampi(w.funds / 30000, 0, 5)):
			players[i].manage()
	_trade_and_visit(i)
	_check(i, year)
	region.record_world(w, paths[i])
	if not SaveLoad.save_to_file(w, paths[i], w.city_name):
		problems.append("year %d: city %d could not be saved" % [year, i + 1])
	signatures[i] = _signature(w)
	_before_json[i] = _last_json
	_print_row(i, year)


## The things a player does for trade: sell spare power and water to the cities next door, buy what is missing, and put up a sight.
func _trade_and_visit(i: int) -> void:
	var w: SimWorld = worlds[i]
	if w.neighbours.connected.is_empty():
		return
	for pair: Array in [["power", "power_plant"], ["water", "water_source"]]:
		var what: String = str(pair[0])
		var spare: int = w.neighbours.real_spare(w, str(pair[1]))
		var b: Dictionary = w.utilities.get_balance(w, str(pair[1]))
		if spare > 600 and w.neighbours.count("buy_" + what) == 0:
			w.neighbours.set_deal("sell_" + what, w.neighbours.count("sell_" + what) + 1, w)
		elif float(b["use"]) > float(b["supply"]) * 0.95:
			w.neighbours.set_deal("buy_" + what, w.neighbours.count("buy_" + what) + 1, w)
	# Jobless people go to work next door, and the companies that want workers let people in.
	var jobless: int = maxi(0, w.traffic.unemployed_workers)
	var wanted: int = roundi(maxf(w.demand_model.bar_c, w.demand_model.bar_i) * 400.0)
	w.wide.set_commuters(w, jobless / WideWorld.COMMUTE_UNIT, wanted / WideWorld.COMMUTE_UNIT)
	if w.demand_model.pop_total > 2500 and w.services.sum_bonus("attraction") <= 0.0:
		for id: String in ["statue", "theme_park", "stadium"]:
			if w.milestones.is_unlocked(id) and w.funds > int(w.services.get_def(id).get("cost", 0)) * 3 and players[i]._place_civic(id):
				break


func _check(i: int, year: int) -> void:
	var w: SimWorld = worlds[i]
	var pop: int = w.demand_model.pop_total
	if w.funds < -200000:
		problems.append("year %d: city %d is $%d in debt" % [year, i + 1, w.funds])
	if is_nan(float(w.funds)) or w.demand_model.pop_total < 0:
		problems.append("year %d: city %d has nonsense numbers" % [year, i + 1])
	if _last_pop[i] > 3000 and pop < _last_pop[i] / 2:
		problems.append("year %d: city %d lost half its people in a year (%d to %d)" % [year, i + 1, _last_pop[i], pop])
	_last_pop[i] = pop
	var n: NeighbourSystem = w.neighbours
	for side: String in n.connected:
		if not _sides_of(plots[i]).has(side):
			problems.append("year %d: city %d is connected to %s, where no city of the test lies" % [year, i + 1, side])
	var sold: int = 0
	for v: Variant in w.deposits.sold_last.values():
		sold += int(v)
	if sold < 0:
		problems.append("year %d: city %d sold a negative amount" % [year, i + 1])


func _print_row(i: int, year: int) -> void:
	var w: SimWorld = worlds[i]
	var jobs: int = 0
	for v: Variant in w.demand_model.jobs_by_kind.values():
		jobs += int(v)
	var sold: int = 0
	for v: Variant in w.deposits.sold_last.values():
		sold += int(v)
	var deals: String = str(w.neighbours.deals).replace("\"", "")
	print("| %d | %s | %s | %d | %d | $%d | $%d | %d | %d | %d | %s | %d/%d | %d | %.1f |" % [
		year, w.city_name, w.wide.city_theme, w.demand_model.pop_total, jobs, w.funds, w.budget.last_net, w.buildings.size(),
		roundi(float(w.specialisations.amounts.get("tourism", 0.0))), w.specialisations.last_shoppers, deals,
		w.wide.commute_out * WideWorld.COMMUTE_UNIT, w.wide.commute_in * WideWorld.COMMUTE_UNIT, sold, slowest_ms])
