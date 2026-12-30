class_name ServicesSystem
extends RefCounted
## Service coverage (police, fire, health, education: a circle round each building) and parks (§10).

const DEFAULT_PATH: String = "res://data/services.json"

const INSTANT_SERVICES: int = 8
const PLACE_FAILED: int = -999999999

var width: int
var height: int
var defs: Dictionary = {}
var service_buildings: Dictionary = {} # int sid -> Dictionary
var tile_to_service: PackedInt32Array = PackedInt32Array()
var _next_sid: int = 1
var _stamp_id: int = 0
var _seen_bid_stamp: PackedInt32Array = PackedInt32Array()
var dirty: bool = true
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
		defs = ModLoader.changed("services", parsed) as Dictionary


func has_def(def_id: String) -> bool:
	return defs.has(def_id)


func get_def(def_id: String) -> Dictionary:
	return defs.get(def_id, {}) as Dictionary


func place_service(tile: Vector2i, def_id: String, world: SimWorld) -> int:
	if not defs.has(def_id):
		return PLACE_FAILED
	var def: Dictionary = get_def(def_id)
	var cost: int = int(def.get("cost", 0))
	if cost > 0 and world.funds < cost:
		return PLACE_FAILED
	var sz_arr: Array = def.get("size", [1, 1]) as Array
	var sz: Vector2i = Vector2i(int(sz_arr[0]), int(sz_arr[1]))
	if tile.x < 0 or tile.y < 0 or tile.x + sz.x > width or tile.y + sz.y > height:
		return PLACE_FAILED

	for y: int in range(tile.y, tile.y + sz.y):
		for x: int in range(tile.x, tile.x + sz.x):
			if world.terrain.is_water_tile(x, y) or world.road_graph.has_road(Vector2i(x, y)):
				return PLACE_FAILED
			if world.tile_to_building[y * width + x] >= 0 or world.utilities.tile_to_utility[y * width + x] >= 0 or tile_to_service[y * width + x] >= 0:
				return PLACE_FAILED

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
	if def.has("stages"):
		# A mega project is only a site until its stages are paid for and built.
		var site: Dictionary = service_buildings[sid] as Dictionary
		site["stage"] = 0
		site["months_left"] = 0
		site["unfinished"] = true
		site["upkeep"] = 0
	if def.has("upgrades"):
		var bld: Dictionary = service_buildings[sid] as Dictionary
		bld["upgrades"] = []
		bld["upgrade_level"] = 0
	dirty = true
	return cost


func place_park_area(park: ParkArea, world: SimWorld) -> int:
	if park == null:
		return PLACE_FAILED
	var rect: Rect2i = park.tiles
	if rect.position.x < 0 or rect.position.y < 0 or rect.end.x > width or rect.end.y > height:
		return PLACE_FAILED
	var cfg: Dictionary = ParkRecreation.config()
	var tile_cost: int = ParkRecreation.tile_cost(cfg)
	var cost: int = rect.size.x * rect.size.y * tile_cost
	if cost > 0 and world.funds < cost:
		return PLACE_FAILED

	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			if world.terrain.is_water_tile(x, y) or world.road_graph.has_road(Vector2i(x, y)):
				return PLACE_FAILED
			if world.tile_to_building[y * width + x] >= 0 or world.utilities.tile_to_utility[y * width + x] >= 0 or tile_to_service[y * width + x] >= 0:
				return PLACE_FAILED

	var sid: int = _next_sid
	_next_sid += 1
	var prof: Dictionary = ParkRecreation.profile(park, cfg)
	var cap: Dictionary = prof.get("capacity", {}) as Dictionary
	var upkeep: int = maxi(2, roundi(float(rect.size.x * rect.size.y) * 0.5))
	service_buildings[sid] = {
		"id": sid,
		"def_id": "custom_park",
		"name": "City Park",
		"category": "park",
		"origin": rect.position,
		"size": rect.size,
		"radius_tiles": int(prof.get("reach", 6)),
		"capacity": 0,
		"upkeep": upkeep,
		"child_play_places": float(cap.get("children", 0.0)),
		"adult_leisure_places": float(cap.get("adults", 0.0)),
		"quiet_park_places": float(cap.get("elderly", 0.0)),
		"park_area": park.to_dict(),
	}
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			tile_to_service[y * width + x] = sid
			if int(world.zone_layer.get_value(x, y)) != Zones.Type.NONE:
				world.zone_layer.set_value(x, y, float(Zones.Type.NONE))
	dirty = true
	return cost


func edit_park(sid: int, op: String, params: Dictionary, world: SimWorld) -> bool:
	if not service_buildings.has(sid):
		return false
	var s: Dictionary = service_buildings[sid] as Dictionary
	if not s.has("park_area"):
		return false
	var park: ParkArea = ParkArea.from_dict(s["park_area"] as Dictionary)
	if park == null:
		return false
	var cfg: Dictionary = ParkRecreation.config()
	match op:
		"add":
			var kind: String = str(params.get("kind", params.get("feature_id", "")))
			var pos: Vector2 = params.get("position", Vector2.ZERO) as Vector2
			var fid: int = park.add_feature(kind, pos)
			if fid < 0:
				world.last_action_error = "Cannot place feature here."
				return false
		"move":
			var fid: int = int(params.get("id", params.get("index", -1)))
			var pos: Vector2 = params.get("position", Vector2.ZERO) as Vector2
			if not park.move_feature(fid, pos):
				world.last_action_error = "Cannot move feature to this position."
				return false
		"upgrade":
			var fid: int = int(params.get("id", params.get("index", -1)))
			if not park.features.has(fid):
				return false
			if not park.upgrade_feature(fid):
				world.last_action_error = "Feature is already at maximum upgrade."
				return false
		"remove":
			var fid: int = int(params.get("id", params.get("index", -1)))
			if not park.remove_feature(fid):
				return false
		_:
			return false

	s["park_area"] = park.to_dict()
	var prof: Dictionary = ParkRecreation.profile(park, cfg)
	var cap: Dictionary = prof.get("capacity", {}) as Dictionary
	s["radius_tiles"] = int(prof.get("reach", s.get("radius_tiles", 6)))
	s["child_play_places"] = float(cap.get("children", 0.0))
	s["adult_leisure_places"] = float(cap.get("adults", 0.0))
	s["quiet_park_places"] = float(cap.get("elderly", 0.0))
	dirty = true
	return true


func get_next_upgrade(sid: int) -> Dictionary:
	if not service_buildings.has(sid):
		return {}
	var s: Dictionary = service_buildings[sid] as Dictionary
	var def: Dictionary = get_def(str(s["def_id"]))
	var ups: Array = def.get("upgrades", []) as Array
	var cur_level: int = int(s.get("upgrade_level", 0))
	if cur_level >= ups.size():
		return {}
	return ups[cur_level] as Dictionary


func can_upgrade(sid: int) -> Dictionary:
	if not service_buildings.has(sid):
		return {"ok": false, "reason": "No such service building"}
	var s: Dictionary = service_buildings[sid] as Dictionary
	var def: Dictionary = get_def(str(s["def_id"]))
	if not def.has("upgrades"):
		return {"ok": false, "reason": "Building has no upgrades"}
	var next_up: Dictionary = get_next_upgrade(sid)
	if next_up.is_empty():
		return {"ok": false, "reason": "Building is fully upgraded"}
	return {"ok": true, "upgrade": next_up, "cost": int(next_up.get("cost", 0))}


func upgrade_building(sid: int, world: SimWorld) -> bool:
	var check: Dictionary = can_upgrade(sid)
	if not bool(check.get("ok", false)):
		world.last_action_error = str(check.get("reason", "Cannot upgrade"))
		return false
	var cost: int = int(check.get("cost", 0))
	if cost > 0 and world.funds < cost:
		world.last_action_error = "Not enough funds to upgrade ($%d needed)" % cost
		return false
	if cost > 0:
		world.funds -= cost
	var s: Dictionary = service_buildings[sid] as Dictionary
	var up: Dictionary = check["upgrade"] as Dictionary
	var up_id: String = str(up.get("id", ""))
	var cur_ups: Array = (s.get("upgrades", []) as Array).duplicate()
	cur_ups.append(up_id)
	s["upgrades"] = cur_ups
	s["upgrade_level"] = int(s.get("upgrade_level", 0)) + 1
	if up.has("name"):
		s["name"] = str(up["name"])
	if up.has("capacity"):
		s["capacity"] = int(up["capacity"])
	if up.has("upkeep"):
		s["upkeep"] = int(s.get("upkeep", 0)) + int(up["upkeep"])
	if up.has("radius_tiles"):
		s["radius_tiles"] = int(up["radius_tiles"])
	if up.has("bonus"):
		s["bonus"] = int(up["bonus"])
	if up.has("attraction"):
		s["attraction"] = int(up["attraction"])
	if up.has("trade_capacity"):
		s["trade_capacity"] = int(up["trade_capacity"])
	if bool(up.get("car_ferry", false)):
		s["car_ferry"] = true
	dirty = true
	world.traffic.dirty = true
	world.services_changed.emit()
	return true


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
		var take: int = mini(remaining, maxi(0, limit - used))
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
		var cat: String = str((s_v as Dictionary)["category"])
		if category.is_empty() or cat == category or (category == "park" and cat == "landmark"):
			total += int((s_v as Dictionary).get("upkeep", 0))
	return total


## Sums a number from the definitions of everything that is built, such as "garbage" or "demand_c".
func sum_bonus(field: String) -> float:
	var total: float = 0.0
	for s_v: Variant in service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if s.has("broken") or s.has("unfinished"):
			continue
		total += float(get_def(str(s["def_id"])).get(field, 0.0)) + Extensions.extra(s, field)
		if s.has("park_area"):
			total += _custom_park_places(s, field)
	return total


func _custom_park_places(s: Dictionary, field: String) -> float:
	if field != "child_play_places" and field != "adult_leisure_places" and field != "quiet_park_places":
		return 0.0
	if s.has(field):
		return float(s[field])
	var p_area: ParkArea = ParkArea.from_dict(s["park_area"] as Dictionary)
	if p_area == null:
		return 0.0
	var p_cfg: Dictionary = ParkRecreation.config()
	var prof: Dictionary = ParkRecreation.profile(p_area, p_cfg)
	var cap: Dictionary = prof.get("capacity", {}) as Dictionary
	match field:
		"child_play_places":
			return float(cap.get("children", 0.0))
		"adult_leisure_places":
			return float(cap.get("adults", 0.0))
		"quiet_park_places":
			return float(cap.get("elderly", 0.0))
	return 0.0


func get_park_recreation_report(world: SimWorld) -> Dictionary:
	var p_cfg: Dictionary = ParkRecreation.config()
	var profiles: Array[Dictionary] = []
	for s_v: Variant in service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if s.has("broken") or s.has("unfinished"):
			continue
		if s.has("park_area"):
			var p_area: ParkArea = ParkArea.from_dict(s["park_area"] as Dictionary)
			if p_area != null:
				profiles.append(ParkRecreation.profile(p_area, p_cfg))
		elif str(s.get("category", "")) in ["park", "landmark"]:
			var def: Dictionary = get_def(str(s["def_id"]))
			var origin: Vector2i = s["origin"] as Vector2i
			var sz: Vector2i = s["size"] as Vector2i
			var cap: Dictionary = {
				"children": float(def.get("child_play_places", 0.0)),
				"adults": float(def.get("adult_leisure_places", 0.0)),
				"elderly": float(def.get("quiet_park_places", 0.0)),
			}
			if cap["children"] > 0.0 or cap["adults"] > 0.0 or cap["elderly"] > 0.0:
				profiles.append({"tiles": Rect2i(origin, sz), "reach": int(s.get("radius_tiles", 6)), "capacity": cap})

	var homes: Array[Dictionary] = []
	var tuning_rates: Dictionary = {
		"children": float(world.aging._cfg.get("children_play_places_per_child", 0.25)),
		"adults": float(world.aging._cfg.get("adult_leisure_places_per_adult", 0.1)),
		"elderly": float(world.aging._cfg.get("quiet_park_places_per_elder", 0.25)),
	}
	var blds: Dictionary = world.buildings
	for b_v: Variant in blds.values():
		var b: Dictionary = b_v as Dictionary
		if int(b.get("zone_cat", 0)) != Zones.Category.RESIDENTIAL or bool(b.get("abandoned", false)):
			continue
		var origin: Vector2i = b["origin"] as Vector2i
		var bid: int = int(b["id"])
		var mix: Dictionary = world.aging.ages.get(bid, world.aging.split_residents(int(b.get("residents", 0))))
		var did: int = world.wide.districts.district_at(origin)
		var dname: String = str((world.wide.districts.districts[did] as Dictionary)["name"]) if (did != 0 and world.wide.districts.districts.has(did)) else "City"
		homes.append({"tile": origin, "district": dname, "mix": mix})

	var dist_report: Dictionary = ParkRecreation.report(profiles, homes, tuning_rates)
	var underserved: Array[Dictionary] = []
	var totals: Dictionary = {"children": {"demand": 0.0, "served": 0.0, "shortfall": 0.0},
		"adults": {"demand": 0.0, "served": 0.0, "shortfall": 0.0},
		"elderly": {"demand": 0.0, "served": 0.0, "shortfall": 0.0}}

	for dname: String in dist_report:
		var d_data: Dictionary = dist_report[dname] as Dictionary
		for grp: String in ParkRecreation.GROUPS:
			var row: Dictionary = d_data[grp] as Dictionary
			totals[grp]["demand"] += float(row["demand"])
			totals[grp]["served"] += float(row["served"])
			if float(row["shortfall"]) > 0.25 and float(row["demand"]) > 0.0:
				underserved.append({
					"district": dname,
					"group": grp,
					"shortfall": float(row["shortfall"]),
					"demand": float(row["demand"]),
					"served": float(row["served"]),
				})
	for grp: String in ParkRecreation.GROUPS:
		var tot: Dictionary = totals[grp] as Dictionary
		tot["shortfall"] = 1.0 - float(tot["served"]) / float(tot["demand"]) if float(tot["demand"]) > 0.0 else 0.0

	return {
		"districts": dist_report,
		"underserved": underserved,
		"totals": totals,
	}


## School, college and hospital places in the whole city at the current funding.
func count_places(budget: BudgetSystem) -> Dictionary:
	return {
		"high_places": roundi(sum_bonus("high_places") * budget.get_funding("education")),
		"college_places": roundi(sum_bonus("college_places") * budget.get_funding("education")),
		"hospital_places": roundi(sum_bonus("hospital_places") * budget.get_funding("health")),
	}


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
	if _slice_sids.is_empty():
		_finish_staged_recompute(world)
	return true


func step_recompute(world: SimWorld, parts: int = 1) -> bool:
	if not _slice_active:
		return false
	var park_bonus: float = float((world.tuning.get("land_value", {}) as Dictionary).get("park_bonus", 30.0))
	var end_i: int = mini(_slice_idx + ceili(float(_slice_per_tick) / float(parts)), _slice_sids.size())
	while _slice_idx < end_i:
		var sid: int = _slice_sids[_slice_idx]
		_slice_idx += 1
		if not service_buildings.has(sid):
			continue
		var s: Dictionary = service_buildings[sid] as Dictionary
		var cat: String = str(s["category"])
		if _affects_land_value(s, cat):
			_apply_park_to(s, _st_park, _st_park_tiles, park_bonus)
		else:
			var layer: GridLayer = _staging_layer_for_category(cat)
			if layer != null:
				_apply_road_service(s, world, layer)
	if _slice_idx >= _slice_sids.size():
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
		return # a building site is no sight yet
	if get_def(str(s["def_id"])).has("parking_spaces"):
		return # a car park is nobody's park
	var origin: Vector2i = s["origin"] as Vector2i
	var sz: Vector2i = s["size"] as Vector2i
	var def: Dictionary = get_def(str(s["def_id"]))
	if s.has("park_area"):
		var p_area: ParkArea = ParkArea.from_dict(s["park_area"] as Dictionary)
		if p_area != null:
			for py: int in range(sz.y):
				for px: int in range(sz.x):
					park_tiles_out.append(origin + Vector2i(px, py))
			var p_cfg: Dictionary = ParkRecreation.config()
			var p_prof: Dictionary = ParkRecreation.profile(p_area, p_cfg)
			var r_area: int = int(p_prof.get("reach", s.get("radius_tiles", 6)))
			var bonus_val: float = float(def.get("bonus", park_bonus))
			var out_custom: PackedFloat32Array = park_layer.raw_floats()
			var p_rect: Rect2i = p_area.tiles
			var x0: int = maxi(0, p_rect.position.x - r_area)
			var x1: int = mini(width - 1, p_rect.end.x - 1 + r_area)
			var y0: int = maxi(0, p_rect.position.y - r_area)
			var y1: int = mini(height - 1, p_rect.end.y - 1 + r_area)
			for ny: int in range(y0, y1 + 1):
				var dy: int = maxi(0, maxi(p_rect.position.y - ny, ny - (p_rect.end.y - 1)))
				var row: int = ny * width
				for nx: int in range(x0, x1 + 1):
					var dx: int = maxi(0, maxi(p_rect.position.x - nx, nx - (p_rect.end.x - 1)))
					var d: float = sqrt(float(dx * dx + dy * dy))
					if d <= float(r_area):
						var val: float = bonus_val * (1.0 - d / float(r_area + 1))
						out_custom[row + nx] = maxf(out_custom[row + nx], val)
			return
	var r: int = int(s["radius_tiles"])
	var is_bad: bool = def.has("bad_bonus")
	if is_bad:
		r = int(def.get("bad_radius", 6))
		park_bonus = float(def["bad_bonus"])
	else:
		park_bonus = float(def.get("bonus", park_bonus)) + Extensions.extra(s, "bonus")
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


## How far a station, school or hospital reaches, in tiles. Money makes the circle bigger or smaller.
static func reach(radius_tiles: int, level: float) -> int:
	return maxi(1, roundi(float(radius_tiles) * (0.5 + 0.5 * level)))


## A service covers a circle, as in SimCity 4. It still needs a road beside it, so that its people can get out.
func _apply_road_service(s: Dictionary, world: SimWorld, out_layer: GridLayer) -> void:
	if s.has("broken") or s.has("unfinished"):
		return # hit by a disaster, waiting for the repair crew
	var origin: Vector2i = s["origin"] as Vector2i
	var sz: Vector2i = s["size"] as Vector2i
	if not _beside_road(world, origin, sz):
		return
	var level: float = world.budget.get_funding(str(s["category"]))
	var radius: int = reach(int(s["radius_tiles"]), level)
	var cap: int = maxi(1, roundi(float(int(s["capacity"])) * level))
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
	var out: PackedFloat32Array = out_layer.raw_floats()
	for y: int in range(y0, y1 + 1):
		var dy: int = maxi(0, maxi(origin.y - y, y - far.y))
		var row: int = y * width
		for x: int in range(x0, x1 + 1):
			var dx: int = maxi(0, maxi(origin.x - x, x - far.x))
			var d2: int = dx * dx + dy * dy
			if d2 > r2:
				continue
			var cov: float = cov_scale - fade * sqrt(float(d2))
			if cov > out[row + x]:
				out[row + x] = cov


func _beside_road(world: SimWorld, origin: Vector2i, sz: Vector2i) -> bool:
	var road_b: PackedByteArray = world.road_graph.tile_layer.raw_bytes()
	for y: int in range(maxi(0, origin.y - 1), mini(height, origin.y + sz.y + 1)):
		for x: int in range(maxi(0, origin.x - 1), mini(width, origin.x + sz.x + 1)):
			if road_b[y * width + x] != 0:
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

