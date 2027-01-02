class_name DisasterSystem
extends RefCounted
## P6-4 Disasters: fire, tornado, earthquake, flood and meteor. Optional (can be turned off, or set rare/normal/often), each with
## a warning, an emergency response that depends on fire and health coverage, relief money, and rebuilding by the normal growth.
## Uses its own number sequence so the rest of the city is unaffected, and it calls FireSystem.ignite for flames.

signal disaster_warning(kind: String, days: int, text: String)
signal disaster_started(kind: String, tile: Vector2i)
signal disaster_ended(kind: String, report: Dictionary)

const KINDS: Array[String] = [
	"fire", "forest_fire", "tornado", "earthquake", "flood", "meteor",
	"volcano", "lightning_storm", "hurricane", "tsunami", "blizzard", "drought", "landslide", "sinkhole"
]
const KIND_NAMES: Dictionary = {
	"fire": "Big fire", "forest_fire": "Forest fire", "tornado": "Tornado", "earthquake": "Earthquake", "flood": "Flood", "meteor": "Meteor strike",
	"volcano": "Volcanic eruption", "lightning_storm": "Lightning storm", "hurricane": "Hurricane", "tsunami": "Tsunami",
	"blizzard": "Blizzard", "drought": "Drought", "landslide": "Landslide", "sinkhole": "Sinkhole"
}
const WARNING_DAYS: Dictionary = {
	"fire": 0, "forest_fire": 1, "tornado": 3, "earthquake": 1, "flood": 3, "meteor": 2,
	"volcano": 4, "lightning_storm": 1, "hurricane": 4, "tsunami": 2, "blizzard": 3, "drought": 5, "landslide": 1, "sinkhole": 0
}
## Chance per month of one disaster, by frequency setting.
const FREQUENCY_CHANCE: Array[float] = [0.0, 0.03, 0.07, 0.16]
const FREQUENCY_NAMES: Array[String] = ["Off", "Rare", "Sometimes", "Often"]
const RUBBLE_DAYS: int = 24

var frequency: int = 0
var enabled: bool:
	get:
		return frequency > 0
	set(value):
		frequency = maxi(frequency, 1) if value else 0
var min_population: int = 250
var events: Array[Dictionary] = []
var history: Array[Dictionary] = []
var rubble: Dictionary = {} # Vector2i -> days left
var flood_level: float = 0.0
var flood_tiles: PackedInt32Array = PackedInt32Array()
var relief_received: int = 0
var repairs: RepairCrews = RepairCrews.new()
var _broken_roads: Array[Vector2i] = []
var _roll_state: int = 1


func setup(seed_value: int) -> void:
	_roll_state = (absi(hash(seed_value + 40507)) % 2147483646) + 1


func _roll() -> float:
	_roll_state = (_roll_state * 48271) % 2147483647
	return float(_roll_state) / 2147483647.0


func _pick(n: int) -> int:
	return mini(n - 1, int(_roll() * float(n)))


func active_event() -> Dictionary:
	return events[0] if not events.is_empty() else {}


func is_flooded(world: SimWorld, tx: int, ty: int) -> bool:
	return flood_tiles.size() == world.width * world.height and flood_tiles[ty * world.width + tx] != 0


## Called once a month. May schedule a disaster.
func step_month(world: SimWorld) -> void:
	if not enabled or frequency <= 0 or not events.is_empty():
		return
	if world.demand_model.pop_total < min_population:
		return
	if _roll() >= FREQUENCY_CHANCE[clampi(frequency, 0, 3)]:
		return
	var weights: Array = [2, 2, 2, 2, 2, 1, 1, 2, 2, 1, 2, 2, 1, 1]
	var total: int = 0
	for w_v: Variant in weights:
		total += int(w_v)
	var r: int = _pick(total)
	for i: int in range(KINDS.size()):
		r -= int(weights[i])
		if r < 0:
			schedule(world, KINDS[i])
			return


## Starts a disaster: warning first, then it happens. `tile` is where it strikes; (-1,-1) picks a place in the city.
## `strength` scales intensity and duration (default -1.0 picks a natural variation).
func schedule(world: SimWorld, kind: String, tile: Vector2i = Vector2i(-1, -1), strength: float = -1.0) -> bool:
	if not KINDS.has(kind) or world.buildings.is_empty():
		return false
	var str_val: float = (1.0 + _roll() * 0.5) if strength <= 0.0 else clampf(strength, 0.2, 5.0)
	var target: Vector2i = tile if world.terrain.in_tile_bounds(tile.x, tile.y) else _pick_target_for(world, kind)
	var days: int = int(WARNING_DAYS.get(kind, 0))
	var ev: Dictionary = {
		"kind": kind, "phase": "warning" if days > 0 else "active", "warn_days": days, "age": 0, "target": target,
		"lost": 0, "damaged": 0, "cost": 0, "roads": 0, "public": 0, "pos": Vector2(target), "dir": Vector2.RIGHT,
		"left": 0, "magnitude": 0.0, "strength": str_val
	}
	match kind:
		"tornado":
			var ang: float = _roll() * TAU
			ev["dir"] = Vector2(cos(ang), sin(ang))
			ev["pos"] = Vector2(target) - (ev["dir"] as Vector2) * (20.0 + str_val * 8.0)
			ev["left"] = maxi(20, roundi(56.0 * str_val))
		"earthquake":
			ev["magnitude"] = clampf(4.5 + _roll() * 2.5 + (str_val - 1.0) * 1.5, 4.0, 9.5)
		"flood":
			ev["left"] = maxi(5, roundi(8.0 * str_val))
		"meteor":
			ev["left"] = 1
		"forest_fire":
			ev["left"] = maxi(3, roundi(6.0 * str_val))
		"volcano":
			ev["left"] = maxi(4, roundi(7.0 * str_val))
		"lightning_storm":
			ev["left"] = maxi(3, roundi(5.0 * str_val))
		"hurricane":
			var ang_h: float = _roll() * TAU
			ev["dir"] = Vector2(cos(ang_h), sin(ang_h))
			ev["pos"] = Vector2(target) - (ev["dir"] as Vector2) * 15.0
			ev["left"] = maxi(4, roundi(6.0 * str_val))
		"tsunami":
			ev["left"] = maxi(4, roundi(6.0 * str_val))
		"blizzard":
			ev["left"] = maxi(5, roundi(8.0 * str_val))
		"drought":
			ev["left"] = maxi(15, roundi(30.0 * str_val))
		"landslide":
			ev["left"] = 2
		"sinkhole":
			ev["left"] = 1
	events.append(ev)
	if days > 0:
		disaster_warning.emit(kind, days, warning_text(kind, days))
	else:
		_begin(world, ev)
	return true


func warning_text(kind: String, days: int) -> String:
	match kind:
		"tornado":
			return "Tornado warning! A twister will reach the city in %d days. Fire stations and hospitals should be ready." % days
		"earthquake":
			return "Tremors are shaking the ground. A strong earthquake may follow within %d day(s)." % days
		"flood":
			return "Flood warning! Heavy water is coming, low land near the water will be under water in %d days." % days
		"meteor":
			return "A meteor has been seen heading for the city. Impact in %d days." % days
		"forest_fire":
			return "Dry winds and heat wave! High risk of forest fires reaching the city in %d day(s)." % days
		"volcano":
			return "Volcanic activity detected! Smoke and tremor warnings from the hills. Eruption expected in %d days." % days
		"lightning_storm":
			return "Severe thunderheads gathering. Severe lightning storm approaching within %d day(s)." % days
		"hurricane":
			return "Severe hurricane warning! Gale winds and tidal surges hitting our shores in %d days." % days
		"tsunami":
			return "Offshore sea quake! A dangerous tsunami wave is speeding toward our coast in %d day(s)." % days
		"blizzard":
			return "Severe polar freeze incoming. Freezing blizzards and ice will coat the city in %d days." % days
		"drought":
			return "Critical dry spell! Water reserves dropping rapidly across the region over the next %d days." % days
		"landslide":
			return "Unstable slope warnings! Mud and earth movement expected along hillsides within %d day(s)." % days
		"sinkhole":
			return "Sudden ground subsidence warning! Risk of sinkholes opening beneath the streets."
		_:
			return "Big fire!"


func _pick_target_for(world: SimWorld, kind: String) -> Vector2i:
	match kind:
		"volcano":
			var best_tile: Vector2i = Vector2i(world.width / 2, world.height / 2)
			var max_h: float = -999.0
			for y: int in range(0, world.height, 4):
				for x: int in range(0, world.width, 4):
					var h: float = world.terrain.get_tile_height(x, y)
					if h > max_h and not world.terrain.is_water_tile(x, y):
						max_h = h
						best_tile = Vector2i(x, y)
			return best_tile
		"landslide":
			var best_slope_tile: Vector2i = Vector2i(-1, -1)
			var max_diff: float = 0.0
			for y: int in range(2, world.height - 2, 3):
				for x: int in range(2, world.width - 2, 3):
					if world.terrain.is_water_tile(x, y):
						continue
					var h0: float = world.terrain.get_tile_height(x, y)
					var diff: float = absf(h0 - world.terrain.get_tile_height(x + 1, y)) + absf(h0 - world.terrain.get_tile_height(x, y + 1))
					if diff > max_diff:
						max_diff = diff
						best_slope_tile = Vector2i(x, y)
			if best_slope_tile.x >= 0:
				return best_slope_tile
			return _city_spot(world)
		"tsunami", "flood":
			for y: int in range(world.height):
				for x: int in range(world.width):
					if world.terrain.is_water_tile(x, y):
						for off: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
							var n: Vector2i = Vector2i(x, y) + off
							if world.terrain.in_tile_bounds(n.x, n.y) and not world.terrain.is_water_tile(n.x, n.y):
								if _roll() < 0.2:
									return n
			return _city_spot(world)
		"forest_fire":
			return _city_spot(world)
		_:
			return _city_spot(world)


## Where something big happens: a random building's spot, so the player sees consequences.
func _city_spot(world: SimWorld) -> Vector2i:
	var ids: Array = world.buildings.keys()
	var bid: int = int(ids[_pick(ids.size())])
	var o: Vector2i = (world.buildings[bid] as Dictionary)["origin"] as Vector2i
	return o


func step_day(world: SimWorld) -> void:
	_age_rubble()
	repairs.step_day(world)
	if events.is_empty():
		return
	var ev: Dictionary = events[0]
	ev["age"] = int(ev["age"]) + 1
	if str(ev["phase"]) == "warning":
		ev["warn_days"] = int(ev["warn_days"]) - 1
		if int(ev["warn_days"]) <= 0:
			_begin(world, ev)
		return
	var kind: String = str(ev["kind"])
	match kind:
		"tornado":
			_step_tornado(world, ev)
		"flood":
			_step_flood(world, ev)
		"forest_fire":
			_step_forest_fire(world, ev)
		"volcano":
			_step_volcano(world, ev)
		"lightning_storm":
			_step_lightning_storm(world, ev)
		"hurricane":
			_step_hurricane(world, ev)
		"tsunami":
			_step_tsunami(world, ev)
		"blizzard":
			_step_blizzard(world, ev)
		"drought":
			_step_drought(world, ev)
		"landslide":
			_step_landslide(world, ev)
		"sinkhole":
			_step_sinkhole(world, ev)
		"fire", "earthquake", "meteor":
			if int(ev["age"]) >= 2:
				_finish(world, ev)


func _begin(world: SimWorld, ev: Dictionary) -> void:
	ev["phase"] = "active"
	ev["age"] = 0
	var kind: String = str(ev["kind"])
	disaster_started.emit(kind, ev["target"] as Vector2i)
	match kind:
		"fire":
			_big_fire(world, ev)
		"forest_fire":
			_start_forest_fire(world, ev)
		"earthquake":
			_quake(world, ev)
		"meteor":
			_meteor(world, ev)
		"flood":
			_start_flood(world, ev)
		"tornado":
			pass
		"volcano":
			_start_volcano(world, ev)
		"lightning_storm":
			_step_lightning_storm(world, ev)
		"hurricane":
			_start_hurricane(world, ev)
		"tsunami":
			_start_tsunami(world, ev)
		"blizzard":
			_start_blizzard(world, ev)
		"drought":
			_start_drought(world, ev)
		"landslide":
			_start_landslide(world, ev)
		"sinkhole":
			_start_sinkhole(world, ev)


func _finish(world: SimWorld, ev: Dictionary) -> void:
	var report: Dictionary = {
		"kind": str(ev["kind"]), "name": str(KIND_NAMES.get(ev["kind"], ev["kind"])), "month": world.month_count,
		"lost": int(ev["lost"]), "damaged": int(ev["damaged"]), "cost": 0, "relief": 0,
		"roads": int(ev.get("roads", 0)), "public": int(ev.get("public", 0)), "repairs": repairs.total_cost(),
	}
	# The city clears the ruins and shelters people. The country pays a part, and whatever the city can't pay, so a disaster is
	# never a gift and never the end of a healthy city.
	var cfg: Dictionary = _cfg(world)
	var bill: int = roundi(float(ev["cost"]) * float(cfg.get("cleanup_share", 0.1)))
	bill = mini(bill, roundi(float(maxi(2000, world.budget.last_tax_income)) * float(cfg.get("cleanup_max_months", 3.0))))
	var relief: int = mini(bill, maxi(roundi(float(bill) * float(cfg.get("relief_share", 0.4))), bill - maxi(0, world.funds)))
	world.funds -= bill - relief
	relief_received += relief
	report["cost"] = bill
	report["relief"] = relief
	history.append(report)
	if history.size() > 24:
		history.pop_front()
	events.erase(ev)
	disaster_ended.emit(str(ev["kind"]), report)


## 0 (no help) to 1 (full): how well the fire and health services reach this spot.
func response_at(world: SimWorld, tile: Vector2i) -> float:
	var f: float = world.coverage_fire_layer.get_value(clampi(tile.x, 0, world.width - 1), clampi(tile.y, 0, world.height - 1)) / 255.0
	var h: float = world.coverage_health_layer.get_value(clampi(tile.x, 0, world.width - 1), clampi(tile.y, 0, world.height - 1)) / 255.0
	return clampf(f * 0.6 + h * 0.4, 0.0, 1.0)


func _wreck(world: SimWorld, ev: Dictionary, bid: int, destroy: bool) -> void:
	if not world.buildings.has(bid):
		return
	var b: Dictionary = world.buildings[bid] as Dictionary
	var value: int = (int(b.get("residents", 0)) + int(b.get("jobs", 0))) * 90 + 800
	if destroy:
		var o: Vector2i = b["origin"] as Vector2i
		var sz: Vector2i = b["size"] as Vector2i
		for y: int in range(o.y, o.y + sz.y):
			for x: int in range(o.x, o.x + sz.x):
				rubble[Vector2i(x, y)] = RUBBLE_DAYS
		world.remove_building(bid, false)
		ev["lost"] = int(ev["lost"]) + 1
		ev["cost"] = int(ev["cost"]) + value
	elif not bool(b.get("abandoned", false)):
		world.aging.vacate(b)
		b["abandoned"] = true
		b["recovery_months"] = 0
		world.building_state_changed.emit(bid)
		world.traffic.dirty = true
		world.services.dirty = true
		ev["damaged"] = int(ev["damaged"]) + 1
		ev["cost"] = int(ev["cost"]) + value / 3


func _cfg(world: SimWorld) -> Dictionary:
	return world.tuning.get("disasters", {}) as Dictionary


## Breaks what the city itself owns on this tile. `chance` is for plants and public buildings, `road_chance` for a road.
func _hit_public(world: SimWorld, ev: Dictionary, tile: Vector2i, chance: float, road_chance: float) -> void:
	if not world.terrain.in_tile_bounds(tile.x, tile.y):
		return
	var i: int = tile.y * world.width + tile.x
	if road_chance > 0.0 and world.road_graph.has_road(tile):
		if _roll() < road_chance and repairs.break_road(world, tile, 6 + _pick(12)):
			ev["roads"] = int(ev.get("roads", 0)) + 1
			_broken_roads.append(tile)
			rubble[tile] = RUBBLE_DAYS
		return
	if world.utilities.tile_to_utility[i] < 0 and world.services.tile_to_service[i] < 0:
		return
	if _roll() < chance and repairs.break_building(world, tile, 12 + _pick(18), float(_cfg(world).get("repair_share", 0.4))):
		ev["public"] = int(ev.get("public", 0)) + 1
		rubble[tile] = RUBBLE_DAYS
		world.services.dirty = true
		world.utilities.dirty = true


func _tell_roads(world: SimWorld) -> void:
	if not _broken_roads.is_empty():
		RepairCrews.roads_changed(world, _broken_roads.duplicate())
		_broken_roads.clear()


## Power and water are shared out again over the next days. Ruined lots still carry both, so nothing has to be searched again.
func _refresh(world: SimWorld) -> void:
	world.utilities.dirty = true


func _age_rubble() -> void:
	for t_v: Variant in rubble.keys():
		var left: int = int(rubble[t_v]) - 1
		if left <= 0:
			rubble.erase(t_v)
		else:
			rubble[t_v] = left


func _buildings_in(world: SimWorld, area: Rect2i) -> Array[int]:
	var out: Array[int] = []
	var clipped: Rect2i = area.intersection(Rect2i(0, 0, world.width, world.height))
	for y: int in range(clipped.position.y, clipped.end.y):
		for x: int in range(clipped.position.x, clipped.end.x):
			var bid: int = world.tile_to_building[y * world.width + x]
			if bid >= 0 and not out.has(bid):
				out.append(bid)
	return out


## Also clears trees, since zones_changed is what the tree view listens to.
func _clear_trees(world: SimWorld, area: Rect2i) -> void:
	world.zones_changed.emit(area.intersection(Rect2i(0, 0, world.width, world.height)))


func _big_fire(world: SimWorld, ev: Dictionary) -> void:
	var center: Vector2i = ev["target"] as Vector2i
	var ids: Array[int] = _buildings_in(world, Rect2i(center - Vector2i(6, 6), Vector2i(13, 13)))
	var started: int = 0
	for bid: int in ids:
		if started >= 4:
			break
		if world.fires.ignite(world, bid):
			started += 1
	ev["lost"] = started
	if started == 0:
		_finish(world, ev)


func lightning_check(world: SimWorld, hash_value: int) -> void:
	if not enabled or frequency <= 0 or world.buildings.is_empty():
		return
	if hash_value % 100 >= frequency * 4:
		return
	var ids: Array = world.buildings.keys()
	world.fires.ignite(world, int(ids[hash_value % ids.size()]))


func _quake(world: SimWorld, ev: Dictionary) -> void:
	var mag: float = float(ev["magnitude"])
	var chance_destroy: float = clampf((mag - 5.0) * 0.07, 0.0, 0.4)
	var chance_damage: float = clampf((mag - 4.0) * 0.12, 0.05, 0.6)
	var ids: Array = world.buildings.keys()
	for bid_v: Variant in ids:
		var bid: int = int(bid_v)
		var b: Dictionary = world.buildings[bid] as Dictionary
		var o: Vector2i = b["origin"] as Vector2i
		var resp: float = response_at(world, o)
		var tall: float = 1.0 + float(int(b.get("density", 1)) - 1) * 0.35
		var r: float = _roll()
		if r < chance_destroy * tall * (1.0 - resp * 0.3):
			_wreck(world, ev, bid, true)
		elif r < (chance_destroy + chance_damage) * tall:
			_wreck(world, ev, bid, false)
	if mag >= 6.0:
		var left: int = int((mag - 5.0) * 1.5)
		var alive: Array = world.buildings.keys()
		for _i: int in range(left):
			if alive.is_empty():
				break
			world.fires.ignite(world, int(alive[_pick(alive.size())]))
	for group: Dictionary in [world.utilities.utility_buildings, world.services.service_buildings] as Array[Dictionary]:
		for b_v: Variant in group.values():
			_hit_public(world, ev, (b_v as Dictionary)["origin"] as Vector2i, chance_damage * 0.5, 0.0)
	var cracks: float = maxf(0.0, mag - 5.0) * float(_cfg(world).get("quake_road_share", 0.004))
	for t_v: Variant in world.road_graph.road_tiles.keys():
		_hit_public(world, ev, t_v as Vector2i, 0.0, cracks)
	_tell_roads(world)
	_refresh(world)


func _meteor(world: SimWorld, ev: Dictionary) -> void:
	var c: Vector2i = ev["target"] as Vector2i
	var radius: int = 5
	for bid: int in _buildings_in(world, Rect2i(c - Vector2i(radius, radius), Vector2i(radius * 2 + 1, radius * 2 + 1))):
		if world.buildings.has(bid):
			var o: Vector2i = (world.buildings[bid] as Dictionary)["origin"] as Vector2i
			var d: float = Vector2(o - c).length()
			if d <= float(radius) * 0.7:
				_wreck(world, ev, bid, true)
			elif d <= float(radius) + 2.0:
				_wreck(world, ev, bid, false)
	_refresh(world)
	# Fires around the crater.
	var ring: Array[int] = _buildings_in(world, Rect2i(c - Vector2i(radius + 4, radius + 4), Vector2i((radius + 4) * 2 + 1, (radius + 4) * 2 + 1)))
	var lit: int = 0
	for bid: int in ring:
		if lit >= 3:
			break
		if world.fires.ignite(world, bid):
			lit += 1
	# The crater itself: the land sinks where nothing is built.
	var changed: Dictionary = {}
	for dy: int in range(-radius, radius + 2):
		for dx: int in range(-radius, radius + 2):
			var corner: Vector2i = c + Vector2i(dx, dy)
			var d: float = Vector2(dx, dy).length()
			if d <= float(radius) and not TerrainTools.corner_locked(world, corner.x, corner.y):
				var depth: float = 3.2 * (1.0 - d / float(radius + 1)) + 0.2
				TerrainTools.put_corner(world, corner, world.terrain.get_corner_height(corner.x, corner.y) - depth, changed)
	if not changed.is_empty():
		TerrainTools.commit_change(world, changed)
	# The ground under a road stays level, so the crew can lay it again.
	for dy: int in range(-radius, radius + 1):
		for dx: int in range(-radius, radius + 1):
			if Vector2(dx, dy).length() <= float(radius) * 0.7:
				_hit_public(world, ev, c + Vector2i(dx, dy), 1.0, 1.0)
	_tell_roads(world)
	_refresh(world)
	_clear_trees(world, Rect2i(c - Vector2i(radius + 1, radius + 1), Vector2i(radius * 2 + 3, radius * 2 + 3)))


func _step_tornado(world: SimWorld, ev: Dictionary) -> void:
	var dir: Vector2 = ev["dir"] as Vector2
	for _s: int in range(5):
		ev["pos"] = (ev["pos"] as Vector2) + dir
		ev["left"] = int(ev["left"]) - 1
		var p: Vector2i = Vector2i(roundi((ev["pos"] as Vector2).x), roundi((ev["pos"] as Vector2).y))
		if not world.terrain.in_tile_bounds(p.x, p.y):
			continue
		var area: Rect2i = Rect2i(p - Vector2i(3, 3), Vector2i(7, 7))
		for bid: int in _buildings_in(world, area):
			if world.buildings.has(bid):
				var o: Vector2i = (world.buildings[bid] as Dictionary)["origin"] as Vector2i
				var d: float = Vector2(o - p).length()
				var resp: float = response_at(world, o)
				if d <= 2.0:
					_wreck(world, ev, bid, true)
				elif _roll() < 0.55 * (1.0 - resp * 0.3):
					_wreck(world, ev, bid, false)
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				_hit_public(world, ev, p + Vector2i(dx, dy), 0.35, 0.08)
		_clear_trees(world, area)
		_refresh(world)
	_tell_roads(world)
	if int(ev["left"]) <= 0 or not world.terrain.in_tile_bounds(roundi((ev["pos"] as Vector2).x), roundi((ev["pos"] as Vector2).y)):
		_finish(world, ev)


func _start_flood(world: SimWorld, ev: Dictionary) -> void:
	ev["level"] = 1.0 + _roll() * 1.6
	flood_level = float(ev["level"])
	flood_tiles = PackedInt32Array()
	flood_tiles.resize(world.width * world.height)
	var sea: float = world.terrain.sea_level
	var queue: Array[Vector2i] = []
	for y: int in range(world.height):
		for x: int in range(world.width):
			if world.terrain.is_water_tile(x, y):
				queue.append(Vector2i(x, y))
	var head: int = 0
	while head < queue.size():
		var t: Vector2i = queue[head]
		head += 1
		for off: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = t + off
			if not world.terrain.in_tile_bounds(n.x, n.y):
				continue
			var idx: int = n.y * world.width + n.x
			if flood_tiles[idx] != 0 or world.terrain.is_water_tile(n.x, n.y):
				continue
			if world.terrain.get_tile_height(n.x, n.y) < sea + flood_level:
				flood_tiles[idx] = 1
				queue.append(n)
	for y: int in range(world.height):
		for x: int in range(world.width):
			if flood_tiles[y * world.width + x] != 0:
				var bid: int = world.tile_to_building[y * world.width + x]
				if bid >= 0 and world.buildings.has(bid):
					_wreck(world, ev, bid, false)
				_hit_public(world, ev, Vector2i(x, y), 1.0, 0.0)


func _step_flood(world: SimWorld, ev: Dictionary) -> void:
	ev["left"] = int(ev["left"]) - 1
	# Water goes down over the last days.
	var left: int = int(ev["left"])
	flood_level = float(ev.get("level", 1.0)) * clampf(float(left) / 4.0, 0.0, 1.0)
	if left <= 0:
		flood_tiles = PackedInt32Array()
		flood_level = 0.0
func _start_forest_fire(world: SimWorld, ev: Dictionary) -> void:
	var center: Vector2i = ev["target"] as Vector2i
	var str_val: float = float(ev.get("strength", 1.0))
	var radius: int = maxi(3, roundi(5.0 * str_val))
	var area: Rect2i = Rect2i(center - Vector2i(radius, radius), Vector2i(radius * 2 + 1, radius * 2 + 1))
	_clear_trees(world, area)
	var ids: Array[int] = _buildings_in(world, area)
	var resp: float = response_at(world, center)
	var max_ignite: int = maxi(1, roundi((3.0 + str_val * 3.0) * (1.0 - resp * 0.5)))
	var started: int = 0
	for bid: int in ids:
		if started >= max_ignite:
			break
		if world.fires.ignite(world, bid):
			started += 1
	ev["lost"] = started
	for dy: int in range(-radius, radius + 1):
		for dx: int in range(-radius, radius + 1):
			var t: Vector2i = center + Vector2i(dx, dy)
			if world.terrain.in_tile_bounds(t.x, t.y) and _roll() < 0.4:
				rubble[t] = RUBBLE_DAYS
	_refresh(world)


func _step_forest_fire(world: SimWorld, ev: Dictionary) -> void:
	ev["left"] = int(ev["left"]) - 1
	var center: Vector2i = ev["target"] as Vector2i
	var resp: float = response_at(world, center)
	if resp < 0.7 and _roll() < 0.5:
		var ids: Array = world.buildings.keys()
		if not ids.is_empty():
			var near_bids: Array[int] = _buildings_in(world, Rect2i(center - Vector2i(7, 7), Vector2i(15, 15)))
			for bid: int in near_bids:
				if not world.fires.on_fire.has(bid):
					world.fires.ignite(world, bid)
					ev["lost"] = int(ev["lost"]) + 1
					break
	if int(ev["left"]) <= 0:
		_finish(world, ev)


func _start_volcano(world: SimWorld, ev: Dictionary) -> void:
	var c: Vector2i = ev["target"] as Vector2i
	var str_val: float = float(ev.get("strength", 1.0))
	var flow: Vector2i = c
	for _step: int in range(maxi(4, roundi(8.0 * str_val))):
		if not world.terrain.in_tile_bounds(flow.x, flow.y):
			break
		var area: Rect2i = Rect2i(flow - Vector2i(1, 1), Vector2i(3, 3))
		for bid: int in _buildings_in(world, area):
			_wreck(world, ev, bid, true)
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				var p: Vector2i = flow + Vector2i(dx, dy)
				if world.terrain.in_tile_bounds(p.x, p.y):
					rubble[p] = RUBBLE_DAYS
					_hit_public(world, ev, p, 1.0, 1.0)
		_clear_trees(world, area)
		var lowest_h: float = world.terrain.get_tile_height(flow.x, flow.y)
		var next_tile: Vector2i = flow + Vector2i(1, 0)
		for off: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1)]:
			var n: Vector2i = flow + off
			if world.terrain.in_tile_bounds(n.x, n.y):
				var nh: float = world.terrain.get_tile_height(n.x, n.y)
				if nh < lowest_h:
					lowest_h = nh
					next_tile = n
		flow = next_tile
	_tell_roads(world)
	_refresh(world)


func _step_volcano(world: SimWorld, ev: Dictionary) -> void:
	ev["left"] = int(ev["left"]) - 1
	if int(ev["left"]) <= 0:
		_finish(world, ev)


func _step_lightning_storm(world: SimWorld, ev: Dictionary) -> void:
	ev["left"] = int(ev["left"]) - 1
	var strikes: int = maxi(1, roundi(2.5 * float(ev.get("strength", 1.0))))
	var ids: Array = world.buildings.keys()
	if not ids.is_empty():
		for _s: int in range(strikes):
			var bid: int = int(ids[_pick(ids.size())])
			var b: Dictionary = world.buildings[bid] as Dictionary
			var o: Vector2i = b["origin"] as Vector2i
			world.fires.ignite(world, bid)
			rubble[o] = RUBBLE_DAYS
			ev["damaged"] = int(ev["damaged"]) + 1
	for group: Dictionary in [world.utilities.utility_buildings, world.services.service_buildings] as Array[Dictionary]:
		for b_v: Variant in group.values():
			if _roll() < 0.15:
				_hit_public(world, ev, (b_v as Dictionary)["origin"] as Vector2i, 1.0, 0.0)
	_refresh(world)
	if int(ev["left"]) <= 0:
		_finish(world, ev)


func _start_hurricane(world: SimWorld, ev: Dictionary) -> void:
	var c: Vector2i = ev["target"] as Vector2i
	var str_val: float = float(ev.get("strength", 1.0))
	var radius: int = maxi(8, roundi(16.0 * str_val))
	var area: Rect2i = Rect2i(c - Vector2i(radius, radius), Vector2i(radius * 2 + 1, radius * 2 + 1))
	_clear_trees(world, area)
	for bid: int in _buildings_in(world, area):
		if world.buildings.has(bid):
			var b: Dictionary = world.buildings[bid] as Dictionary
			var o: Vector2i = b["origin"] as Vector2i
			var resp: float = response_at(world, o)
			if _roll() < 0.4 * (1.0 - resp * 0.3):
				_wreck(world, ev, bid, false)
	for dy: int in range(-radius / 2, radius / 2):
		for dx: int in range(-radius / 2, radius / 2):
			if _roll() < 0.05:
				_hit_public(world, ev, c + Vector2i(dx, dy), 0.3, 0.2)
	_tell_roads(world)
	_refresh(world)


func _step_hurricane(world: SimWorld, ev: Dictionary) -> void:
	ev["left"] = int(ev["left"]) - 1
	if int(ev["left"]) <= 0:
		_finish(world, ev)


func _start_tsunami(world: SimWorld, ev: Dictionary) -> void:
	var c: Vector2i = ev["target"] as Vector2i
	var str_val: float = float(ev.get("strength", 1.0))
	var wave_h: float = 2.5 * str_val
	var max_dist: int = maxi(4, roundi(8.0 * str_val))
	var sea: float = world.terrain.sea_level
	for dy: int in range(-max_dist, max_dist + 1):
		for dx: int in range(-max_dist, max_dist + 1):
			var p: Vector2i = c + Vector2i(dx, dy)
			if not world.terrain.in_tile_bounds(p.x, p.y):
				continue
			if not world.terrain.is_water_tile(p.x, p.y) and world.terrain.get_tile_height(p.x, p.y) <= sea + wave_h:
				rubble[p] = RUBBLE_DAYS
				var bid: int = world.tile_to_building[p.y * world.width + p.x]
				if bid >= 0 and world.buildings.has(bid):
					if _roll() < 0.6:
						_wreck(world, ev, bid, true)
					else:
						_wreck(world, ev, bid, false)
				_hit_public(world, ev, p, 0.9, 0.7)
	_tell_roads(world)
	_refresh(world)


func _step_tsunami(world: SimWorld, ev: Dictionary) -> void:
	ev["left"] = int(ev["left"]) - 1
	if int(ev["left"]) <= 0:
		_finish(world, ev)


func _start_blizzard(world: SimWorld, ev: Dictionary) -> void:
	for t_v: Variant in world.road_graph.road_tiles.keys():
		if _roll() < 0.04:
			_hit_public(world, ev, t_v as Vector2i, 0.0, 1.0)
	for group: Dictionary in [world.utilities.utility_buildings, world.services.service_buildings] as Array[Dictionary]:
		for b_v: Variant in group.values():
			if _roll() < 0.1:
				_hit_public(world, ev, (b_v as Dictionary)["origin"] as Vector2i, 1.0, 0.0)
	_tell_roads(world)
	_refresh(world)


func _step_blizzard(world: SimWorld, ev: Dictionary) -> void:
	ev["left"] = int(ev["left"]) - 1
	if int(ev["left"]) <= 0:
		_finish(world, ev)


func _start_drought(world: SimWorld, ev: Dictionary) -> void:
	var ids: Array = world.buildings.keys()
	for _i: int in range(mini(3, ids.size())):
		var bid: int = int(ids[_pick(ids.size())])
		world.fires.ignite(world, bid)
		ev["damaged"] = int(ev["damaged"]) + 1
	_refresh(world)


func _step_drought(world: SimWorld, ev: Dictionary) -> void:
	ev["left"] = int(ev["left"]) - 1
	if int(ev["left"]) <= 0:
		_finish(world, ev)


func _start_landslide(world: SimWorld, ev: Dictionary) -> void:
	var c: Vector2i = ev["target"] as Vector2i
	var str_val: float = float(ev.get("strength", 1.0))
	var len_val: int = maxi(3, roundi(6.0 * str_val))
	var p: Vector2i = c
	for _step: int in range(len_val):
		if not world.terrain.in_tile_bounds(p.x, p.y):
			break
		var area: Rect2i = Rect2i(p - Vector2i(1, 1), Vector2i(3, 3))
		for bid: int in _buildings_in(world, area):
			_wreck(world, ev, bid, true)
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				var tp: Vector2i = p + Vector2i(dx, dy)
				if world.terrain.in_tile_bounds(tp.x, tp.y):
					rubble[tp] = RUBBLE_DAYS
					_hit_public(world, ev, tp, 1.0, 1.0)
		_clear_trees(world, area)
		p += Vector2i(0, 1)
	_tell_roads(world)
	_refresh(world)


func _step_landslide(world: SimWorld, ev: Dictionary) -> void:
	ev["left"] = int(ev["left"]) - 1
	if int(ev["left"]) <= 0:
		_finish(world, ev)


func _start_sinkhole(world: SimWorld, ev: Dictionary) -> void:
	var c: Vector2i = ev["target"] as Vector2i
	var str_val: float = float(ev.get("strength", 1.0))
	var radius: int = maxi(1, roundi(2.0 * str_val))
	for dy: int in range(-radius, radius + 1):
		for dx: int in range(-radius, radius + 1):
			var p: Vector2i = c + Vector2i(dx, dy)
			if world.terrain.in_tile_bounds(p.x, p.y):
				rubble[p] = RUBBLE_DAYS
				var bid: int = world.tile_to_building[p.y * world.width + p.x]
				if bid >= 0 and world.buildings.has(bid):
					_wreck(world, ev, bid, true)
				_hit_public(world, ev, p, 1.0, 1.0)
	var changed: Dictionary = {}
	for dy: int in range(-radius, radius + 2):
		for dx: int in range(-radius, radius + 2):
			var corner: Vector2i = c + Vector2i(dx, dy)
			if not TerrainTools.corner_locked(world, corner.x, corner.y):
				TerrainTools.put_corner(world, corner, world.terrain.get_corner_height(corner.x, corner.y) - 2.5 * str_val, changed)
	if not changed.is_empty():
		TerrainTools.commit_change(world, changed)
	_tell_roads(world)
	_refresh(world)


func _step_sinkhole(world: SimWorld, ev: Dictionary) -> void:
	ev["left"] = int(ev["left"]) - 1
	if int(ev["left"]) <= 0:
		_finish(world, ev)


func to_dict() -> Dictionary:
	return {
		"enabled": enabled, "frequency": frequency, "events": events.duplicate(true), "history": history.duplicate(true),
		"rubble": rubble.duplicate(), "flood_level": flood_level, "flood": flood_tiles.to_byte_array(),
		"relief": relief_received, "roll": _roll_state, "repairs": repairs.jobs.duplicate(true),
	}


func from_dict(d: Dictionary) -> void:
	frequency = int(d.get("frequency", 0))
	events.clear()
	for e_v: Variant in (d.get("events", []) as Array):
		events.append((e_v as Dictionary).duplicate(true))
	history.clear()
	for h_v: Variant in (d.get("history", []) as Array):
		history.append((h_v as Dictionary).duplicate(true))
	rubble = (d.get("rubble", {}) as Dictionary).duplicate()
	flood_level = float(d.get("flood_level", 0.0))
	var fb: Variant = d.get("flood", PackedByteArray())
	flood_tiles = (fb as PackedByteArray).to_int32_array() if fb is PackedByteArray else PackedInt32Array()
	relief_received = int(d.get("relief", 0))
	repairs.jobs.clear()
	for j_v: Variant in (d.get("repairs", []) as Array):
		repairs.jobs.append((j_v as Dictionary).duplicate())
	_roll_state = int(d.get("roll", _roll_state))
