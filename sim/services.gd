class_name ServicesSystem
extends RefCounted
## Service coverage (police, fire, health, education: a circle round each building) and parks (§10).

const DEFAULT_PATH: String = "res://data/services.json"

const INSTANT_SERVICES: int = 8
## Staff (docs/LIVING-SERVICES.md). Below STAFF_FROM people, volunteers run everything and nothing is asked for.
const STAFF_FROM: int = 1000
const PLACES_PER_WORKER: float = 40.0
const MIN_STAFF: int = 4
const STAFF_FLOOR: float = 0.4 ## strength of a building with no staff at all
const STAFFED_KINDS: Array[String] = ["police", "fire", "health", "education"]
## Care, burial, rubbish and utility buildings have no places to count, so each asks for a fixed number of workers.
const STAFF_POSTS: Dictionary = {
	"care_home": 12, "day_centre": 6, "cemetery": 4, "crematorium": 6,
	"landfill": 8, "recycling_center": 15, "zero_waste_tower": 40,
	"coal_plant": 30, "gas_plant": 20, "oil_plant": 25, "wind_turbine": 2, "solar_farm": 6, "waste_plant": 25,
	"nuclear_plant": 60, "geothermal_plant": 20, "fusion_plant": 50,
	"water_tower": 2, "water_pump": 8, "water_works": 20, "deep_wells": 12, "sky_well": 30, "sewage_plant": 15,
	"coal_mine": 20, "oil_well": 12, "ore_mine": 20, "farm_estate": 10,
	"steel_mill": 30, "plastics_plant": 25, "electronics_factory": 40, "fuel_refinery": 25,
}
## Map tiles of coverage worked out in one day before the rest waits, so that very high levels do not stall it.
const AREA_PER_DAY: int = 40000
## Power, water and sewage keep more going without staff, so an old city does not black out.
const UTILITY_FLOOR: float = 0.75
## Totals that shrink when the building that gives them is short of staff.
const STAFFED_FIELDS: Array[String] = ["elderly_places", "cremation_per_month", "garbage", "school_places"]

var width: int
var height: int
var defs: Dictionary = {}
var service_buildings: Dictionary = {} # int sid -> Dictionary
var tile_to_service: PackedInt32Array = PackedInt32Array()
var _next_sid: int = 1
var _stamp_id: int = 0
var _seen_bid_stamp: PackedInt32Array = PackedInt32Array()
var dirty: bool = true
var response: ResponseTimes = ResponseTimes.new() # worked out from the roads and traffic; not saved
var jam_mark: int = 0 # see ResponseTimes.jam_mark
var _last_road_count: int = -1
var _last_bld_count: int = -1
var _last_lot_count: int = -1
var _last_srv_count: int = -1
## Deaths that could not be handled during the last month.
var burial_shortage: bool = false
var _slice_active: bool = false
var _slice_sids: Array[int] = []
var _slice_idx: int = 0
var _slice_per_tick: int = 12
var _job: Dictionary = {} # the station whose circle is only partly worked out
var _st_police: GridLayer
var _st_fire: GridLayer
var _st_health: GridLayer
var _st_education: GridLayer
var _st_park: GridLayer
var _st_park_tiles: Array[Vector2i] = []


func _init(p_width: int = 256, p_height: int = 256, path: String = DEFAULT_PATH) -> void:
	width = maxi(1, p_width)
	height = maxi(1, p_height)
	var total: int = width * height
	tile_to_service.resize(total)
	tile_to_service.fill(-1)
	_st_police = GridLayer.new(width, height, GridLayer.DataType.FLOAT, 0.0)
	_st_fire = GridLayer.new(width, height, GridLayer.DataType.FLOAT, 0.0)
	_st_health = GridLayer.new(width, height, GridLayer.DataType.FLOAT, 0.0)
	_st_education = GridLayer.new(width, height, GridLayer.DataType.FLOAT, 0.0)
	_st_park = GridLayer.new(width, height, GridLayer.DataType.FLOAT, 0.0)
	_load_defs(path)


func _load_defs(path: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Failed to open services data: %s" % path)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		if path == DEFAULT_PATH:
			parsed = ModelDefs.merge(parsed as Dictionary, "services")
		defs = ModLoader.changed("services", parsed) as Dictionary


func has_def(def_id: String) -> bool:
	return defs.has(def_id)


func get_def(def_id: String) -> Dictionary:
	return defs.get(def_id, {}) as Dictionary


func place_service(tile: Vector2i, def_id: String, world: SimWorld) -> int:
	if not defs.has(def_id):
		return -1
	var def: Dictionary = get_def(def_id)
	var cost: int = int(def.get("cost", 0))
	if world.funds < cost:
		return -1
	var sz_arr: Array = def.get("size", [1, 1]) as Array
	var sz: Vector2i = Vector2i(int(sz_arr[0]), int(sz_arr[1]))
	if tile.x < 0 or tile.y < 0 or tile.x + sz.x > width or tile.y + sz.y > height:
		return -1

	for y: int in range(tile.y, tile.y + sz.y):
		for x: int in range(tile.x, tile.x + sz.x):
			if world.terrain.is_water_tile(x, y) or world.road_graph.has_road(Vector2i(x, y)):
				return -1
			if world.tile_to_building[y * width + x] >= 0 or world.utilities.tile_to_utility[y * width + x] >= 0 or tile_to_service[y * width + x] >= 0:
				return -1

	var sid: int = _next_sid
	_next_sid += 1
	service_buildings[sid] = {
		"id": sid,
		"def_id": def_id,
		"name": str(def.get("name", def_id)),
		"category": str(def.get("category", "")),
		"origin": tile,
		"size": sz,
		"radius_tiles": int(def.get("radius_tiles", 20)),
		"capacity": int(def.get("capacity", 1000)),
		"upkeep": int(def.get("upkeep", 50)),
	}
	for y: int in range(tile.y, tile.y + sz.y):
		for x: int in range(tile.x, tile.x + sz.x):
			tile_to_service[y * width + x] = sid
			if int(world.zone_layer.get_value(x, y)) != Zones.Type.NONE:
				world.zone_layer.set_value(x, y, float(Zones.Type.NONE))
	var site: Dictionary = service_buildings[sid] as Dictionary
	if def.has("stages"):
		# A mega project is only a site until its stages are paid for and built.
		site["stage"] = 0
		site["months_left"] = 0
		site["unfinished"] = true
		site["upkeep"] = 0
	elif not MegaProjects.instant_build:
		# Every other service building starts as a construction site with a
		# phase schedule (crane / scaffolding / fit-out) so the player sees a
		# building sequence instead of the plant appearing instantly.
		var schedule: Dictionary = CraneAndScaffold.compute_site_schedule(
			sid, 0.0, float(def.get("height_m", 10.0)), int(sz.x) * int(sz.y), "service", 2, sid)
		site["schedule"] = schedule
		site["unfinished"] = true
		site["construction_months_left"] = int(maxi(1, schedule.get("total_months", 1)))
	dirty = true
	return cost


func remove_rect(rect: Rect2i) -> bool:
	var clipped: Rect2i = rect.intersection(Rect2i(0, 0, width, height))
	if not clipped.has_area():
		return false
	var changed: bool = false
	for y: int in range(clipped.position.y, clipped.end.y):
		for x: int in range(clipped.position.x, clipped.end.x):
			var sid: int = tile_to_service[y * width + x]
			if sid >= 0:
				# Pulling down an extension leaves the building itself standing.
				if not Extensions.remove_at(service_buildings[sid] as Dictionary, Vector2i(x, y), tile_to_service, width):
					_erase_service(sid)
				changed = true
	if changed:
		dirty = true
	return changed


func active_landfills() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for site: Dictionary in service_buildings.values():
		if str(site["def_id"]) == "landfill" and not site.has("broken") and not site.has("unfinished"):
			result.append(site)
	return result


func landfill_fraction(site: Dictionary) -> float:
	var capacity: float = float(get_def("landfill").get("fill_capacity", 0.0))
	return clampf(float(site.get("landfill_fill", 0.0)) / maxf(1.0, capacity), 0.0, 1.0)


func landfill_clearance_cost(rect: Rect2i) -> int:
	var fee: int = int(get_def("landfill").get("full_clearance_cost", 0))
	var total: int = 0
	for site: Dictionary in service_buildings.values():
		if str(site["def_id"]) == "landfill" and rect.intersects(Rect2i(site["origin"], site["size"])) and landfill_fraction(site) >= 1.0:
			total += fee
	return total


func collect_deaths(deaths: int, population: int) -> void:
	burial_shortage = false
	if population < 1000:
		return
	var remaining: int = maxi(0, deaths - int(sum_bonus("cremation_per_month")))
	for site: Dictionary in service_buildings.values():
		if str(site["def_id"]) != "cemetery" or site.has("broken") or site.has("unfinished"):
			continue
		var limit: int = int(get_def("cemetery").get("burial_capacity", 0))
		var used: int = int(site.get("buried", 0))
		var take: int = mini(ceili(float(remaining) * strength(site)), maxi(0, limit - used))
		site["buried"] = used + take
		remaining -= take
		if remaining == 0:
			break
	burial_shortage = remaining > 0


func total_upkeep() -> int:
	return upkeep_for("")


## Upkeep of one department; landmarks are paid from the parks budget. Empty means everything.
func upkeep_for(category: String) -> int:
	var total: int = 0
	for s_v: Variant in service_buildings.values():
		var site: Dictionary = s_v as Dictionary
		# Construction sites and disaster-broken facilities provide no service;
		# they must not charge the city a full monthly upkeep while inactive.
		if site.has("unfinished") or site.has("broken"):
			continue
		var cat: String = str(site.get("category", ""))
		if category.is_empty() or cat == category or (category == "park" and cat == "landmark"):
			total += int(site.get("upkeep", 0))
	return total


## Sums a number from the definitions of everything that is built, such as "garbage" or "demand_c".
func sum_bonus(field: String) -> float:
	var total: float = 0.0
	for s_v: Variant in service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if s.has("broken") or s.has("unfinished"):
			continue
		var given: float = float(get_def(str(s["def_id"])).get(field, 0.0)) + Extensions.extra(s, field)
		if s.has("fit"):
			given *= float(s["fit"]) # a mega project gives only as much as the city carries
		total += given * (strength(s) if STAFFED_FIELDS.has(field) else 1.0)
	return total


## Workers a building asks for. Places nobody in the city could use need no staff, so a huge level never asks for millions.
static func staff_needed(b: Dictionary, population: int) -> int:
	if population < STAFF_FROM or b.has("unfinished"):
		return 0
	var posts: int = int(STAFF_POSTS.get(str(b.get("def_id", "")), 0))
	if posts > 0:
		return posts
	if not STAFFED_KINDS.has(str(b.get("category", ""))) or int(b.get("capacity", 0)) <= 0:
		return 0
	return maxi(MIN_STAFF, ceili(float(mini(int(b["capacity"]), population)) / PLACES_PER_WORKER))


## Jobs that public buildings offer in the whole city.
func staff_jobs(population: int, utility_buildings: Dictionary = {}) -> int:
	var total: int = 0
	for s_v: Variant in service_buildings.values() + utility_buildings.values():
		total += staff_needed(s_v as Dictionary, population)
	return total


## 1 for a fully staffed building, down to STAFF_FLOOR for an empty one. It scales places and reach.
static func strength(b: Dictionary) -> float:
	return lerpf(UTILITY_FLOOR if b.has("kind") else STAFF_FLOOR, 1.0, clampf(float(b.get("staffed", 1.0)), 0.0, 1.0))


## Takes what the month's commute filled: service id -> share of its posts, 0 to 1. Buildings not named are fully staffed.
func set_staffing(shares: Dictionary) -> void:
	if apply_staffing(service_buildings, shares):
		dirty = true


## Writes each building's filled share on it. True when any of them changed.
static func apply_staffing(buildings: Dictionary, shares: Dictionary) -> bool:
	var changed: bool = false
	for id_v: Variant in buildings.keys():
		var b: Dictionary = buildings[id_v] as Dictionary
		var share: float = float(shares.get(int(id_v), 1.0))
		if is_equal_approx(share, float(b.get("staffed", 1.0))):
			continue
		if share >= 1.0:
			b.erase("staffed")
		else:
			b["staffed"] = share
		changed = true
	return changed


## After the month's traffic count: coverage is worked out again when the jams have changed.
func note_jams(world: SimWorld) -> void:
	var mark: int = ResponseTimes.jam_mark(world)
	if mark != jam_mark:
		jam_mark = mark
		dirty = true


## School, college and hospital places in the whole city at the current funding.
func count_places(budget: BudgetSystem) -> Dictionary:
	return {
		"high_places": roundi(_staffed_sum("high_places") * budget.get_funding("education")),
		"college_places": roundi(_staffed_sum("college_places") * budget.get_funding("education")),
		"hospital_places": roundi(_staffed_sum("hospital_places") * budget.get_funding("health")),
	}


func _staffed_sum(field: String) -> float:
	var total: float = 0.0
	for s_v: Variant in service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if s.has("broken") or s.has("unfinished"):
			continue
		total += (float(get_def(str(s["def_id"])).get(field, 0.0)) + Extensions.extra(s, field)) * strength(s)
	return total


func count_built(def_id: String) -> int:
	var n: int = 0
	for s_v: Variant in service_buildings.values():
		n += 1 if str((s_v as Dictionary)["def_id"]) == def_id else 0
	return n


func get_next_id() -> int:
	return _next_sid


func set_next_id(val: int) -> void:
	_next_sid = val


func needs_recompute(world: SimWorld) -> bool:
	return dirty \
			or _last_road_count != world.road_graph.road_tiles.size() \
			or _last_bld_count != world.buildings.size() \
			or _last_lot_count != world.lot_subdivider.lots.size() \
			or _last_srv_count != service_buildings.size()


func is_recomputing() -> bool:
	return _slice_active


func begin_recompute_if_dirty(world: SimWorld) -> bool:
	if _slice_active:
		return false
	if not needs_recompute(world):
		return false
	dirty = false
	_last_road_count = world.road_graph.road_tiles.size()
	_last_bld_count = world.buildings.size()
	_last_lot_count = world.lot_subdivider.lots.size()
	_last_srv_count = service_buildings.size()
	_st_police.fill(0.0)
	_st_fire.fill(0.0)
	_st_health.fill(0.0)
	_st_education.fill(0.0)
	_st_park.fill(0.0)
	_st_park_tiles.clear()
	_slice_sids.clear()
	for sid_v: Variant in service_buildings.keys():
		_slice_sids.append(int(sid_v))
	_slice_sids.sort()
	_slice_idx = 0
	_slice_per_tick = maxi(4, ceili(float(_slice_sids.size()) / 12.0))
	_slice_active = true
	_job = {}
	if _slice_sids.is_empty():
		_finish_staged_recompute(world)
	return true


func step_recompute(world: SimWorld, parts: int = 1) -> bool:
	if not _slice_active:
		return false
	var park_bonus: float = float((world.tuning.get("land_value", {}) as Dictionary).get("park_bonus", 30.0))
	var end_i: int = mini(_slice_idx + ceili(float(_slice_per_tick) / float(parts)), _slice_sids.size())
	var budget: int = AREA_PER_DAY / parts
	while budget > 0:
		if _job.is_empty():
			if _slice_idx >= end_i:
				break
			var sid: int = _slice_sids[_slice_idx]
			_slice_idx += 1
			if not service_buildings.has(sid):
				continue
			var s: Dictionary = service_buildings[sid] as Dictionary
			var cat: String = str(s["category"])
			if _affects_land_value(s, cat):
				_apply_park_to(s, _st_park, _st_park_tiles, park_bonus)
				var across: int = 2 * int(s["radius_tiles"]) + 1
				budget -= mini(across, width) * mini(across, height)
				continue
			if _staging_layer_for_category(cat) == null:
				continue
			_job = _service_job(s, world)
			if _job.is_empty():
				continue
			# Counting who lives in the circle costs about a third as much as covering it.
			budget -= int(_job["wide"]) * (int(_job["y1"]) - int(_job["y"]) + 1) / 3
		var rows: int = maxi(1, budget / int(_job["wide"]))
		budget -= rows * int(_job["wide"])
		if _service_rows(_job, world, _staging_layer_for_category(str(_job["category"])), int(_job["y"]) + rows):
			_job = {}
	if _slice_idx >= _slice_sids.size() and _job.is_empty():
		_finish_staged_recompute(world)
		return true
	return false


func _finish_staged_recompute(world: SimWorld) -> void:
	_slice_active = false
	_slice_sids.clear()
	var old_p: GridLayer = world.coverage_police_layer
	var old_f: GridLayer = world.coverage_fire_layer
	var old_h: GridLayer = world.coverage_health_layer
	var old_e: GridLayer = world.coverage_education_layer
	var old_pk: GridLayer = world.park_layer
	world.coverage_police_layer = _st_police
	world.coverage_fire_layer = _st_fire
	world.coverage_health_layer = _st_health
	world.coverage_education_layer = _st_education
	world.park_layer = _st_park
	_st_police = old_p
	_st_fire = old_f
	_st_health = old_h
	_st_education = old_e
	_st_park = old_pk
	world.park_tiles = _st_park_tiles.duplicate()
	world.services_changed.emit()


func recompute_if_dirty(world: SimWorld) -> bool:
	if not needs_recompute(world):
		return false
	recompute(world)
	return true


## A new service only adds to what is there, so nothing else has to be worked out again.
func add_coverage_of(sid: int, world: SimWorld) -> void:
	if _slice_active or not service_buildings.has(sid):
		return
	var s: Dictionary = service_buildings[sid] as Dictionary
	var cat: String = str(s["category"])
	if _affects_land_value(s, cat):
		_apply_park_to(s, world.park_layer, world.park_tiles, float((world.tuning.get("land_value", {}) as Dictionary).get("park_bonus", 30.0)))
	else:
		_apply_road_service(s, world, _layer_for_category(world, cat))


## After the player builds: a small city is worked out at once, a big one over the next days so that building never stutters.
func refresh_soon(world: SimWorld) -> void:
	if service_buildings.size() <= INSTANT_SERVICES:
		recompute(world)
	else:
		dirty = true
		_slice_active = false


func recompute(world: SimWorld) -> void:
	_slice_active = false
	_slice_sids.clear()
	_job = {}
	dirty = false
	_last_road_count = world.road_graph.road_tiles.size()
	_last_bld_count = world.buildings.size()
	_last_lot_count = world.lot_subdivider.lots.size()
	_last_srv_count = service_buildings.size()
	world.coverage_police_layer.fill(0.0)
	world.coverage_fire_layer.fill(0.0)
	world.coverage_health_layer.fill(0.0)
	world.coverage_education_layer.fill(0.0)
	world.park_layer.fill(0.0)
	world.park_tiles.clear()

	if service_buildings.is_empty():
		return

	var park_bonus: float = float((world.tuning.get("land_value", {}) as Dictionary).get("park_bonus", 30.0))
	for s_v: Variant in service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		var cat: String = str(s["category"])
		if _affects_land_value(s, cat):
			_apply_park_to(s, world.park_layer, world.park_tiles, park_bonus)
		else:
			var layer: GridLayer = _layer_for_category(world, cat)
			if layer != null:
				_apply_road_service(s, world, layer)


## Some facilities affect nearby land value even though they use another budget department.
func _affects_land_value(service: Dictionary, category: String) -> bool:
	return category == "park" or category == "landmark" or category == "garbage" \
		or get_def(str(service["def_id"])).has("bad_bonus")


func _apply_park_to(s: Dictionary, park_layer: GridLayer, park_tiles_out: Array[Vector2i], park_bonus: float) -> void:
	if s.has("unfinished"):
		if MegaEffects.abandoned(s):
			_blight_around(s, park_layer) # an abandoned building site drags the land down
		return # a building site is no sight yet
	if get_def(str(s["def_id"])).has("parking_spaces"):
		return # a car park is nobody's park
	var origin: Vector2i = s["origin"] as Vector2i
	var sz: Vector2i = s["size"] as Vector2i
	var def: Dictionary = get_def(str(s["def_id"]))
	var r: int = int(s["radius_tiles"])
	var is_bad: bool = def.has("bad_bonus")
	if is_bad:
		r = int(def.get("bad_radius", 6))
		park_bonus = float(def["bad_bonus"])
	else:
		park_bonus = (float(def.get("bonus", park_bonus)) + Extensions.extra(s, "bonus")) * (MegaEffects.fit(s) if def.has("stages") else 1.0)
		for py: int in range(0, sz.y, 3):
			for px: int in range(0, sz.x, 3):
				park_tiles_out.append(origin + Vector2i(px, py))
	origin += (sz - Vector2i.ONE) / 2
	var out: PackedFloat32Array = park_layer.raw_floats()
	for dy: int in range(-r, r + 1):
		var ny: int = origin.y + dy
		if ny < 0 or ny >= height:
			continue
		for dx: int in range(-r, r + 1):
			var nx: int = origin.x + dx
			if nx < 0 or nx >= width:
				continue
			var d: float = sqrt(float(dx * dx + dy * dy))
			if d <= float(r):
				var val: float = park_bonus * (1.0 - d / float(r + 1))
				var idx: int = ny * width + nx
				if is_bad:
					out[idx] += val
				else:
					out[idx] = maxf(out[idx], val)


## An abandoned mega project site lowers the land value around it (added to the bad-neighbour layer).
func _blight_around(s: Dictionary, park_layer: GridLayer) -> void:
	var sz: Vector2i = s["size"] as Vector2i
	var centre: Vector2i = (s["origin"] as Vector2i) + (sz - Vector2i.ONE) / 2
	var r: int = MegaEffects.BLIGHT_RADIUS + maxi(sz.x, sz.y) / 2
	var out: PackedFloat32Array = park_layer.raw_floats()
	for dy: int in range(-r, r + 1):
		var ny: int = centre.y + dy
		if ny < 0 or ny >= height:
			continue
		for dx: int in range(-r, r + 1):
			var nx: int = centre.x + dx
			if nx < 0 or nx >= width:
				continue
			var d: float = sqrt(float(dx * dx + dy * dy))
			if d <= float(r):
				out[ny * width + nx] += MegaEffects.BLIGHT * (1.0 - d / float(r + 1))


## How far a station, school or hospital reaches, in tiles. Money makes the circle bigger or smaller.
static func reach(radius_tiles: int, level: float) -> int:
	return maxi(1, roundi(float(radius_tiles) * (0.5 + 0.5 * level)))


## A service covers a circle, as in SimCity 4. It still needs a road beside it, so that its people can get out.
func _apply_road_service(s: Dictionary, world: SimWorld, out_layer: GridLayer) -> void:
	var job: Dictionary = _service_job(s, world)
	if not job.is_empty():
		_service_rows(job, world, out_layer, height)


## Everything about one station's circle that is worked out before covering it. Empty when it covers nothing.
func _service_job(s: Dictionary, world: SimWorld) -> Dictionary:
	if s.has("broken") or s.has("unfinished"):
		return {} # hit by a disaster, waiting for the repair crew
	var origin: Vector2i = s["origin"] as Vector2i
	var sz: Vector2i = s["size"] as Vector2i
	if not _beside_road(world, origin, sz, str(s["category"])):
		return {}
	var level: float = world.budget.get_funding(str(s["category"]))
	var radius: int = reach(int(s["radius_tiles"]), level)
	radius = maxi(1, roundi(float(radius) * strength(s)))
	var cap: int = maxi(1, roundi(float(int(s["capacity"])) * level * strength(s)))
	var far: Vector2i = origin + sz - Vector2i.ONE
	var x0: int = maxi(0, origin.x - radius)
	var x1: int = mini(width - 1, far.x + radius)
	var y0: int = maxi(0, origin.y - radius)
	var y1: int = mini(height - 1, far.y + radius)

	# Everyone living inside the circle shares the places there are.
	_stamp_id += 1
	var stamp: int = _stamp_id
	var tile_to_bld: PackedInt32Array = world.tile_to_building
	var blds: Dictionary = world.buildings
	var need_bids: int = world.get_next_building_id() + 1
	if _seen_bid_stamp.size() < need_bids:
		_seen_bid_stamp.resize(maxi(need_bids, _seen_bid_stamp.size() * 2 + 256))
	var r2: int = radius * radius
	var served_pop: int = 0
	for y: int in range(y0, y1 + 1):
		var dy: int = maxi(0, maxi(origin.y - y, y - far.y))
		var row: int = y * width
		for x: int in range(x0, x1 + 1):
			var dx: int = maxi(0, maxi(origin.x - x, x - far.x))
			if dx * dx + dy * dy > r2:
				continue
			var bid: int = tile_to_bld[row + x]
			if bid >= 0 and _seen_bid_stamp[bid] != stamp and blds.has(bid):
				_seen_bid_stamp[bid] = stamp
				var b: Dictionary = blds[bid] as Dictionary
				if not bool(b.get("abandoned", false)):
					served_pop += int(b.get("residents", 0))

	var cap_scale: float = minf(1.0, float(cap) / float(served_pop)) if served_pop > cap else 1.0
	var cov_scale: float = 255.0 * cap_scale
	var fade: float = cov_scale / float(radius + 1)
	# Police, fire and health have to drive there: far or jammed streets get less.
	var drive: bool = ResponseTimes.KINDS.has(str(s["category"]))
	var door: Vector2i = Vector2i(-1, -1)
	if drive:
		door = world.traffic.road_beside(world, origin, sz)
		drive = door.x >= 0
	return {"category": str(s["category"]), "y": y0, "y1": y1, "x0": x0, "x1": x1, "wide": x1 - x0 + 1, "origin": origin, "far": far,
			"r2": r2, "scale": cov_scale, "fade": fade, "drive": drive, "door": door}


## Covers the circle's rows up to before `until`. True when the last row is done.
func _service_rows(job: Dictionary, world: SimWorld, out_layer: GridLayer, until: int) -> bool:
	var origin: Vector2i = job["origin"] as Vector2i
	var far: Vector2i = job["far"] as Vector2i
	var x0: int = int(job["x0"])
	var x1: int = int(job["x1"])
	var r2: int = int(job["r2"])
	var cov_scale: float = float(job["scale"])
	var fade: float = float(job["fade"])
	var drive: bool = bool(job["drive"])
	# Asked afresh each time: roads and traffic may have changed since the last rows.
	var call: Array = []
	if drive:
		response.prepare(world)
		call = response.from_station(world, job["door"] as Vector2i)
	var out: PackedFloat32Array = out_layer.raw_floats()
	var end_y: int = mini(until, int(job["y1"]) + 1)
	for y: int in range(int(job["y"]), end_y):
		var dy: int = maxi(0, maxi(origin.y - y, y - far.y))
		var row: int = y * width
		for x: int in range(x0, x1 + 1):
			var dx: int = maxi(0, maxi(origin.x - x, x - far.x))
			var d2: int = dx * dx + dy * dy
			if d2 > r2:
				continue
			var cov: float = cov_scale - fade * sqrt(float(d2))
			if drive and cov > out[row + x]:
				cov *= ResponseTimes.factor(response.to_tile(call, row + x))
			if cov > out[row + x]:
				out[row + x] = cov
	job["y"] = end_y
	return end_y > int(job["y1"])


## Small services (parks, clinics, schools) may also stand beside a pedestrian street; vehicle stations, garbage and landmarks
## need a real road, because their vehicles drive out of the door.
func _beside_road(world: SimWorld, origin: Vector2i, sz: Vector2i, category: String = "") -> bool:
	var road_b: PackedByteArray = world.road_graph.tile_layer.raw_bytes()
	var street_b: PackedByteArray = world.lot_subdivider.street_front if category in ["park", "health", "education"] and sz.x * sz.y <= 9 else PackedByteArray()
	for y: int in range(maxi(0, origin.y - 1), mini(height, origin.y + sz.y + 1)):
		for x: int in range(maxi(0, origin.x - 1), mini(width, origin.x + sz.x + 1)):
			if road_b[y * width + x] != 0 or (not street_b.is_empty() and street_b[y * width + x] != 0):
				return true
	return false


func _staging_layer_for_category(cat: String) -> GridLayer:
	match cat:
		"police":
			return _st_police
		"fire":
			return _st_fire
		"health":
			return _st_health
		"education":
			return _st_education
		_:
			return null


func _layer_for_category(world: SimWorld, cat: String) -> GridLayer:
	match cat:
		"police":
			return world.coverage_police_layer
		"fire":
			return world.coverage_fire_layer
		"health":
			return world.coverage_health_layer
		"education":
			return world.coverage_education_layer
		_:
			return null


func _erase_service(sid: int) -> void:
	if not service_buildings.has(sid):
		return
	var s: Dictionary = service_buildings[sid] as Dictionary
	var origin: Vector2i = s["origin"] as Vector2i
	var sz: Vector2i = s["size"] as Vector2i
	for y: int in range(origin.y, origin.y + sz.y):
		for x: int in range(origin.x, origin.x + sz.x):
			if tile_to_service[y * width + x] == sid:
				tile_to_service[y * width + x] = -1
	Extensions.release_tiles(s, tile_to_service, width)
	service_buildings.erase(sid)
