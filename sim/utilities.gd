class_name UtilitiesSystem
extends RefCounted
## Power and water network flood-fill connectivity and distance-ordered capacity allocation (§9).

const DEFAULT_PATH: String = "res://data/utilities.json"
## A plant or tower this many tiles or fewer from a road connects to it by itself.
const HOOKUP_TILES: int = 3

var width: int
var height: int
var defs: Dictionary = {}
var power_lines: GridLayer
var water_pipes: GridLayer
var power_layer: GridLayer
var water_layer: GridLayer
var utility_buildings: Dictionary = {} # int uid -> Dictionary
var tile_to_utility: PackedInt32Array = PackedInt32Array()
var _next_uid: int = 1
## source kind -> steps from the nearest source for every tile; rebuilt by recompute.
var _reach: Dictionary = {}
var _bfs_queue: PackedInt32Array = PackedInt32Array()
var dirty: bool = false
var _pending_water: bool = false
## Sharing out in a running city takes the four parts of one day: which source, how far it is, and who comes first.
var _share_kind: String = ""
var _share_ids: Array = []
var _share_order: PackedInt64Array = PackedInt64Array()


func _init(p_width: int = 256, p_height: int = 256, path: String = DEFAULT_PATH) -> void:
	width = maxi(1, p_width)
	height = maxi(1, p_height)
	var total: int = width * height
	power_lines = GridLayer.new(width, height, GridLayer.DataType.BYTE, 0.0)
	water_pipes = GridLayer.new(width, height, GridLayer.DataType.BYTE, 0.0)
	power_layer = GridLayer.new(width, height, GridLayer.DataType.BYTE, 0.0)
	water_layer = GridLayer.new(width, height, GridLayer.DataType.BYTE, 0.0)
	tile_to_utility.resize(total)
	tile_to_utility.fill(-1)
	_bfs_queue.resize(total)
	_load_defs(path)


func _load_defs(path: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Failed to open utilities data: %s" % path)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		if path == DEFAULT_PATH:
			parsed = ModelDefs.merge(parsed as Dictionary, "utilities")
		defs = ModLoader.changed("utilities", parsed) as Dictionary


func has_def(def_id: String) -> bool:
	return defs.has(def_id)


func get_def(def_id: String) -> Dictionary:
	return defs.get(def_id, {}) as Dictionary


func place_utility(tile: Vector2i, def_id: String, world: SimWorld) -> int:
	if not defs.has(def_id):
		return -1
	var def: Dictionary = get_def(def_id)
	var kind: String = str(def.get("kind", ""))
	var cost: int = int(def.get("cost", 0))
	if world.funds < cost:
		return -1
	if tile.x < 0 or tile.x >= width or tile.y < 0 or tile.y >= height:
		return -1

	if kind == "power_line":
		if world.terrain.is_water_tile(tile.x, tile.y) or int(power_lines.get_value(tile.x, tile.y)) == 1:
			return -1
		power_lines.set_value(tile.x, tile.y, 1.0)
		return cost

	if kind == "water_pipe":
		if int(water_pipes.get_value(tile.x, tile.y)) == 1:
			return -1
		water_pipes.set_value(tile.x, tile.y, 1.0)
		return cost

	var sz_arr: Array = def.get("size", [1, 1]) as Array
	var sz: Vector2i = Vector2i(int(sz_arr[0]), int(sz_arr[1]))
	if tile.x + sz.x > width or tile.y + sz.y > height:
		return -1

	var near_water: bool = false
	for y: int in range(tile.y, tile.y + sz.y):
		for x: int in range(tile.x, tile.x + sz.x):
			if world.terrain.is_water_tile(x, y) or world.road_graph.has_road(Vector2i(x, y)):
				return -1
			if world.tile_to_building[y * width + x] >= 0 or tile_to_utility[y * width + x] >= 0 or world.services.tile_to_service[y * width + x] >= 0:
				return -1
			for dy: int in range(-2, 3):
				for dx: int in range(-2, 3):
					if world.terrain.is_water_tile(x + dx, y + dy):
						near_water = true

	if bool(def.get("requires_water", false)) and not near_water:
		return -1
	if kind == "extractor" and not world.deposits.can_extract(def, tile, sz):
		return -1

	var uid: int = _next_uid
	_next_uid += 1
	utility_buildings[uid] = {
		"id": uid,
		"def_id": def_id,
		"name": str(def.get("name", def_id)),
		"kind": kind,
		"origin": tile,
		"size": sz,
		"capacity": int(def.get("capacity", 0)),
		"upkeep": int(def.get("upkeep", 0)),
		"pollution": float(def.get("pollution", 0.0)),
		"built_month": world.month_count,
	}
	# Buildings (not lines/pipes) start as a construction site with a phase
	# schedule so the player sees a building sequence instead of appearing
	# instantly. Fault 6: wind turbine and plants build over months.
	if kind != "power_line" and kind != "water_pipe" and not MegaProjects.instant_build:
		var schedule: Dictionary = CraneAndScaffold.compute_site_schedule(
			uid, 0.0, float(def.get("height_m", 10.0)), int(sz.x) * int(sz.y), "service", 2, uid)
		utility_buildings[uid]["schedule"] = schedule
		utility_buildings[uid]["unfinished"] = true
		utility_buildings[uid]["construction_months_left"] = int(maxi(1, schedule.get("total_months", 1)))
	for y: int in range(tile.y, tile.y + sz.y):
		for x: int in range(tile.x, tile.x + sz.x):
			tile_to_utility[y * width + x] = uid
			if int(world.zone_layer.get_value(x, y)) != Zones.Type.NONE:
				world.zone_layer.set_value(x, y, float(Zones.Type.NONE))
	return cost


func remove_rect(rect: Rect2i) -> bool:
	var clipped: Rect2i = rect.intersection(Rect2i(0, 0, width, height))
	if not clipped.has_area():
		return false
	var changed: bool = false
	for y: int in range(clipped.position.y, clipped.end.y):
		for x: int in range(clipped.position.x, clipped.end.x):
			if int(power_lines.get_value(x, y)) != 0:
				power_lines.set_value(x, y, 0.0)
				changed = true
			if int(water_pipes.get_value(x, y)) != 0:
				water_pipes.set_value(x, y, 0.0)
				changed = true
			var uid: int = tile_to_utility[y * width + x]
			if uid >= 0:
				if not Extensions.remove_at(utility_buildings[uid] as Dictionary, Vector2i(x, y), tile_to_utility, width):
					_erase_utility(uid)
				changed = true
	return changed


## City-wide supply and use, for warnings and the status panel: {"supply": int, "use": int}.
func get_balance(world: SimWorld, source_kind: String) -> Dictionary:
	var supply: int = _city_supply(world, source_kind)
	var use: int = 0
	var use_key: String = "power_use" if source_kind == "power_plant" else "water_use"
	for b_v: Variant in world.buildings.values():
		use += int((b_v as Dictionary).get(use_key, 0))
	use = ceili(float(use) * world.policies.factor("power" if source_kind == "power_plant" else "water"))
	# Seasonal demand swing: cold places heat in winter, hot places cool in summer, water rises in heat.
	# Small towns are exempt: they never feel the swing.
	var seasons: Dictionary = world.tuning.get("seasons", {}) as Dictionary
	if int(world.demand_model.pop_total) >= int(seasons.get("small_town_population", 400)):
		var kind: String = "power" if source_kind == "power_plant" else "water"
		var mult: float = world.wide.weather.demand_multiplier(world.month_count, kind)
		use = ceili(float(use) * mult)
	use += MegaEffects.grid_load(world, source_kind) # mega projects draw power and water like buildings
	if source_kind == "power_plant":
		use += world.research.power_needed(world.research.current_branch)
	return {"supply": supply, "use": use}


## Base building use of one kind, with policy factor but no seasonal swing.
func _base_use(world: SimWorld, kind: String) -> int:
	var use: int = 0
	var use_key: String = "power_use" if kind == "power_plant" else "water_use"
	for b_v: Variant in world.buildings.values():
		use += int((b_v as Dictionary).get(use_key, 0))
	return ceili(float(use) * world.policies.factor("power" if kind == "power_plant" else "water"))


## A plain warning two months ahead when climate-driven demand will outstrip supply, or "".
## Small towns are exempt and never get the warning.
func season_demand_warning(world: SimWorld) -> String:
	var seasons: Dictionary = world.tuning.get("seasons", {}) as Dictionary
	var ahead: int = int(seasons.get("warn_months_ahead", 2))
	if int(world.demand_model.pop_total) < int(seasons.get("small_town_population", 400)):
		return ""
	for kind: String in ["power_plant", "water_source"]:
		var label: String = "power" if kind == "power_plant" else "water"
		var balance: Dictionary = get_balance(world, kind)
		var supply: int = int(balance["supply"])
		if supply <= 0:
			continue
		var base_use: int = _base_use(world, kind)
		if base_use <= 0:
			continue
		var mult: float = world.wide.weather.demand_multiplier(world.month_count + ahead, label)
		var proj: int = ceili(float(base_use) * mult)
		if proj > supply:
			return "Shortage of %s coming: build more %s plants." % [label, label]
	return ""


## Construction and disaster damage stop operations independently of age.
static func is_operational(u: Dictionary) -> bool:
	return not u.has("unfinished") and not bool(u.get("broken", false))


## What one plant makes now. Old plants wear out, and money below the full budget means less maintenance.
func plant_output(u: Dictionary, world: SimWorld) -> int:
	if not is_operational(u):
		return 0
	var department: String = "power" if str(u["kind"]) == "power_plant" else "water"
	var level: float = world.budget.get_funding(department)
	var share: float = lerpf(1.0, 1.08, (level - 1.0) / 0.2) if level >= 1.0 else lerpf(0.6, 1.0, (level - 0.5) / 0.5)
	var technology: float = world.research.capacity_factor("water") if department == "water" else 1.0
	return roundi(float(int(u["capacity"])) * share * wear(u, world.month_count) * weather_share(u, world) * technology * ServicesSystem.strength(u))


## New weather: share the power out again, but only if the weather can decide who gets some. With enough power nobody notices,
## and sharing it out would only keep the traffic waiting.
func weather_changed(world: SimWorld) -> void:
	var from_weather: int = 0
	for u_v: Variant in utility_buildings.values():
		if get_def(str((u_v as Dictionary)["def_id"])).has("weather"):
			from_weather += plant_output(u_v as Dictionary, world)
	if from_weather == 0:
		return
	var balance: Dictionary = get_balance(world, "power_plant")
	if int(balance["supply"]) - from_weather / 2 < int(balance["use"]):
		dirty = true


## Supply that new buildings may still use, even in the worst weather: what -> units. Growth takes from it while it builds.
var growth_room: Dictionary = {"power": 0, "water": 0}
## What new buildings had to wait for this month ("power", "water", "clean_air").
var growth_waits: Array[String] = []


func measure_growth_room(world: SimWorld) -> void:
	for what: String in ["power", "water"]:
		var kind: String = "power_plant" if what == "power" else "water_source"
		var balance: Dictionary = get_balance(world, kind)
		var room: int = int(balance["supply"]) - int(balance["use"])
		if what == "power" and not _is_unlimited(world, kind):
			for u_v: Variant in utility_buildings.values():
				var share: float = weather_share(u_v as Dictionary, world)
				var worst: float = 1.0 - (1.0 - WeatherSystem.WORST_FOR_POWER) * pow(0.5, Extensions.count(u_v as Dictionary, "battery"))
				if get_def(str((u_v as Dictionary)["def_id"])).has("weather") and share > worst:
					room -= roundi(float(plant_output(u_v as Dictionary, world)) * (1.0 - worst / share))
		growth_room[what] = room


## Solar plants make less in rain and turbines less in calm air. Each Battery Hall on the plant takes away half of what is missing.
func weather_share(u: Dictionary, world: SimWorld) -> float:
	var factor: float = 1.0
	match str(get_def(str(u["def_id"])).get("weather", "")):
		"sun":
			factor = world.wide.weather.solar_factor()
		"wind":
			factor = world.wide.weather.wind_factor()
	if factor >= 1.0:
		return factor
	return 1.0 - (1.0 - factor) * pow(0.5, Extensions.count(u, "battery"))


## 1.0 until the end of its life, then falling to 0.5 over ten years.
func wear(u: Dictionary, month: int) -> float:
	if bool(u.get("broken", false)):
		return 0.0 # hit by a disaster, waiting for the repair crew
	var life: int = int(get_def(str(u["def_id"])).get("life_years", 0)) * 12
	if life <= 0:
		return 1.0
	var over: float = float(month - int(u.get("built_month", 0)) - life)
	return clampf(1.0 - over / 240.0, 0.5, 1.0)


## Plants that lost at least a tenth of their power to old age.
func count_worn_out(month: int) -> int:
	var n: int = 0
	for u_v: Variant in utility_buildings.values():
		n += 1 if is_operational(u_v as Dictionary) and wear(u_v as Dictionary, month) < 0.9 else 0
	return n


func _is_unlimited(world: SimWorld, source_kind: String) -> bool:
	return world.cheats.unlimited_power if source_kind == "power_plant" else world.cheats.unlimited_water


func _city_supply(world: SimWorld, source_kind: String) -> int:
	if _is_unlimited(world, source_kind):
		return 1_000_000_000
	var supply: int = 0
	for u_v: Variant in utility_buildings.values():
		if str((u_v as Dictionary)["kind"]) == source_kind:
			supply += plant_output(u_v as Dictionary, world)
	var what: String = "power" if source_kind == "power_plant" else "water"
	return maxi(0, supply + world.neighbours.units("buy_" + what) - world.neighbours.units("sell_" + what) - NeighbourSystem.exports(world, what))


func upkeep_for(department: String) -> int:
	var total: int = 0
	for u_v: Variant in utility_buildings.values():
		var u: Dictionary = u_v as Dictionary
		if not is_operational(u) or str(u["kind"]) in ["extractor", "processor"]:
			continue # resource facilities pay their own way through the resource books
		var is_power: bool = str(u["kind"]) == "power_plant"
		if is_power == (department == "power"):
			total += int(u.get("upkeep", 0))
	return total


func sum_field(field: String) -> float:
	var total: float = 0.0
	for u_v: Variant in utility_buildings.values():
		var u: Dictionary = u_v as Dictionary
		if not is_operational(u):
			continue
		var given: float = float(get_def(str(u["def_id"])).get(field, 0.0)) + Extensions.extra(u, field)
		total += given * (ServicesSystem.strength(u) if ServicesSystem.STAFFED_FIELDS.has(field) else 1.0)
	return total


## Like sum_flag, but a building short of staff counts for less.
func staffed_flag(field: String) -> float:
	var total: float = 0.0
	for u_v: Variant in utility_buildings.values():
		var u: Dictionary = u_v as Dictionary
		if not is_operational(u):
			continue
		total += ServicesSystem.strength(u) if bool(get_def(str(u["def_id"])).get(field, false)) else 0.0
	return total


func sum_flag(field: String) -> float:
	var total: float = 0.0
	for u_v: Variant in utility_buildings.values():
		var u: Dictionary = u_v as Dictionary
		if is_operational(u) and bool(get_def(str(u["def_id"])).get(field, false)):
			total += 1.0
	return total


func total_upkeep() -> int:
	var total: int = 0
	for u_v: Variant in utility_buildings.values():
		var u: Dictionary = u_v as Dictionary
		if is_operational(u):
			total += int(u.get("upkeep", 0))
	return total


func get_next_id() -> int:
	return _next_uid


func set_next_id(val: int) -> void:
	_next_uid = val


## Works out from scratch what is connected and who gets supplied.
func recompute(world: SimWorld) -> void:
	dirty = false
	_pending_water = false
	_share_kind = ""
	_reach.clear()
	_solve_network(world, "power_plant")
	_solve_network(world, "water_source")


## Power is done and water comes next.
func is_halfway() -> bool:
	return _pending_water


## Shares out power one day and water the next. What is connected only changes when the player builds, and that calls recompute.
## Returns true when a day's sharing has started; step_share does its other parts.
func begin_share_if_dirty(world: SimWorld) -> bool:
	if not _pending_water and not dirty:
		return false
	_share_kind = "water_source" if _pending_water else "power_plant"
	if not _pending_water:
		dirty = false
	_find_reach_once(world, _share_kind)
	_share_ids = world.buildings.keys()
	_share_order.clear()
	_share_part(world, 0)
	return true


func is_sharing() -> bool:
	return not _share_kind.is_empty()


## Parts 1 and 2 go past the buildings, the last part decides who is supplied.
func step_share(world: SimWorld, part: int) -> void:
	if part < 3:
		_share_part(world, part)
		return
	var kind: String = _share_kind
	_share_kind = ""
	_share_ids = []
	_supply_in_order(world, kind, _share_order)
	_pending_water = kind == "power_plant"
	if not _pending_water:
		world.utilities_changed.emit()


func _share_part(world: SimWorld, part: int) -> void:
	var n: int = _share_ids.size()
	_order_buildings(world, _share_kind, _share_ids, n * part / 3, n * (part + 1) / 3, _share_order)


func _solve_network(world: SimWorld, source_kind: String) -> void:
	_find_reach_once(world, source_kind)
	var order: PackedInt64Array = PackedInt64Array()
	var ids: Array = world.buildings.keys()
	_order_buildings(world, source_kind, ids, 0, ids.size(), order)
	_supply_in_order(world, source_kind, order)


func _find_reach_once(world: SimWorld, source_kind: String) -> void:
	if not _reach.has(source_kind):
		_reach[source_kind] = _find_reach(world, source_kind, power_lines if source_kind == "power_plant" else water_pipes)


## Fills in the map of supplied tiles and gives every building its share.
func _supply_in_order(world: SimWorld, source_kind: String, order: PackedInt64Array) -> void:
	var is_power: bool = source_kind == "power_plant"
	var out_layer: GridLayer = power_layer if is_power else water_layer
	var dist: PackedInt32Array = _reach[source_kind] as PackedInt32Array
	if dist.is_empty():
		out_layer.fill(0.0)
		return
	var out_b: PackedByteArray = out_layer.raw_bytes()
	for i: int in range(dist.size()):
		out_b[i] = 1 if dist[i] >= 0 else 0
	_share_out(world, order, out_layer, "has_power" if is_power else "has_water", "power_use" if is_power else "water_use",
		maxi(0, floori(float(_city_supply(world, source_kind)) / world.policies.factor("power" if is_power else "water")) - MegaEffects.grid_load(world, source_kind)))


## Steps along the network from the nearest source for every tile, -1 where nothing arrives. Empty without any source.
func _find_reach(world: SimWorld, source_kind: String, conduit: GridLayer) -> PackedInt32Array:
	var dist: PackedInt32Array = PackedInt32Array()
	var sources: Array[Dictionary] = []
	for u_v: Variant in utility_buildings.values():
		var u: Dictionary = u_v as Dictionary
		if str(u["kind"]) == source_kind and is_operational(u):
			sources.append(u)
	# Bought power and water arrives along the road at the map edge.
	var gates: PackedInt32Array = PackedInt32Array()
	if _is_unlimited(world, source_kind):
		dist.resize(width * height)
		dist.fill(0)
		return dist # the cheat needs no plant, no line and no pipe
	if world.neighbours.count("buy_power" if source_kind == "power_plant" else "buy_water") > 0:
		gates = world.neighbours.gate_tiles(world)
	if sources.is_empty() and gates.is_empty():
		return dist

	dist.resize(width * height)
	dist.fill(-1)
	var queue: PackedInt32Array = _bfs_queue
	var cond_b: PackedByteArray = conduit.raw_bytes()
	var zone_b: PackedByteArray = world.zone_layer.raw_bytes()
	var road_b: PackedByteArray = world.road_graph.tile_layer.raw_bytes()
	# A pedestrian street carries power and water like a road (see WalkPaths).
	var street_b: PackedByteArray = world.lot_subdivider.street_front
	var tb: PackedInt32Array = world.tile_to_building
	var tu: PackedInt32Array = tile_to_utility
	var tail: int = 0
	for u: Dictionary in sources:
		var origin: Vector2i = u["origin"] as Vector2i
		var sz: Vector2i = u["size"] as Vector2i
		for y: int in range(origin.y, origin.y + sz.y):
			for x: int in range(origin.x, origin.x + sz.x):
				gates.append(y * width + x)
		var near: Rect2i = Rect2i(origin, sz).grow(HOOKUP_TILES).intersection(Rect2i(0, 0, width, height))
		for y: int in range(near.position.y, near.end.y):
			for x: int in range(near.position.x, near.end.x):
				if road_b[y * width + x] != 0:
					gates.append(y * width + x)
	for idx: int in gates:
		if dist[idx] < 0:
			dist[idx] = 0
			queue[tail] = idx
			tail += 1

	var head: int = 0
	var w: int = width
	var w_max: int = width - 1
	var last_row: int = width * (height - 1)
	while head < tail:
		var idx: int = queue[head]
		head += 1
		var nd: int = dist[idx] + 1
		var cx: int = idx % w
		if cx < w_max:
			var n: int = idx + 1
			if dist[n] < 0 and (road_b[n] != 0 or street_b[n] != 0 or zone_b[n] != 0 or cond_b[n] == 1 or tb[n] >= 0 or tu[n] >= 0):
				dist[n] = nd
				queue[tail] = n
				tail += 1
		if cx > 0:
			var n: int = idx - 1
			if dist[n] < 0 and (road_b[n] != 0 or street_b[n] != 0 or zone_b[n] != 0 or cond_b[n] == 1 or tb[n] >= 0 or tu[n] >= 0):
				dist[n] = nd
				queue[tail] = n
				tail += 1
		if idx < last_row:
			var n: int = idx + w
			if dist[n] < 0 and (road_b[n] != 0 or street_b[n] != 0 or zone_b[n] != 0 or cond_b[n] == 1 or tb[n] >= 0 or tu[n] >= 0):
				dist[n] = nd
				queue[tail] = n
				tail += 1
		if idx >= w:
			var n: int = idx - w
			if dist[n] < 0 and (road_b[n] != 0 or street_b[n] != 0 or zone_b[n] != 0 or cond_b[n] == 1 or tb[n] >= 0 or tu[n] >= 0):
				dist[n] = nd
				queue[tail] = n
				tail += 1
	return dist


## Notes how far each building from first to last is from a source. Those that nothing reaches go without at once.
func _order_buildings(world: SimWorld, source_kind: String, ids: Array, first: int, last: int, order: PackedInt64Array) -> void:
	var dist: PackedInt32Array = _reach[source_kind] as PackedInt32Array
	var flag: String = "has_power" if source_kind == "power_plant" else "has_water"
	for i: int in range(first, last):
		var bid: int = int(ids[i])
		var b: Dictionary = world.buildings[bid] as Dictionary
		var d: int = -1 if dist.is_empty() else _building_min_dist(b, dist)
		if d >= 0:
			order.append((d << 32) | bid)
		else:
			b[flag] = false


## The closest buildings are supplied first until the supply runs out; ties go to the oldest building.
func _share_out(world: SimWorld, order: PackedInt64Array, out_layer: GridLayer, flag: String, use_key: String, supply: int) -> void:
	order.sort()
	var remaining: int = supply
	for key: int in order:
		var b: Dictionary = world.buildings[key & 0xFFFFFFFF] as Dictionary
		var need: int = maxi(0, int(b.get(use_key, 1)))
		var served: bool = remaining >= need
		if served:
			remaining -= need
		b[flag] = served
		if not served:
			var origin: Vector2i = b["origin"] as Vector2i
			var sz: Vector2i = b["size"] as Vector2i
			for y: int in range(origin.y, origin.y + sz.y):
				for x: int in range(origin.x, origin.x + sz.x):
					out_layer.set_value(x, y, 0.0)


func _building_min_dist(b: Dictionary, dist: PackedInt32Array) -> int:
	var origin: Vector2i = b["origin"] as Vector2i
	var sz: Vector2i = b["size"] as Vector2i
	var best: int = -1
	for y: int in range(origin.y, origin.y + sz.y):
		for x: int in range(origin.x, origin.x + sz.x):
			var d: int = dist[y * width + x]
			if d >= 0 and (best < 0 or d < best):
				best = d
	return best


func _erase_utility(uid: int) -> void:
	if not utility_buildings.has(uid):
		return
	var u: Dictionary = utility_buildings[uid] as Dictionary
	var origin: Vector2i = u["origin"] as Vector2i
	var sz: Vector2i = u["size"] as Vector2i
	for y: int in range(origin.y, origin.y + sz.y):
		for x: int in range(origin.x, origin.x + sz.x):
			if tile_to_utility[y * width + x] == uid:
				tile_to_utility[y * width + x] = -1
	Extensions.release_tiles(u, tile_to_utility, width)
	utility_buildings.erase(uid)
