class_name TransitSystem
extends RefCounted
## Public transport: bus, tram, metro, train and ferry lines. A line is a list of stops joined by a route. Commuters weigh the trip by
## car against walking to a stop, waiting, riding and walking on, plus the fare; the share who ride is taken off the roads. Each line
## keeps its riders, how full it gets, its income and its running costs.

const DEFAULT_PATH: String = "res://data/transit.json"
const MODES: Array[String] = ["bus", "tram", "metro", "train", "highspeed", "monorail", "ferry", "skytrain", "skybridge"]
## Kinds of transport whose stations can be one and the same building, so passengers change without walking.
const STATION_MODES: Array[String] = ["metro", "train", "highspeed", "monorail", "skytrain"]
const SHARE_TILES: int = 2
## The kinds that run on ordinary railway: each may follow the other's corridor, paying only this share of its own track there.
const RAILWAY_MODES: Array[String] = ["train", "highspeed"]
const SHARED_TRACK: float = 0.4
## What a line can be upgraded with, up to MAX_UPGRADE steps each. "price" is a share of the cost of its vehicles or stations.
const UPGRADES: Dictionary = {
	"speed": {"label": "Faster", "price": 0.4, "text": "A quarter quicker each step"},
	"length": {"label": "Longer", "price": 0.5, "text": "Room for half as many again each step"},
	"station": {"label": "Bigger stations", "price": 0.6, "text": "People walk further to them each step"},
}
const MAX_UPGRADE: int = 2
const MAX_STOPS: int = 24
## Where a train line may run, and how much dearer each tile of new track is than plain track on the ground.
const RAIL_PLACES: Dictionary = {"middle": 1.0, "raised": 2.5, "under": 3.0}

var defs: Dictionary = {}
var cfg: Dictionary = {}
var lines: Dictionary = {} # int line id -> Dictionary, see _new_line
var tracks: Dictionary = {} # mode -> {tile -> number of lines using it}
var next_line_id: int = 1
var pending_stops: Array = [] # bus stops placed one at a time that wait for a second stop before buses can run between them
var mode_fares: Dictionary = {} # mode -> the ticket price of that kind of transport, once the player has set one
var last_income: int = 0
var last_cost: int = 0
var total_daily_riders: float = 0.0

## Four core modes that form the backbone of the public transport system.
const CORE_MODES: Array[String] = ["bus", "tram", "metro", "train"]

var total_daily_transfers: float = 0.0
var total_daily_boardings: float = 0.0
var transfer_rate: float = 0.0
var transfer_discount: float = 0.0 # 0.0 = pay full fare on each leg, 0.5 = 50% discount on transfer legs, 1.0 = free transfers
var farebox_recovery: float = 0.0 # fare revenue / operating upkeep

var transfers_by_line: Dictionary = {} # int line id -> {"in": float, "out": float}
var transfers_by_stop: Dictionary = {} # Vector2i tile -> float transfers/day
var transfers_by_mode: Dictionary = {} # "modeA_to_modeB" -> float transfers/day

var daily_riders_by_mode: Dictionary = {} # mode -> float daily journey riders
var daily_boardings_by_mode: Dictionary = {} # mode -> float daily boardings
var daily_transfers_by_mode: Dictionary = {} # mode -> float transfers

var month_income_by_mode: Dictionary = {} # mode -> int ticket revenue
var month_cost_by_mode: Dictionary = {} # mode -> int upkeep cost
var month_profit_by_mode: Dictionary = {} # mode -> int net profit
var month_riders_by_mode: Dictionary = {} # mode -> int monthly riders

var _access_cache: Dictionary = {}
var _acc: Dictionary = {} # line id -> {"daily": float, "stops": Array[float]} gathered during one traffic step
var _acc_journeys: float = 0.0
var _acc_transfers: float = 0.0
var _acc_boardings: float = 0.0
var _acc_transfers_by_line: Dictionary = {}
var _acc_transfers_by_stop: Dictionary = {}
var _acc_transfers_by_mode: Dictionary = {}
var _acc_riders_by_mode: Dictionary = {}
var _acc_boardings_by_mode: Dictionary = {}
var _planner: TransitPlanner = TransitPlanner.new()
var _revision: int = 0
## External railway corridors entering from a map edge (the starting historic railway and bought rail links).
var external_rails: Array[Dictionary] = []
## Vector2i -> true for every tile belonging to the starting historic railway.
var historic_rail: Dictionary = {}


func _init(path: String = DEFAULT_PATH) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Failed to open transit data: %s" % path)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		ModLoader.changed("transit", parsed)
		defs = (parsed as Dictionary).get("modes", {}) as Dictionary
		cfg = (parsed as Dictionary).get("settings", {}) as Dictionary


static func normalize_mode(mode: String) -> String:
	return "train" if mode == "rail" else mode


func get_def(mode: String) -> Dictionary:
	return defs.get(normalize_mode(mode), {}) as Dictionary


func has_lines() -> bool:
	return not lines.is_empty()


## Bumps whenever lines or stops change, so the picture knows to redraw them.
func revision() -> int:
	return _revision


func add_external_rail(side: String, path: Array[Vector2i], is_historic: bool = false) -> void:
	if path.is_empty():
		return
	external_rails.append({"side": side, "path": path.duplicate(), "historic": is_historic})
	var mode_tracks: Dictionary = tracks.get("train", {}) as Dictionary
	for t: Vector2i in path:
		mode_tracks[t] = int(mode_tracks.get(t, 0)) + 1
		if is_historic:
			historic_rail[t] = true
	tracks["train"] = mode_tracks
	_revision += 1


func is_historic_rail(tile: Vector2i) -> bool:
	return historic_rail.has(tile)


func has_external_rail(tile: Vector2i) -> bool:
	for entry_v: Variant in external_rails:
		var path: Array = (entry_v as Dictionary).get("path", []) as Array
		if path.has(tile):
			return true
	return false


func rail_sides() -> Array[String]:
	var out: Array[String] = []
	for entry_v: Variant in external_rails:
		var s: String = str((entry_v as Dictionary).get("side", ""))
		if not s.is_empty() and not out.has(s):
			out.append(s)
	return out


# ---------------------------------------------------------------------------------------------------------------- commands

func handle(world: SimWorld, payload: Dictionary) -> bool:
	match str(payload.get("op", "")):
		"build_line":
			return _build_line(world, payload)
		"set_line":
			return _set_line(world, payload)
		"edit_stops":
			return _edit_stops(world, payload)
		"remove_line":
			return _remove_line(world, payload)
		"ticket_price":
			return _set_ticket_price(world, str(payload.get("mode", "")), float(payload.get("fare", 0.0)))
		"bus_stop":
			return _place_bus_stop(world, payload.get("tile", Vector2i(-1, -1)) as Vector2i)
		"transfer_discount":
			return _set_transfer_discount(world, float(payload.get("discount", 0.0)))
	return world._fail_action("Unknown transit command")


## A bus stop on its own. The player never draws a route: the stop joins the network's line where it adds the least detour, and when the
## first line is full a new one starts. A lone first stop waits until a second one is placed. Costs the stop, and a bus for every six stops.
func _place_bus_stop(world: SimWorld, tile: Vector2i) -> bool:
	if not world.milestones.is_unlocked("bus"):
		return world._fail_action("Locked: reach the next milestone to unlock Bus")
	var problem: String = bus_stop_problem(world, tile)
	if not problem.is_empty():
		return world._fail_action(problem)
	var def: Dictionary = get_def("bus")
	var stop_cost: int = int(def.get("stop_cost", 0))
	if world.funds < stop_cost:
		return world._fail_action("Not enough funds (need $%d, have $%d)" % [stop_cost, world.funds])
	# Every auto line that still has room, shortest added detour first.
	var open_lines: Array = []
	for line_v: Variant in lines.values():
		var line: Dictionary = line_v as Dictionary
		if bool(line.get("auto", false)) and not bool(line.get("broken", false)) and (line["stops"] as Array).size() < MAX_STOPS:
			open_lines.append(line)
	var best_line: Dictionary = {}
	var best_stops: Array = []
	var best_added: float = INF
	for line_v: Variant in open_lines:
		var line: Dictionary = line_v as Dictionary
		var stops: Array = line["stops"] as Array
		for at: int in range(stops.size() + 1):
			var added: float = 0.0
			if at > 0:
				added += Vector2((stops[at - 1] as Vector2i) - tile).length()
			if at < stops.size():
				added += Vector2((stops[at] as Vector2i) - tile).length()
			if at > 0 and at < stops.size():
				added -= Vector2((stops[at - 1] as Vector2i) - (stops[at] as Vector2i)).length()
			if added >= best_added:
				continue
			var tried: Array = stops.duplicate()
			tried.insert(at, tile)
			if bool(plan(world, "bus", tried, int(line["vehicles"]))["ok"]):
				best_added = added
				best_line = line
				best_stops = tried
	if not best_line.is_empty():
		var vehicles: int = int(best_line["vehicles"])
		var want: int = maxi(vehicles, 1 + best_stops.size() / 6)
		var extra: int = (want - vehicles) * int(def.get("vehicle_cost", 0))
		if world.funds < stop_cost + extra:
			return world._fail_action("Not enough funds (need $%d, have $%d)" % [stop_cost + extra, world.funds])
		var info: Dictionary = plan(world, "bus", best_stops, want)
		world.funds -= stop_cost + extra
		best_line["stops"] = best_stops
		best_line["path"] = info["path"]
		best_line["legs"] = info["legs"]
		best_line["stop_idx"] = info["stop_idx"]
		best_line["vehicles"] = want
		_refresh_line(world, best_line)
		_changed(world)
		return true
	# No line to join: pair it with a waiting stop it can be routed to, else wait for a partner.
	for other_v: Variant in pending_stops:
		var pair: Array = [other_v, tile]
		var made: Dictionary = plan(world, "bus", pair, -1)
		if not bool(made["ok"]):
			continue
		var count: int = int(cfg.get("default_vehicles", 2))
		var total: int = stop_cost + count * int(def.get("vehicle_cost", 0))
		if world.funds < total:
			return world._fail_action("Not enough funds (need $%d, have $%d)" % [total, world.funds])
		world.funds -= total
		pending_stops.erase(other_v)
		var line: Dictionary = _new_line("bus", pair, made, count, "")
		line["auto"] = true
		lines[int(line["id"])] = line
		_refresh_line(world, line)
		_changed(world)
		return true
	world.funds -= stop_cost
	pending_stops.append(tile)
	_changed(world)
	return true


## Set transfer fare discount between 0.0 (no discount) and 1.0 (free transfers).
func _set_transfer_discount(world: SimWorld, discount: float) -> bool:
	transfer_discount = clampf(discount, 0.0, 1.0)
	_planner.forget(false)
	_changed(world)
	return true


## Single-click placement and its hover use exactly the same location rule.
func bus_stop_problem(world: SimWorld, tile: Vector2i) -> String:
	var problem: String = _stop_problem(world, "bus", tile)
	if not problem.is_empty():
		return problem
	if _has_stop("bus", tile) or pending_stops.has(tile):
		return "There is a bus stop here already"
	return bus_spacing_problem(tile)


## New physical stops must leave at least one tile between them, including
## diagonal neighbours. Existing stops may still be shared by manual lines;
## old cities with close stops retain those stops and their routes.
func bus_spacing_problem(tile: Vector2i, drafted: Array = []) -> String:
	if _has_stop("bus", tile) or pending_stops.has(tile):
		return ""
	var gap: int = int(get_def("bus").get("physical_stop_gap_tiles", 2))
	for y: int in range(1 - gap, gap):
		for x: int in range(1 - gap, gap):
			if x == 0 and y == 0:
				continue
			var other: Vector2i = tile + Vector2i(x, y)
			if pending_stops.has(other) or _has_stop("bus", other) or drafted.has(other):
				return "Too close to a bus stop. Leave at least one tile between stops."
	return ""


## The one Railway tool picks the kind of railway from where it runs: a tram along a street, a train over open land, an elevated line
## (sky train above streets, monorail on its own beam over open land) when raised, a metro underground.
static func railway_kind(world: SimWorld, stops: Array, place: String) -> String:
	var on_streets: bool = not stops.is_empty()
	for s_v: Variant in stops:
		if not world.road_graph.has_road(s_v as Vector2i):
			on_streets = false
	match place:
		"under":
			return "metro"
		"raised":
			return "skytrain" if on_streets else "monorail"
	return "tram" if on_streets else "train"


## One price for every line of a kind, also for the lines built later.
func _set_ticket_price(world: SimWorld, mode: String, fare: float) -> bool:
	var m: String = normalize_mode(mode)
	if not MODES.has(m):
		return world._fail_action("No such kind of transport")
	mode_fares[m] = clampf(fare, 0.0, float(cfg.get("max_fare", 2.0)))
	for line_v: Variant in lines.values():
		var line: Dictionary = line_v as Dictionary
		if str(line["mode"]) == m:
			line["fare"] = mode_fares[m]
			_refresh_line(world, line)
	_changed(world)
	return true


func ticket_price(mode: String) -> float:
	var m: String = normalize_mode(mode)
	return float(mode_fares.get(m, get_def(m).get("fare", 0.2)))


## Run the actual traffic assignment on a detached city snapshot, with the
## proposed fare. These are boardings (a transfer counts on each line), not
## promises of future growth. No commands are sent to the live city.
static func forecast_ticket_price(snapshot: Dictionary, mode: String, fare: float) -> Dictionary:
	if not MODES.has(mode):
		return {}
	var shadow: SimWorld = SaveLoad.load_from_dict(snapshot)
	shadow.tuning = snapshot.get("fare_forecast_tuning", shadow.tuning) as Dictionary
	shadow.transit.cfg = snapshot.get("fare_forecast_config", shadow.transit.cfg) as Dictionary
	shadow.transit._set_ticket_price(shadow, mode, fare)
	shadow.traffic.step(shadow)
	var result: Dictionary = shadow.transit.fare_totals(mode, shadow.transit.ticket_price(mode))
	# The disposable world contains the same two back-references as a live
	# city; break them so repeated forecasts do not retain entire maps.
	shadow.traffic._world = null
	shadow.undo_history._world = null
	return result


## Same monthly workday count and per-line rounding as step_month().
func fare_totals(mode: String, fare: float) -> Dictionary:
	var daily: float = 0.0
	var income: int = 0
	var workdays: float = float(cfg.get("workdays_per_month", 22))
	for line: Dictionary in lines.values():
		if str(line["mode"]) != mode:
			continue
		var riders: float = float(line["daily_riders"])
		daily += riders
		income += roundi(riders * workdays * fare)
	return {"daily": daily, "income": income}


## Where a station picked at `tile` should really go: onto the station of another line next to it, if this kind may stand there.
func shared_station(world: SimWorld, mode: String, tile: Vector2i) -> Vector2i:
	if not STATION_MODES.has(mode):
		return tile
	var best: Vector2i = tile
	var best_d: float = float(SHARE_TILES) + 0.5
	for line_v: Variant in lines.values():
		var line: Dictionary = line_v as Dictionary
		if str(line["mode"]) == mode or not STATION_MODES.has(str(line["mode"])):
			continue
		for s_v: Variant in line["stops"] as Array:
			var s: Vector2i = s_v as Vector2i
			var d: float = Vector2(s - tile).length()
			if d < best_d and _stop_problem(world, mode, s).is_empty():
				best = s
				best_d = d
	return best


## What a line would cost and whether it can be built. Used for the hint while the stops are being picked.
func plan(world: SimWorld, mode: String, stops: Array, vehicles: int = -1, place: String = "middle") -> Dictionary:
	var m: String = normalize_mode(mode)
	var def: Dictionary = get_def(m)
	if def.is_empty():
		return {"ok": false, "problem": "Unknown kind of transport", "cost": -1}
	var count: int = vehicles if vehicles > 0 else int(cfg.get("default_vehicles", 2))
	if stops.size() < int(def.get("min_stops", 2)):
		return {"ok": false, "problem": "Pick at least %d stops" % int(def.get("min_stops", 2)), "cost": 0}
	if stops.size() > MAX_STOPS:
		return {"ok": false, "problem": "A line can have at most %d stops" % MAX_STOPS, "cost": 0}
	for i: int in range(stops.size()):
		var problem: String = _stop_problem(world, m, stops[i] as Vector2i)
		if not problem.is_empty():
			return {"ok": false, "problem": problem, "cost": 0}
		if mode == "bus":
			problem = bus_spacing_problem(stops[i] as Vector2i, stops)
			if not problem.is_empty():
				return {"ok": false, "problem": problem, "cost": 0}
		for j: int in range(i):
			if stops[j] == stops[i]:
				return {"ok": false, "problem": "The same stop twice", "cost": 0}
	var rail_place: String = place if RAILWAY_MODES.has(m) and RAIL_PLACES.has(place) else ""
	var route: Dictionary = _route(world, m, stops, rail_place)
	if not bool(route["ok"]):
		return {"ok": false, "problem": str(route["problem"]), "cost": 0}
	var path: Array = route["path"] as Array
	var new_tiles: int = 0
	var new_bridge: int = 0 # new tiles of rail bridge
	var shared_tiles: int = 0 # tiles where the other kind of railway already runs
	for i: int in range(stops.size() - 1):
		var gap: Vector2i = (stops[i + 1] as Vector2i) - (stops[i] as Vector2i)
		if maxi(absi(gap.x), absi(gap.y)) < int(def.get("min_gap_tiles", 0)):
			return {"ok": false, "problem": "Its stations must be at least %d tiles apart" % int(def["min_gap_tiles"]), "cost": 0}
	var mode_tracks: Dictionary = tracks.get(m, {}) as Dictionary
	if float(def.get("track_cost", 0)) > 0.0:
		for t_v: Variant in path:
			if not mode_tracks.has(t_v):
				if RAILWAY_MODES.has(m) and RAILWAY_MODES.any(func(other: String) -> bool: return other != m and (tracks.get(other, {}) as Dictionary).has(t_v)):
					shared_tiles += 1
					continue
				new_tiles += 1
				var t: Vector2i = t_v as Vector2i
				if rail_place != "under" and world.terrain.is_water_tile(t.x, t.y):
					new_bridge += 1
	var new_stops: int = 0
	for s_v: Variant in stops:
		if not _has_stop(m, s_v as Vector2i):
			new_stops += 1
	var cost: int = new_stops * int(def.get("stop_cost", 0)) + roundi((float(new_tiles) + float(shared_tiles) * SHARED_TRACK) * float(def.get("track_cost", 0)) * float(RAIL_PLACES.get(rail_place, 1.0))) + new_bridge * int(def.get("water_cost", 0)) + count * int(def.get("vehicle_cost", 0))
	return {"ok": true, "problem": "", "cost": cost, "path": path, "legs": route["legs"], "stop_idx": route["stop_idx"], "new_tiles": new_tiles, "length_tiles": path.size(), "place": rail_place}


## Quote changes to an existing route without repurchasing its fleet or its
## existing infrastructure. A removed stop or track has no cash refund.
func edit_plan(world: SimWorld, id: int, stops: Array) -> Dictionary:
	if not lines.has(id):
		return {"ok": false, "problem": "No such line", "cost": 0}
	var line: Dictionary = lines[id]
	var mode: String = str(line["mode"])
	if mode == "skybridge":
		return {"ok": false, "problem": "A sky bridge belongs to its tower", "cost": 0}
	for tile: Variant in stops:
		if not tile is Vector2i:
			return {"ok": false, "problem": "Invalid stop location", "cost": 0}
	var info: Dictionary = plan(world, mode, stops, int(line["vehicles"]), str(line.get("place", "middle")))
	if bool(info["ok"]):
		var def: Dictionary = get_def(mode)
		var cost: int = int(info["cost"]) - int(line["vehicles"]) * int(def.get("vehicle_cost", 0))
		# An unconnected, already-paid bus stop may join this line as well.
		if mode == "bus":
			for tile: Vector2i in stops:
				if pending_stops.has(tile) and not _has_stop(mode, tile):
					cost -= int(def.get("stop_cost", 0))
		info["cost"] = maxi(0, cost)
	return info


func _edit_stops(world: SimWorld, payload: Dictionary) -> bool:
	var id: int = int(payload.get("id", -1))
	var stops: Array = payload.get("stops", []) as Array
	var info: Dictionary = edit_plan(world, id, stops)
	if not bool(info["ok"]):
		return world._fail_action(str(info["problem"]))
	var line: Dictionary = lines[id]
	if stops == line["stops"]:
		return true
	var cost: int = int(info["cost"])
	if world.funds < cost:
		return world._fail_action("Not enough funds (need $%d, have $%d)" % [cost, world.funds])
	var mode: String = str(line["mode"])
	world.funds -= cost
	_claim_tracks(mode, line["path"], -1)
	_claim_tracks(mode, info["path"], 1)
	for key: String in ["path", "legs", "stop_idx"]:
		line[key] = info[key]
	line["stops"] = stops.duplicate()
	line["broken"] = false
	# Stop positions are now different; old stop-by-stop counts must not
	# masquerade as demand at the new stops. The next traffic step recounts.
	line["stop_riders"] = []
	_acc.erase(id)
	if mode == "bus":
		for tile: Vector2i in stops:
			pending_stops.erase(tile)
		# A deliberately edited line is now a player-managed route.
		line["auto"] = false
	_refresh_line(world, line)
	_changed(world)
	return true


func _build_line(world: SimWorld, payload: Dictionary) -> bool:
	var mode: String = normalize_mode(str(payload.get("mode", "")))
	if not world.milestones.is_unlocked(mode):
		return world._fail_action("Locked: reach the next milestone to unlock %s" % get_def(mode).get("name", mode))
	var stops: Array = payload.get("stops", []) as Array
	var vehicles: int = clampi(int(payload.get("vehicles", cfg.get("default_vehicles", 2))), 1, int(cfg.get("max_vehicles", 40)))
	var info: Dictionary = plan(world, mode, stops, vehicles, str(payload.get("place", "middle")))
	if not bool(info["ok"]):
		return world._fail_action(str(info["problem"]))
	var cost: int = int(info["cost"])
	if world.funds < cost:
		return world._fail_action("Not enough funds (need $%d, have $%d)" % [cost, world.funds])
	world.funds -= cost
	var line: Dictionary = _new_line(mode, stops, info, vehicles, str(payload.get("name", "")))
	lines[int(line["id"])] = line
	_claim_tracks(mode, info["path"] as Array, 1)
	_refresh_line(world, line)
	_changed(world)
	return true


## The sky bridge a tower's transport level builds. Its price is in the level, so it is not charged again.
func add_bridge(world: SimWorld, a: Vector2i, b: Vector2i) -> bool:
	return _build_line(world, {"mode": "skybridge", "stops": [a, b], "vehicles": 4})


static func _tower_at(world: SimWorld, tile: Vector2i) -> bool:
	return world.services.tile_to_service[tile.y * world.width + tile.x] >= 0


func _set_line(world: SimWorld, payload: Dictionary) -> bool:
	var id: int = int(payload.get("id", -1))
	if not lines.has(id):
		return world._fail_action("No such line")
	var line: Dictionary = lines[id] as Dictionary
	var def: Dictionary = get_def(str(line["mode"]))
	if payload.has("fare"):
		line["fare"] = clampf(float(payload["fare"]), 0.0, float(cfg.get("max_fare", 2.0)))
	if payload.has("name"):
		line["name"] = str(payload["name"]).substr(0, 24)
	if payload.has("vehicles"):
		var want: int = clampi(int(payload["vehicles"]), 1, int(cfg.get("max_vehicles", 40)))
		var delta: int = want - int(line["vehicles"])
		if delta > 0:
			var cost: int = roundi(float(delta * int(def.get("vehicle_cost", 0))) * _vehicle_worth(line))
			if world.funds < cost:
				return world._fail_action("Not enough funds (need $%d, have $%d)" % [cost, world.funds])
			world.funds -= cost
		line["vehicles"] = want
	if payload.has("upgrade"):
		var key: String = str(payload["upgrade"])
		var problem: String = upgrade_problem(line, key)
		if not problem.is_empty():
			return world._fail_action(problem)
		var price: int = upgrade_cost(line, key)
		if world.funds < price:
			return world._fail_action("Not enough funds (need $%d, have $%d)" % [price, world.funds])
		world.funds -= price
		var up: Dictionary = (line.get("up", {}) as Dictionary).duplicate()
		up[key] = upgrade_level(line, key) + 1
		line["up"] = up
		_access_cache.clear()
	_refresh_line(world, line)
	_changed(world)
	return true


static func upgrade_level(line: Dictionary, key: String) -> int:
	return int((line.get("up", {}) as Dictionary).get(key, 0))


## Why this line cannot take this upgrade, or "" when it can.
func upgrade_problem(line: Dictionary, key: String) -> String:
	var mode: String = str(line["mode"])
	if not UPGRADES.has(key):
		return "No such upgrade"
	if mode == "skybridge":
		return "A sky bridge is upgraded with its tower"
	if mode == "bus" and key == "speed":
		return "A bus goes as fast as the traffic. Give it a bus lane"
	if upgrade_level(line, key) >= MAX_UPGRADE:
		return "Already as good as it gets"
	return ""


func upgrade_cost(line: Dictionary, key: String) -> int:
	var def: Dictionary = get_def(str(line["mode"]))
	var base: float = float(int(def.get("vehicle_cost", 0)) * int(line["vehicles"]))
	if key == "station":
		base = float(int(def.get("stop_cost", 0)) * (line["stops"] as Array).size())
	return roundi(base * float((UPGRADES[key] as Dictionary)["price"]))


## How much more than a plain one a vehicle of this line costs.
static func _vehicle_worth(line: Dictionary) -> float:
	return 1.0 + 0.4 * float(upgrade_level(line, "speed")) + 0.5 * float(upgrade_level(line, "length"))


## Room in one vehicle of this line.
func _room_of(line: Dictionary) -> float:
	return float(get_def(str(line["mode"])).get("capacity", 40)) * (1.0 + 0.5 * float(upgrade_level(line, "length")))


func _stop_and_vehicle_upkeep(line: Dictionary) -> float:
	var def: Dictionary = get_def(str(line["mode"]))
	return float((line["stops"] as Array).size()) * float(def.get("stop_upkeep", 0)) * (1.0 + 0.5 * float(upgrade_level(line, "station"))) \
		+ float(line["vehicles"]) * float(def.get("vehicle_upkeep", 0)) * (1.0 + 0.25 * float(upgrade_level(line, "speed") + upgrade_level(line, "length")))


func _remove_line(world: SimWorld, payload: Dictionary) -> bool:
	var id: int = int(payload.get("id", -1))
	if not lines.has(id):
		return world._fail_action("No such line")
	var line: Dictionary = lines[id] as Dictionary
	_claim_tracks(str(line["mode"]), line["path"] as Array, -1)
	lines.erase(id)
	_changed(world)
	return true


## A stop or its road went: lines that lost their stops go too, and bus or tram lines whose road was cut are marked broken.
func remove_stops_in(world: SimWorld, rect: Rect2i) -> bool:
	var any: bool = false
	for waiting_v: Variant in pending_stops.duplicate():
		if rect.has_point(waiting_v as Vector2i):
			pending_stops.erase(waiting_v)
			any = true
	for id_v: Variant in lines.keys():
		var line: Dictionary = lines[id_v] as Dictionary
		var stops: Array = line["stops"] as Array
		var keep: Array = []
		for s_v: Variant in stops:
			if not rect.has_point(s_v as Vector2i) and (str(line["mode"]) != "skybridge" or _tower_at(world, s_v as Vector2i)):
				keep.append(s_v)
		if keep.size() == stops.size():
			continue
		any = true
		_claim_tracks(str(line["mode"]), line["path"] as Array, -1)
		_acc.erase(int(id_v))
		if keep.size() < int(get_def(str(line["mode"])).get("min_stops", 2)):
			lines.erase(id_v)
			continue
		var info: Dictionary = plan(world, str(line["mode"]), keep, int(line["vehicles"]), str(line.get("place", "")))
		if not bool(info["ok"]):
			lines.erase(id_v)
			continue
		line["stops"] = keep
		line["path"] = info["path"]
		line["legs"] = info["legs"]
		line["stop_idx"] = info["stop_idx"]
		line["broken"] = false
		line["stop_riders"] = []
		_claim_tracks(str(line["mode"]), line["path"] as Array, 1)
		_refresh_line(world, line)
	if any:
		_changed(world)
	return any


func on_roads_changed(world: SimWorld) -> void:
	mark_rail(world)
	var any: bool = false
	for line_v: Variant in lines.values():
		var line: Dictionary = line_v as Dictionary
		if not bool(get_def(str(line["mode"])).get("on_road", false)):
			continue
		var route: Dictionary = _route(world, str(line["mode"]), line["stops"] as Array)
		var broken: bool = not bool(route["ok"])
		if broken != bool(line.get("broken", false)):
			line["broken"] = broken
			any = true
		if not broken and (route["path"] as Array) != (line["path"] as Array):
			_claim_tracks(str(line["mode"]), line["path"] as Array, -1)
			line["path"] = route["path"]
			line["legs"] = route["legs"]
			line["stop_idx"] = route["stop_idx"]
			_claim_tracks(str(line["mode"]), line["path"] as Array, 1)
			_refresh_line(world, line)
			any = true
	if any:
		_changed(world)
	mark_stops(world)


func on_bus_lanes_changed(world: SimWorld) -> void:
	for line_v: Variant in lines.values():
		var line: Dictionary = line_v as Dictionary
		if str(line["mode"]) == "bus" and not bool(line.get("broken", false)):
			_retime_bus(world, line)
	_changed(world)


## Which way the lay-by of a stop lies: a wide footpath beside its road tile. ZERO when there is none.
static func bay_side(world: SimWorld, t: Vector2i) -> Vector2i:
	for dir: Vector2i in RoadGraph.DIRS:
		var n: Vector2i = t + dir
		if n.x < 0 or n.y < 0 or n.x >= world.width or n.y >= world.height:
			continue
		var sid: int = world.services.tile_to_service[n.y * world.width + n.x]
		if sid >= 0 and str((world.services.service_buildings[sid] as Dictionary)["def_id"]) == "footpath":
			return dir
	return Vector2i.ZERO


## Buses with nowhere to pull in halt in the lane, and the cars behind wait.
func mark_stops(world: SimWorld) -> void:
	var tiles: Dictionary = {}
	for line_v: Variant in lines.values():
		var line: Dictionary = line_v as Dictionary
		if str(line["mode"]) != "bus" or bool(line.get("broken", false)):
			continue
		for s_v: Variant in line["stops"] as Array:
			if bay_side(world, s_v as Vector2i) == Vector2i.ZERO:
				tiles[s_v as Vector2i] = true
	if world.road_graph.set_kerb_stops(tiles):
		world.traffic.dirty = true


## Marks the road tiles that carry a railway down the middle: a line set to "middle" running along a road of four lanes or more.
func mark_rail(world: SimWorld) -> void:
	var rg: RoadGraph = world.road_graph
	var tiles: Dictionary = {}
	for line_v: Variant in lines.values():
		var line: Dictionary = line_v as Dictionary
		if str(line.get("place", "")) != "middle":
			continue
		var path: Array = line["path"] as Array
		for i: int in range(path.size()):
			var t: Vector2i = path[i] as Vector2i
			if not wide_road(rg, t):
				continue
			# Along the road, not just across it.
			if (i > 0 and wide_road(rg, path[i - 1] as Vector2i)) or (i < path.size() - 1 and wide_road(rg, path[i + 1] as Vector2i)):
				tiles[t] = true
	var changed: Array[Vector2i] = rg.set_rail(tiles)
	if not changed.is_empty():
		world.traffic.dirty = true
		world.road_tiles_changed.emit(changed)


## A road with room for rails in the middle: four lanes or more, and not in a tunnel.
static func wide_road(rg: RoadGraph, t: Vector2i) -> bool:
	return rg.has_road(t) and RoadGraph.is_avenue(rg.get_road_type(t)) and rg.get_level(t) != RoadGraph.LEVEL_TUNNEL


func _changed(world: SimWorld) -> void:
	mark_rail(world)
	mark_stops(world)
	_access_cache.clear()
	_planner.forget(true)
	_revision += 1
	world.traffic.dirty = true
	world.services_changed.emit()


# ---------------------------------------------------------------------------------------------------------------- building

func _new_line(mode: String, stops: Array, info: Dictionary, vehicles: int, line_name: String) -> Dictionary:
	var def: Dictionary = get_def(mode)
	var id: int = next_line_id
	next_line_id += 1
	var label: String = line_name.strip_edges()
	if label.is_empty():
		label = "%s %d" % [str(def.get("name", mode)), id]
	return {
		"id": id, "mode": mode, "place": info["place"], "name": label.substr(0, 24), "stops": stops.duplicate(), "path": info["path"], "legs": info["legs"],
		"stop_idx": info["stop_idx"], "vehicles": vehicles, "fare": ticket_price(mode), "broken": false,
		"daily_riders": 0.0, "stop_riders": [], "load": 0.0, "round_trip": 10.0, "cum": [], "income": 0, "cost": 0, "month_riders": 0,
	}


func _claim_tracks(mode: String, path: Array, delta: int) -> void:
	if float(get_def(mode).get("track_cost", 0)) <= 0.0:
		return
	var mt: Dictionary = tracks.get(mode, {}) as Dictionary
	for t_v: Variant in path:
		var n: int = int(mt.get(t_v, 0)) + delta
		if n <= 0:
			mt.erase(t_v)
		else:
			mt[t_v] = n
	tracks[mode] = mt


func _has_stop(mode: String, tile: Vector2i) -> bool:
	for line_v: Variant in lines.values():
		var line: Dictionary = line_v as Dictionary
		if str(line["mode"]) == mode and (line["stops"] as Array).has(tile):
			return true
	return false


func stop_at(tile: Vector2i) -> Array[int]:
	var out: Array[int] = []
	for line_v: Variant in lines.values():
		var line: Dictionary = line_v as Dictionary
		if (line["stops"] as Array).has(tile):
			out.append(int(line["id"]))
	return out


## What the player sees when pointing at a stop or station: {} when no stop stands on the tile, else
## {"names": [line names], "modes": [kinds], "users": riders a day, "walkers": homes' residents within walking distance, "capacity": people an hour}.
func stop_report(world: SimWorld, tile: Vector2i) -> Dictionary:
	var ids: Array[int] = stop_at(tile)
	if ids.is_empty():
		return {}
	var names: Array[String] = []
	var modes: Array[String] = []
	var users: float = 0.0
	var capacity: float = 0.0
	var radius: float = 0.0
	for id: int in ids:
		var line: Dictionary = lines[id] as Dictionary
		var at: int = (line["stops"] as Array).find(tile)
		names.append(str(line["name"]))
		var mode: String = str(line["mode"])
		if not modes.has(mode):
			modes.append(mode)
		var riders: Array = line.get("stop_riders", []) as Array
		if at >= 0 and at < riders.size():
			users += float(riders[at])
		capacity += _room_of(line) * 60.0 / maxf(1.0, float(line.get("headway", 10.0)))
		radius = maxf(radius, float(get_def(mode).get("walk_radius", 14)) + 3.0 * float(upgrade_level(line, "station")))
	var walkers: int = 0
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if int(b.get("residents", 0)) > 0 and Vector2((b["origin"] as Vector2i) - tile).length() <= radius:
			walkers += int(b["residents"])
	return {"names": names, "modes": modes, "users": roundi(users), "walkers": walkers, "capacity": roundi(capacity)}


func _stop_problem(world: SimWorld, mode: String, tile: Vector2i) -> String:
	var def: Dictionary = get_def(mode)
	if tile.x < 0 or tile.y < 0 or tile.x >= world.width or tile.y >= world.height:
		return "Stop is off the map"
	var water: bool = world.terrain.is_water_tile(tile.x, tile.y)
	if bool(def.get("on_road", false)):
		if not world.road_graph.has_road(tile):
			return "%s stops go on a road" % str(def.get("name", mode))
		if world.road_graph.get_level(tile) == RoadGraph.LEVEL_TUNNEL:
			return "No stops inside a road tunnel"
		return ""
	if bool(def.get("over_water", false)):
		if water:
			return "A ferry dock goes on the shore, not in the water"
		for d: Vector2i in RoadGraph.DIRS:
			var n: Vector2i = tile + d
			if world.terrain.in_tile_bounds(n.x, n.y) and world.terrain.is_water_tile(n.x, n.y):
				return ""
		return "A ferry dock must touch the water"
	if water:
		return "Can't build a station on water"
	if bool(def.get("underground", false)):
		return ""
	if (RAILWAY_MODES.has(mode) or mode == "monorail") and world.road_graph.has_road(tile):
		if wide_road(world.road_graph, tile) and not world.road_graph.is_junction(tile):
			return ""
		return "The station needs empty land, or the middle of a road with four lanes or more"
	if world.road_graph.has_road(tile) or world.tile_to_building[tile.y * world.width + tile.x] >= 0:
		return "The station needs empty land"
	return ""


## Joins the stops with a route. Returns {"ok", "problem", "path", "legs" (minutes per leg), "stop_idx" (where each stop is on the path)}.
func _route(world: SimWorld, mode: String, stops: Array, rail_place: String = "") -> Dictionary:
	var def: Dictionary = get_def(mode)
	var bounds: Rect2i = Rect2i(0, 0, world.width, world.height)
	var path: Array = []
	var legs: Array = []
	var stop_idx: Array = [0]
	var tile_km: float = world.terrain.tile_size / 1000.0
	for i: int in range(stops.size() - 1):
		var a: Vector2i = stops[i] as Vector2i
		var b: Vector2i = stops[i + 1] as Vector2i
		var leg_tiles: Array = []
		var minutes: float = 0.0
		if bool(def.get("on_road", false)):
			var res: Dictionary = world.road_graph.find_shortest_path(a, b)
			if not bool(res["reachable"]):
				return {"ok": false, "problem": "No road joins these stops", "path": [], "legs": [], "stop_idx": []}
			leg_tiles = (res["tiles"] as Array).duplicate()
			var kph: float = float(def.get("speed_kph", 0.0))
			if kph > 0.0:
				minutes = float(maxi(1, leg_tiles.size() - 1)) * tile_km / kph * 60.0
			else:
				minutes = float(res["minutes"]) * float(def.get("road_factor", 1.15))
		else:
			leg_tiles = RoadShapes.free_line(a, b, bounds)
			if rail_place != "" or mode == "monorail":
				var along: Array = _along_road(world.road_graph, a, b)
				if not along.is_empty():
					leg_tiles = along
			var problem: String = _leg_problem(world, def, leg_tiles)
			if not problem.is_empty() and bool(def.get("over_water", false)):
				# The straight way meets land: follow the water round, as a boat does up a winding river.
				var round_tiles: Array[Vector2i] = water_route(world.terrain, a, b)
				if not round_tiles.is_empty():
					leg_tiles = round_tiles
					problem = _leg_problem(world, def, leg_tiles)
			if not problem.is_empty():
				return {"ok": false, "problem": problem, "path": [], "legs": [], "stop_idx": []}
			minutes = float(maxi(1, leg_tiles.size() - 1)) * tile_km / maxf(5.0, float(def.get("speed_kph", 30.0))) * 60.0
		minutes = maxf(float(def.get("min_leg_min", 0.2)), minutes)
		for k: int in range(leg_tiles.size()):
			if k == 0 and not path.is_empty() and path[path.size() - 1] == leg_tiles[0]:
				continue
			path.append(leg_tiles[k])
		legs.append(minutes)
		stop_idx.append(path.size() - 1)
	return {"ok": true, "problem": "", "path": path, "legs": legs, "stop_idx": stop_idx}


## The way from a to b that stays on wide roads, so the railway follows their bends. Empty when the roads do not join them.
static func _along_road(rg: RoadGraph, a: Vector2i, b: Vector2i) -> Array:
	if not wide_road(rg, a) or not wide_road(rg, b):
		return []
	var res: Dictionary = rg.find_shortest_path(a, b)
	if not bool(res["reachable"]):
		return []
	for t_v: Variant in res["tiles"] as Array:
		if not wide_road(rg, t_v as Vector2i):
			return []
	return (res["tiles"] as Array).duplicate()


## The shortest way by water from one dock to another: the dock, water tiles side by side, the other dock. Empty when no water joins them.
static func water_route(terrain: TerrainMap, a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var goals: Dictionary = {}
	for d: Vector2i in RoadGraph.DIRS:
		if terrain.is_water_tile(b.x + d.x, b.y + d.y):
			goals[b + d] = true
	var came: Dictionary = {}
	var steps: Dictionary = {}
	var open: MinHeap = MinHeap.new()
	for d: Vector2i in RoadGraph.DIRS:
		var first: Vector2i = a + d
		if terrain.is_water_tile(first.x, first.y):
			came[first] = a
			steps[first] = 1
			open.push(float(1 + absi(first.x - b.x) + absi(first.y - b.y)), first)
	var out: Array[Vector2i] = []
	if goals.is_empty():
		return out
	while not open.is_empty():
		var at: Vector2i = open.pop() as Vector2i
		if goals.has(at):
			out.append(b)
			while at != a:
				out.append(at)
				at = came[at] as Vector2i
			out.append(a)
			out.reverse()
			return out
		var next_steps: int = int(steps[at]) + 1
		for d: Vector2i in RoadGraph.DIRS:
			var n: Vector2i = at + d
			if not terrain.is_water_tile(n.x, n.y) or (steps.has(n) and int(steps[n]) <= next_steps):
				continue
			steps[n] = next_steps
			came[n] = at
			open.push(float(next_steps + absi(n.x - b.x) + absi(n.y - b.y)), n)
	return out


func _leg_problem(world: SimWorld, def: Dictionary, tiles: Array) -> String:
	if tiles.size() < 2:
		return "Stops are too close together"
	if bool(def.get("over_water", false)):
		var first_water: int = -1
		var last_water: int = -1
		for i: int in range(tiles.size()):
			var t: Vector2i = tiles[i] as Vector2i
			if world.terrain.is_water_tile(t.x, t.y):
				if first_water < 0:
					first_water = i
				last_water = i
		if first_water < 0 or last_water - first_water + 1 < 3:
			return "A ferry must cross open water"
		for i: int in range(first_water, last_water + 1):
			var t2: Vector2i = tiles[i] as Vector2i
			if not world.terrain.is_water_tile(t2.x, t2.y):
				return "The ferry route must stay on the water between its docks"
		return ""
	# Tunnels run under rivers and the sea; trains cross on a rail bridge, which costs extra.
	if bool(def.get("underground", false)) or float(def.get("water_cost", 0.0)) > 0.0:
		return ""
	for t_v: Variant in tiles:
		var t3: Vector2i = t_v as Vector2i
		if world.terrain.is_water_tile(t3.x, t3.y):
			return "Rails cannot cross water. Build a bridge road, or take the ferry"
	return ""


# ---------------------------------------------------------------------------------------------------------------- commuting

## Where on which lines a person at this tile could get on, within walking distance: [{"line", "stop", "walk"}] with walk in minutes.
func nearby(world: SimWorld, tile: Vector2i) -> Array:
	var key: int = tile.y * world.width + tile.x
	if _access_cache.has(key):
		return _access_cache[key] as Array
	var out: Array = []
	var walk_kph: float = float(cfg.get("walk_kph", 4.8))
	for line_v: Variant in lines.values():
		var line: Dictionary = line_v as Dictionary
		if bool(line.get("broken", false)):
			continue
		var radius: float = float(get_def(str(line["mode"])).get("walk_radius", 14)) + 3.0 * float(upgrade_level(line, "station"))
		var best: int = -1
		var best_d: float = INF
		var stops: Array = line["stops"] as Array
		for i: int in range(stops.size()):
			var d: float = Vector2(tile - (stops[i] as Vector2i)).length()
			if d <= radius and d < best_d:
				best_d = d
				best = i
		if best >= 0:
			out.append({"line": int(line["id"]), "stop": best, "walk": best_d * world.terrain.tile_size / 1000.0 / walk_kph * 60.0 * 1.3})
	if _access_cache.size() > 6000:
		_access_cache.clear()
	_access_cache[key] = out
	return out


## The best way to make a trip by public transport, changing lines if that is quicker. Returns {} when there is none, else {"rides":
## [[line, from stop, to stop], ...], "minutes", "share"}: the share of travellers choosing to ride rather than drive.
func consider(world: SimWorld, home: Vector2i, job: Vector2i, car_minutes: float) -> Dictionary:
	if lines.is_empty() or nearby(world, home).is_empty():
		return {}
	var best: Dictionary = _planner.best(world, home, job)
	if best.is_empty():
		return {}
	var car_total: float = car_minutes + float(cfg.get("car_fixed_minutes", 4.0))
	var share: float = 1.0 / (1.0 + exp((float(best["minutes"]) - car_total) / float(cfg.get("choice_scale_minutes", 7.0))))
	# The fullest vehicle on the way decides how many can come along.
	var crowd: float = 1.0
	for ride_v: Variant in best["rides"] as Array:
		crowd = maxf(crowd, float((lines[int((ride_v as Array)[0])] as Dictionary)["load"]))
	best["share"] = share / crowd
	return best


## Remaining daily commuter places, using the same peak-hour model as line load.
## Every leg of a transfer must have room (including a line ridden twice).
func commuter_capacity(world: SimWorld, rides: Array) -> int:
	if rides.is_empty():
		return 0
	var per_line: Dictionary = {}
	for ride: Array in rides:
		var id: int = int(ride[0])
		per_line[id] = int(per_line.get(id, 0)) + 1
	var room: int = 2147483647
	var funding: float = world.budget.get_funding("transit") if world.budget.funding.has("transit") else 1.0
	var peak: float = maxf(0.0001, float(cfg.get("peak_share_of_day", 0.14)) * float(cfg.get("peak_direction_share", 0.65)))
	for id: int in per_line:
		if not lines.has(id) or bool(lines[id].get("broken", false)):
			return 0
		var line: Dictionary = lines[id] as Dictionary
		var vehicles: float = maxf(1.0, float(line["vehicles"]) * funding)
		var headway: float = float(line["round_trip"]) / vehicles
		var hourly: float = _room_of(line) * 60.0 / maxf(1.0, headway)
		var booked: float = float((_acc.get(id, {}) as Dictionary).get("daily", 0.0))
		var daily_room: float = maxf(0.0, maxf(1.0, hourly) / peak - booked)
		room = mini(room, floori(daily_room / (trips_per_commuter_day() * float(per_line[id]))))
	return room


## The planner uses fare as a time penalty when people choose a route.
## A real journey's elapsed time is walk, wait, transfer and ride time only.
## The planner uses fare as a time penalty when people choose a route.
## A real journey's elapsed time is walk, wait, transfer and ride time only.
func travel_minutes(journey: Dictionary) -> float:
	var elapsed: float = float(journey["minutes"])
	var rides: Array = journey.get("rides", []) as Array
	for i: int in range(rides.size()):
		var ride: Array = rides[i] as Array
		var fare_mult: float = 1.0 if i == 0 else maxf(0.0, 1.0 - transfer_discount)
		elapsed -= float((lines[int(ride[0])] as Dictionary)["fare"]) * fare_mult * float(cfg.get("fare_minutes_per_money", 10.0))
	return maxf(0.0, elapsed)


## Counts travellers on every line of their journey, including boardings and transfers.
func record_journey(rides: Array, riders_per_day: float) -> void:
	if riders_per_day <= 0.0 or rides.is_empty():
		return
	_acc_journeys += riders_per_day
	var modes_used: Dictionary = {}
	for i: int in range(rides.size()):
		var ride: Array = rides[i] as Array
		var lid: int = int(ride[0])
		var from_idx: int = int(ride[1])
		var to_idx: int = int(ride[2])
		record(lid, from_idx, to_idx, riders_per_day)
		_acc_boardings += riders_per_day
		if lines.has(lid):
			var m: String = str((lines[lid] as Dictionary)["mode"])
			modes_used[m] = true
			_acc_boardings_by_mode[m] = float(_acc_boardings_by_mode.get(m, 0.0)) + riders_per_day
	for m_k: Variant in modes_used.keys():
		var m_str: String = str(m_k)
		_acc_riders_by_mode[m_str] = float(_acc_riders_by_mode.get(m_str, 0.0)) + riders_per_day

	if rides.size() > 1:
		for i: int in range(rides.size() - 1):
			var r_cur: Array = rides[i] as Array
			var r_nxt: Array = rides[i + 1] as Array
			var lid_from: int = int(r_cur[0])
			var lid_to: int = int(r_nxt[0])
			if not lines.has(lid_from) or not lines.has(lid_to):
				continue
			var line_from: Dictionary = lines[lid_from] as Dictionary
			var line_to: Dictionary = lines[lid_to] as Dictionary
			var m_from: String = str(line_from["mode"])
			var m_to: String = str(line_to["mode"])
			var stop_idx_from: int = int(r_cur[2])
			var stop_idx_to: int = int(r_nxt[1])
			var stops_from: Array = line_from["stops"] as Array
			var stops_to: Array = line_to["stops"] as Array
			var tile_from: Vector2i = stops_from[stop_idx_from] as Vector2i if stop_idx_from < stops_from.size() else Vector2i.ZERO
			var tile_to: Vector2i = stops_to[stop_idx_to] as Vector2i if stop_idx_to < stops_to.size() else Vector2i.ZERO

			_acc_transfers += riders_per_day

			if not _acc_transfers_by_line.has(lid_from):
				_acc_transfers_by_line[lid_from] = {"in": 0.0, "out": 0.0}
			(_acc_transfers_by_line[lid_from] as Dictionary)["out"] = float((_acc_transfers_by_line[lid_from] as Dictionary)["out"]) + riders_per_day

			if not _acc_transfers_by_line.has(lid_to):
				_acc_transfers_by_line[lid_to] = {"in": 0.0, "out": 0.0}
			(_acc_transfers_by_line[lid_to] as Dictionary)["in"] = float((_acc_transfers_by_line[lid_to] as Dictionary)["in"]) + riders_per_day

			if tile_from != Vector2i.ZERO:
				_acc_transfers_by_stop[tile_from] = float(_acc_transfers_by_stop.get(tile_from, 0.0)) + riders_per_day * 0.5
			if tile_to != Vector2i.ZERO:
				_acc_transfers_by_stop[tile_to] = float(_acc_transfers_by_stop.get(tile_to, 0.0)) + riders_per_day * 0.5

			var pair_key: String = "%s_to_%s" % [m_from, m_to]
			_acc_transfers_by_mode[pair_key] = float(_acc_transfers_by_mode.get(pair_key, 0.0)) + riders_per_day


## One ride of a batch of travellers: trips per day for the whole group.
func record(line_id: int, from_stop: int, to_stop: int, riders_per_day: float) -> void:
	if not lines.has(line_id):
		return
	if not _acc.has(line_id):
		var n: int = (lines[line_id]["stops"] as Array).size()
		var arr: Array = []
		arr.resize(n)
		arr.fill(0.0)
		_acc[line_id] = {"daily": 0.0, "stops": arr}
	var entry: Dictionary = _acc[line_id] as Dictionary
	entry["daily"] = float(entry["daily"]) + riders_per_day
	var stop_arr: Array = entry["stops"] as Array
	stop_arr[from_stop] = float(stop_arr[from_stop]) + riders_per_day * 0.5
	stop_arr[to_stop] = float(stop_arr[to_stop]) + riders_per_day * 0.5


func trips_per_commuter_day() -> float:
	return float(cfg.get("trips_per_commute_day", 2)) * (1.0 + float(cfg.get("other_trip_ratio", 0.6)))


## Lines that run on to the city next door, because one of their stops lies at the edge of the map: line id -> {"side", "stop"}.
func lines_next_door(world: SimWorld) -> Dictionary:
	var out: Dictionary = {}
	var reach: int = int(cfg.get("next_door_tiles", 3))
	for id_v: Variant in lines:
		var line: Dictionary = lines[id_v] as Dictionary
		if bool(line.get("broken", false)):
			continue
		var stops: Array = line["stops"] as Array
		for i: int in range(stops.size()):
			var at: Vector2i = stops[i] as Vector2i
			var side: String = "north" if at.y < reach else ("south" if at.y >= world.height - reach else ("west" if at.x < reach else ("east" if at.x >= world.width - reach else "")))
			if side != "" and not world.wide.empty_sides.has(side):
				out[int(id_v)] = {"side": side, "stop": i}
				break
	return out


## How many different cities next door can be reached by public transport.
func sides_reached(world: SimWorld) -> int:
	var sides: Dictionary = {}
	for link_v: Variant in lines_next_door(world).values():
		sides[(link_v as Dictionary)["side"]] = true
	return sides.size()


## Visitors, and people who live here and have business next door, take the lines that go there. Each side draws an equal share of them.
func _ride_next_door(world: SimWorld) -> void:
	var links: Dictionary = lines_next_door(world)
	if links.is_empty():
		return
	var visits: float = float(world.specialisations.amounts.get("tourism", 0.0)) / 30.0 * 2.0
	var travellers: float = (float(world.demand_model.pop_total) * float(cfg.get("next_door_trips_per_person", 0.03)) + visits) / 4.0
	var on_side: Dictionary = {}
	for link_v: Variant in links.values():
		var side: String = str((link_v as Dictionary)["side"])
		on_side[side] = int(on_side.get(side, 0)) + 1
	for id_v: Variant in links:
		var line: Dictionary = lines[id_v] as Dictionary
		var link: Dictionary = links[id_v] as Dictionary
		var others: int = (line["stops"] as Array).size() - 1
		# A line that comes every ten minutes or more often is as good as it gets. Waiting longer or standing puts people off.
		var liked: float = clampf(10.0 / maxf(1.0, float(line["headway"])), 0.1, 1.0) / maxf(1.0, float(line["load"]))
		var dear: float = clampf(1.0 - float(line["fare"]) / float(cfg.get("max_fare", 2.0)), 0.0, 1.0)
		var riding: float = travellers * float(cfg.get("next_door_share", 0.6)) * liked * dear / float(on_side[link["side"]])
		_acc_journeys += riding
		for i: int in range(others + 1):
			if i != int(link["stop"]):
				record(int(id_v), int(link["stop"]), i, riding / float(others))


## Takes the riders gathered in the last traffic step.
func finish_traffic_step(world: SimWorld) -> void:
	_ride_next_door(world)
	total_daily_riders = _acc_journeys # linked trips
	total_daily_transfers = _acc_transfers
	total_daily_boardings = _acc_boardings if _acc_boardings > 0.0 else total_daily_riders
	transfer_rate = total_daily_transfers / maxf(1.0, total_daily_riders)
	_acc_journeys = 0.0
	_acc_transfers = 0.0
	_acc_boardings = 0.0

	transfers_by_line = _acc_transfers_by_line.duplicate(true)
	transfers_by_stop = _acc_transfers_by_stop.duplicate(true)
	transfers_by_mode = _acc_transfers_by_mode.duplicate(true)
	daily_riders_by_mode = _acc_riders_by_mode.duplicate(true)
	daily_boardings_by_mode = _acc_boardings_by_mode.duplicate(true)

	_acc_transfers_by_line.clear()
	_acc_transfers_by_stop.clear()
	_acc_transfers_by_mode.clear()
	_acc_riders_by_mode.clear()
	_acc_boardings_by_mode.clear()

	for line_v: Variant in lines.values():
		var line: Dictionary = line_v as Dictionary
		var id: int = int(line["id"])
		if _acc.has(id):
			line["daily_riders"] = float((_acc[id] as Dictionary)["daily"])
			line["stop_riders"] = (_acc[id] as Dictionary)["stops"]
		else:
			line["daily_riders"] = 0.0
			line["stop_riders"] = []
		var tf_info: Dictionary = transfers_by_line.get(id, {"in": 0.0, "out": 0.0}) as Dictionary
		line["transfers_in"] = float(tf_info.get("in", 0.0))
		line["transfers_out"] = float(tf_info.get("out", 0.0))
		_refresh_line(world, line)
	_acc.clear()


## The planner and service display must use the same funded fleet/headway.
func service_headway(world: SimWorld, line: Dictionary) -> float:
	var vehicles: float = maxf(1.0, float(line["vehicles"]) * world.budget.get_funding("transit"))
	return float(line["round_trip"]) / vehicles


## Change the reported service as soon as the funding command is accepted.
func refresh_funding(world: SimWorld) -> void:
	for line: Dictionary in lines.values():
		_refresh_line(world, line)


## Journey times along the line, how often a vehicle comes, and how full it gets in the rush hour.
func _refresh_line(world: SimWorld, line: Dictionary) -> void:
	var def: Dictionary = get_def(str(line["mode"]))
	var legs: Array = line["legs"] as Array
	var dwell: float = float(def.get("dwell_min", 0.5))
	var cum: Array = [0.0]
	var total: float = 0.0
	for i: int in range(legs.size()):
		total += float(legs[i]) / (1.0 + 0.25 * float(upgrade_level(line, "speed"))) + dwell
		cum.append(total)
	line["cum"] = cum
	line["round_trip"] = maxf(2.0, total * 2.0)
	var headway: float = service_headway(world, line)
	var capacity_per_hour: float = _room_of(line) * 60.0 / maxf(1.0, headway)
	var peak: float = float(line["daily_riders"]) * float(cfg.get("peak_share_of_day", 0.14)) * float(cfg.get("peak_direction_share", 0.65))
	line["load"] = peak / maxf(1.0, capacity_per_hour)
	line["headway"] = headway
	_planner.forget(false)


## The queue for one vehicle at stop `i` in the rush hour, judged by StationCrowd. On a line that is
## over full, the people left behind wait too. A station upgrade makes the platform hold more.
func stop_crowd(line: Dictionary, i: int) -> Dictionary:
	var riders: Array = line.get("stop_riders", []) as Array
	var headway: float = maxf(1.0, float(line.get("headway", 1.0)))
	var per_hour: float = 0.0
	if i >= 0 and i < riders.size():
		per_hour = float(riders[i]) * float(cfg.get("peak_share_of_day", 0.14))
	var queue: int = roundi(per_hour * headway / 60.0 * maxf(1.0, float(line.get("load", 0.0))))
	var platform: int = roundi(StationCrowd.DEFAULT_PLATFORM_CAPACITY * (1.0 + 0.5 * float(upgrade_level(line, "station"))))
	return StationCrowd.evaluate(queue, 60.0 / headway, roundi(_room_of(line)), platform)


## The most crowded stop of a line: its number, tile and figures. Empty when no stop is crowded.
func worst_crowd(line: Dictionary) -> Dictionary:
	var worst: Dictionary = {}
	if bool(line.get("broken", false)):
		return worst
	var stops: Array = line["stops"] as Array
	for i: int in range(stops.size()):
		var crowd: Dictionary = stop_crowd(line, i)
		if not str(crowd["status"]) in ["crowded", "overcrowded"]:
			continue
		if worst.is_empty() or int(crowd["people_waiting"]) > int(worst["people_waiting"]):
			worst = crowd
			worst["stop"] = i
			worst["tile"] = stops[i]
	return worst


# ---------------------------------------------------------------------------------------------------------------- money

func upkeep() -> int:
	var total: float = 0.0
	for line_v: Variant in lines.values():
		var line: Dictionary = line_v as Dictionary
		total += _stop_and_vehicle_upkeep(line)
	for mode_v: Variant in tracks.keys():
		var mode_tracks: Dictionary = tracks[mode_v] as Dictionary
		var paid_tiles: int = mode_tracks.size()
		if str(mode_v) == "train":
			for tile: Vector2i in historic_rail:
				if mode_tracks.has(tile):
					paid_tiles -= 1
		total += float(paid_tiles) * float(get_def(str(mode_v)).get("track_upkeep", 0))
	return roundi(total)


func line_upkeep(line: Dictionary) -> int:
	var mode: String = str(line["mode"])
	var def: Dictionary = get_def(mode)
	var paid_tiles: int = (line["path"] as Array).size()
	if mode == "train":
		for tile: Variant in line["path"] as Array:
			if historic_rail.has(tile):
				paid_tiles -= 1
	return roundi(_stop_and_vehicle_upkeep(line) \
		+ float(maxi(0, paid_tiles)) * float(def.get("track_upkeep", 0)))


## Fares for the month. Costs are charged through the budget's transit department; this returns the income and keeps each line's books.
func step_month(world: SimWorld) -> int:
	var workdays: float = float(cfg.get("workdays_per_month", 22))
	var income: float = 0.0
	var cost: int = 0
	month_income_by_mode.clear()
	month_cost_by_mode.clear()
	month_profit_by_mode.clear()
	month_riders_by_mode.clear()

	for mode: String in MODES:
		month_income_by_mode[mode] = 0
		month_cost_by_mode[mode] = 0
		month_profit_by_mode[mode] = 0
		month_riders_by_mode[mode] = 0

	for line_v: Variant in lines.values():
		var line: Dictionary = line_v as Dictionary
		var mode: String = str(line["mode"])
		var riders: float = float(line["daily_riders"]) * workdays
		line["month_riders"] = roundi(riders)
		var effective_fare: float = float(line["fare"])
		if transfer_discount > 0.0 and float(line.get("transfers_in", 0.0)) > 0.0:
			var total_riders: float = maxf(1.0, float(line["daily_riders"]))
			var transfer_share: float = clampf(float(line.get("transfers_in", 0.0)) / total_riders, 0.0, 1.0)
			effective_fare = float(line["fare"]) * (1.0 - transfer_share * transfer_discount)
		line["income"] = roundi(riders * effective_fare)
		line["cost"] = line_upkeep(line)
		line["profit"] = int(line["income"]) - int(line["cost"])
		income += float(line["income"])
		cost += int(line["cost"])

		month_income_by_mode[mode] = int(month_income_by_mode.get(mode, 0)) + int(line["income"])
		month_cost_by_mode[mode] = int(month_cost_by_mode.get(mode, 0)) + int(line["cost"])
		month_riders_by_mode[mode] = int(month_riders_by_mode.get(mode, 0)) + int(line["month_riders"])
		month_profit_by_mode[mode] = int(month_income_by_mode[mode]) - int(month_cost_by_mode[mode])

		# Buses share the road with everyone else, so their trip times follow the traffic.
		if mode == "bus" and not bool(line.get("broken", false)):
			_retime_bus(world, line)
	last_income = roundi(income)
	last_cost = cost
	farebox_recovery = float(last_income) / maxf(1.0, float(last_cost))
	return last_income


func _retime_bus(world: SimWorld, line: Dictionary) -> void:
	var at: Array = line["stop_idx"] as Array
	var legs: Array = []
	var factor: float = float(get_def("bus").get("road_factor", 1.15))
	for i: int in range(at.size() - 1):
		legs.append(maxf(0.2, world.road_graph.bus_minutes(line["path"] as Array, int(at[i]), int(at[i + 1]), world.traffic.edge_volumes) * factor))
	line["legs"] = legs
	_refresh_line(world, line)


# ---------------------------------------------------------------------------------------------------------------- system queries

## Information about a stop: lines, modes, boardings, alightings, transfers, and interchange status.
func get_stop(tile: Vector2i) -> Dictionary:
	var line_ids: Array[int] = []
	var modes_set: Dictionary = {}
	var boardings: float = 0.0
	var alightings: float = 0.0
	for line_v: Variant in lines.values():
		var line: Dictionary = line_v as Dictionary
		var stops: Array = line["stops"] as Array
		var idx: int = stops.find(tile)
		if idx >= 0:
			var lid: int = int(line["id"])
			line_ids.append(lid)
			var m: String = str(line["mode"])
			modes_set[m] = true
			var stop_riders: Array = line.get("stop_riders", []) as Array
			if idx < stop_riders.size():
				boardings += float(stop_riders[idx])
				alightings += float(stop_riders[idx])
	var modes_arr: Array[String] = []
	for m_k: Variant in modes_set.keys():
		modes_arr.append(str(m_k))
	var tf: float = float(transfers_by_stop.get(tile, 0.0))
	return {
		"tile": tile,
		"line_ids": line_ids,
		"modes": modes_arr,
		"is_interchange": line_ids.size() > 1,
		"is_multimodal": modes_arr.size() > 1,
		"daily_boardings": boardings,
		"daily_alightings": alightings,
		"daily_transfers": tf,
		"total_passengers": boardings + alightings,
	}


## Every stop tile across all lines in the transit network, with its lines, modes and passenger stats.
func all_stops() -> Array[Dictionary]:
	var seen: Dictionary = {}
	var out: Array[Dictionary] = []
	for line_v: Variant in lines.values():
		var line: Dictionary = line_v as Dictionary
		for s_v: Variant in line["stops"] as Array:
			var t: Vector2i = s_v as Vector2i
			if not seen.has(t):
				seen[t] = true
				out.append(get_stop(t))
	return out


## All stops where passengers change between lines or between different modes.
func interchanges() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for st: Dictionary in all_stops():
		if bool(st["is_interchange"]) or float(st["daily_transfers"]) > 0.0:
			out.append(st)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("daily_transfers", 0.0)) > float(b.get("daily_transfers", 0.0)))
	return out


## Clusters of stops of different modes that form an integrated multi-modal transit hub.
func multimodal_hubs(radius_tiles: int = 2) -> Array[Dictionary]:
	var stops: Array[Dictionary] = all_stops()
	var hubs: Array[Dictionary] = []
	var visited: Dictionary = {}
	for i: int in range(stops.size()):
		var st_a: Dictionary = stops[i]
		var t_a: Vector2i = st_a["tile"] as Vector2i
		if visited.has(t_a):
			continue
		var cluster_tiles: Array[Vector2i] = [t_a]
		var cluster_lines: Dictionary = {}
		var cluster_modes: Dictionary = {}
		var total_pass: float = float(st_a["total_passengers"])
		var total_transfers: float = float(st_a["daily_transfers"])
		for lid: int in (st_a["line_ids"] as Array):
			cluster_lines[lid] = true
		for m: String in (st_a["modes"] as Array):
			cluster_modes[m] = true
		for j: int in range(i + 1, stops.size()):
			var st_b: Dictionary = stops[j]
			var t_b: Vector2i = st_b["tile"] as Vector2i
			if visited.has(t_b):
				continue
			var d: float = Vector2(t_a - t_b).length()
			if d <= float(radius_tiles):
				cluster_tiles.append(t_b)
				visited[t_b] = true
				total_pass += float(st_b["total_passengers"])
				total_transfers += float(st_b["daily_transfers"])
				for lid2: int in (st_b["line_ids"] as Array):
					cluster_lines[lid2] = true
				for m2: String in (st_b["modes"] as Array):
					cluster_modes[m2] = true
		if cluster_modes.size() > 1 or cluster_lines.size() > 1:
			var modes_list: Array[String] = []
			for m_k: Variant in cluster_modes.keys():
				modes_list.append(str(m_k))
			var lines_list: Array[int] = []
			for lid_k: Variant in cluster_lines.keys():
				lines_list.append(int(lid_k))
			hubs.append({
				"tiles": cluster_tiles,
				"center": t_a,
				"modes": modes_list,
				"line_ids": lines_list,
				"is_multimodal": cluster_modes.size() > 1,
				"daily_passengers": total_pass,
				"daily_transfers": total_transfers,
			})
	hubs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("daily_transfers", 0.0)) > float(b.get("daily_transfers", 0.0)))
	return hubs


## Full route and performance details for a single line in the network.
func route_summary(line_id: int) -> Dictionary:
	if not lines.has(line_id):
		return {}
	var l: Dictionary = lines[line_id] as Dictionary
	var def: Dictionary = get_def(str(l["mode"]))
	var stops: Array = l["stops"] as Array
	var path: Array = l.get("path", []) as Array
	var ics: Array[Vector2i] = []
	for s_v: Variant in stops:
		var s: Vector2i = s_v as Vector2i
		if stop_at(s).size() > 1:
			ics.append(s)
	return {
		"id": line_id,
		"name": str(l.get("name", "")),
		"mode": str(l.get("mode", "")),
		"mode_name": str(def.get("name", l.get("mode", ""))),
		"stops": stops.duplicate(),
		"stop_count": stops.size(),
		"path": path.duplicate(),
		"length_tiles": path.size(),
		"round_trip_minutes": float(l.get("round_trip", 0.0)),
		"headway_minutes": float(l.get("headway", 0.0)),
		"vehicles": int(l.get("vehicles", 0)),
		"fare": float(l.get("fare", 0.0)),
		"daily_riders": float(l.get("daily_riders", 0.0)),
		"transfers_in": float(l.get("transfers_in", 0.0)),
		"transfers_out": float(l.get("transfers_out", 0.0)),
		"month_riders": int(l.get("month_riders", 0)),
		"month_income": int(l.get("income", 0)),
		"month_cost": int(l.get("cost", 0)),
		"load": float(l.get("load", 0.0)),
		"broken": bool(l.get("broken", false)),
		"interchange_stops": ics,
	}


## A single comprehensive overview of the public transport system as one unified network.
func system_summary() -> Dictionary:
	var stops_list: Array[Dictionary] = all_stops()
	var ic_list: Array[Dictionary] = interchanges()
	var hubs_list: Array[Dictionary] = multimodal_hubs()
	var total_veh: int = 0
	var sorted_lines: Array[Dictionary] = []
	for l_v: Variant in lines.values():
		var l: Dictionary = l_v as Dictionary
		total_veh += int(l.get("vehicles", 0))
		sorted_lines.append(l)
	sorted_lines.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.get("daily_riders", 0.0)) > float(b.get("daily_riders", 0.0)))

	var mode_stats: Dictionary = {}
	for m: String in MODES:
		var m_lines: int = 0
		var m_veh: int = 0
		var m_stops_set: Dictionary = {}
		for l: Dictionary in sorted_lines:
			if str(l["mode"]) == m:
				m_lines += 1
				m_veh += int(l.get("vehicles", 0))
				for st: Variant in (l["stops"] as Array):
					m_stops_set[st] = true
		mode_stats[m] = {
			"lines": m_lines,
			"stops": m_stops_set.size(),
			"vehicles": m_veh,
			"daily_riders": float(daily_riders_by_mode.get(m, 0.0)),
			"daily_boardings": float(daily_boardings_by_mode.get(m, 0.0)),
			"month_income": int(month_income_by_mode.get(m, 0)),
			"month_cost": int(month_cost_by_mode.get(m, 0)),
			"month_profit": int(month_profit_by_mode.get(m, 0)),
			"fare": ticket_price(m),
		}

	return {
		"total_lines": lines.size(),
		"total_stops": stops_list.size(),
		"total_interchanges": ic_list.size(),
		"total_multimodal_hubs": hubs_list.size(),
		"total_vehicles": total_veh,
		"daily_riders": total_daily_riders,
		"daily_boardings": total_daily_boardings,
		"daily_transfers": total_daily_transfers,
		"transfer_rate": transfer_rate,
		"transfer_discount": transfer_discount,
		"month_income": last_income,
		"month_cost": last_cost,
		"month_profit": last_income - last_cost,
		"farebox_recovery": farebox_recovery,
		"modes": mode_stats,
		"transfers_by_mode": transfers_by_mode.duplicate(),
		"interchanges": ic_list.slice(0, 10),
		"multimodal_hubs": hubs_list.slice(0, 10),
		"busiest_lines": sorted_lines.slice(0, 5),
		"busiest_stops": stops_list.slice(0, 5),
	}
