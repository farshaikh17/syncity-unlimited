class_name ServicesSystem
extends RefCounted
## Road-network service coverage (police, fire, health, education) and parks (§10).

const DEFAULT_PATH: String = "res://data/services.json"

const INSTANT_SERVICES: int = 8

var width: int
var height: int
var defs: Dictionary = {}
var service_buildings: Dictionary = {} # int sid -> Dictionary
var tile_to_service: PackedInt32Array = PackedInt32Array()
var _next_sid: int = 1
var _visited_stamp: PackedInt32Array = PackedInt32Array()
var _dist_arr: PackedInt32Array = PackedInt32Array()
var _stamp_id: int = 0
var _bfs_queue: PackedInt32Array = PackedInt32Array()
var _seen_bid_stamp: PackedInt32Array = PackedInt32Array()
var _seen_lid_stamp: PackedInt32Array = PackedInt32Array()
var dirty: bool = true
var _last_road_count: int = -1
var _last_bld_count: int = -1
var _last_lot_count: int = -1
var _last_srv_count: int = -1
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
var _cov_lots: Array[Dictionary] = []
var _cov_lot_d: PackedInt32Array = PackedInt32Array()
var _cov_direct: Array[Dictionary] = []
var _cov_direct_d: PackedInt32Array = PackedInt32Array()
var _cov_lut: PackedFloat32Array = PackedFloat32Array()


func _init(p_width: int = 256, p_height: int = 256, path: String = DEFAULT_PATH) -> void:
	width = maxi(1, p_width)
	height = maxi(1, p_height)
	var total: int = width * height
	tile_to_service.resize(total)
	tile_to_service.fill(-1)
	_visited_stamp.resize(total)
	_visited_stamp.fill(0)
	_dist_arr.resize(total)
	_dist_arr.fill(-1)
	_bfs_queue.resize(total)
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
	if def.has("stages"):
		# A mega project is only a site until its stages are paid for and built.
		var site: Dictionary = service_buildings[sid] as Dictionary
		site["stage"] = 0
		site["months_left"] = 0
		site["unfinished"] = true
		site["upkeep"] = 0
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
	return total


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
		if cat == "park" or cat == "landmark" or cat == "garbage":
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
	if cat == "park" or cat == "landmark" or cat == "garbage":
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
		if cat == "park" or cat == "landmark" or cat == "garbage":
			_apply_park_to(s, world.park_layer, world.park_tiles, park_bonus)
		else:
			var layer: GridLayer = _layer_for_category(world, cat)
			if layer != null:
				_apply_road_service(s, world, layer)


func _apply_park_to(s: Dictionary, park_layer: GridLayer, park_tiles_out: Array[Vector2i], park_bonus: float) -> void:
	if s.has("unfinished"):
		return # a building site is no sight yet
	var origin: Vector2i = s["origin"] as Vector2i
	var sz: Vector2i = s["size"] as Vector2i
	var def: Dictionary = get_def(str(s["def_id"]))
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


func _apply_road_service(s: Dictionary, world: SimWorld, out_layer: GridLayer) -> void:
	if s.has("broken") or s.has("unfinished"):
		return # hit by a disaster, waiting for the repair crew
	var origin: Vector2i = s["origin"] as Vector2i
	var sz: Vector2i = s["size"] as Vector2i
	var level: float = world.budget.get_funding(str(s["category"]))
	var radius: int = maxi(1, int(s["radius_tiles"]))
	var cap: int = maxi(1, roundi(float(int(s["capacity"])) * level))

	_stamp_id += 1
	var stamp: int = _stamp_id
	var road_b: PackedByteArray = world.road_graph.tile_layer.raw_bytes()
	var queue: PackedInt32Array = _bfs_queue
	var tail: int = 0
	var y_end: int = mini(height, origin.y + sz.y + 1)
	var x_end: int = mini(width, origin.x + sz.x + 1)
	for y: int in range(maxi(0, origin.y - 1), y_end):
		var row_off: int = y * width
		for x: int in range(maxi(0, origin.x - 1), x_end):
			var idx: int = row_off + x
			if road_b[idx] != 0 and _visited_stamp[idx] != stamp:
				_visited_stamp[idx] = stamp
				_dist_arr[idx] = 0
				queue[tail] = idx
				tail += 1

	var head: int = 0
	var w_max: int = width - 1
	var h_max: int = height - 1
	while head < tail:
		var idx: int = queue[head]
		head += 1
		var d: int = _dist_arr[idx]
		if d >= radius:
			continue
		var nd: int = d + 1
		var cx: int = idx % width
		var cy: int = idx / width
		if cx < w_max:
			var nidx: int = idx + 1
			if _visited_stamp[nidx] != stamp and road_b[nidx] != 0:
				_visited_stamp[nidx] = stamp
				_dist_arr[nidx] = nd
				queue[tail] = nidx
				tail += 1
		if cx > 0:
			var nidx: int = idx - 1
			if _visited_stamp[nidx] != stamp and road_b[nidx] != 0:
				_visited_stamp[nidx] = stamp
				_dist_arr[nidx] = nd
				queue[tail] = nidx
				tail += 1
		if cy < h_max:
			var nidx: int = idx + width
			if _visited_stamp[nidx] != stamp and road_b[nidx] != 0:
				_visited_stamp[nidx] = stamp
				_dist_arr[nidx] = nd
				queue[tail] = nidx
				tail += 1
		if cy > 0:
			var nidx: int = idx - width
			if _visited_stamp[nidx] != stamp and road_b[nidx] != 0:
				_visited_stamp[nidx] = stamp
				_dist_arr[nidx] = nd
				queue[tail] = nidx
				tail += 1

	if tail == 0:
		return

	# Compute served population and covered lots in BFS distance order (first visit = minimum distance).
	var served_pop: int = 0
	var covered_lots: Array[Dictionary] = _cov_lots
	var covered_lot_d: PackedInt32Array = _cov_lot_d
	var covered_direct_blds: Array[Dictionary] = _cov_direct
	var covered_direct_d: PackedInt32Array = _cov_direct_d
	covered_lots.clear()
	covered_lot_d.clear()
	covered_direct_blds.clear()
	covered_direct_d.clear()
	var tile_to_lot: PackedInt32Array = world.lot_subdivider.tile_to_lot
	var tile_to_bld: PackedInt32Array = world.tile_to_building
	var lots_dict: Dictionary = world.lot_subdivider.lots
	var blds_dict: Dictionary = world.buildings
	var need_bids: int = world.get_next_building_id() + 1
	if _seen_bid_stamp.size() < need_bids:
		_seen_bid_stamp.resize(maxi(need_bids, _seen_bid_stamp.size() * 2 + 256))
	var need_lids: int = lots_dict.size() + 256
	if _seen_lid_stamp.size() < need_lids:
		_seen_lid_stamp.resize(maxi(need_lids, _seen_lid_stamp.size() * 2 + 256))
	for qi: int in range(tail):
		var idx: int = queue[qi]
		var rd: int = _dist_arr[idx]
		var cx: int = idx % width
		var cy: int = idx / width
		if cx < w_max:
			var nidx: int = idx + 1
			var lid: int = tile_to_lot[nidx]
			if lid >= 0:
				if lid >= _seen_lid_stamp.size():
					_seen_lid_stamp.resize(lid + 256)
				if _seen_lid_stamp[lid] != stamp:
					_seen_lid_stamp[lid] = stamp
					var lot_entry: Dictionary = lots_dict[lid] as Dictionary
					covered_lots.append(lot_entry)
					covered_lot_d.append(rd)
					var bid: int = int(lot_entry.get("building_id", -1))
					if bid >= 0 and _seen_bid_stamp[bid] != stamp and blds_dict.has(bid):
						_seen_bid_stamp[bid] = stamp
						var b_entry: Dictionary = blds_dict[bid] as Dictionary
						if not bool(b_entry.get("abandoned", false)):
							served_pop += int(b_entry.get("residents", 0))
			else:
				var direct_bid: int = tile_to_bld[nidx]
				if direct_bid >= 0 and _seen_bid_stamp[direct_bid] != stamp and blds_dict.has(direct_bid):
					_seen_bid_stamp[direct_bid] = stamp
					var db: Dictionary = blds_dict[direct_bid] as Dictionary
					covered_direct_blds.append(db)
					covered_direct_d.append(rd)
					if not bool(db.get("abandoned", false)):
						served_pop += int(db.get("residents", 0))
		if cx > 0:
			var nidx: int = idx - 1
			var lid: int = tile_to_lot[nidx]
			if lid >= 0:
				if lid >= _seen_lid_stamp.size():
					_seen_lid_stamp.resize(lid + 256)
				if _seen_lid_stamp[lid] != stamp:
					_seen_lid_stamp[lid] = stamp
					var lot_entry: Dictionary = lots_dict[lid] as Dictionary
					covered_lots.append(lot_entry)
					covered_lot_d.append(rd)
					var bid: int = int(lot_entry.get("building_id", -1))
					if bid >= 0 and _seen_bid_stamp[bid] != stamp and blds_dict.has(bid):
						_seen_bid_stamp[bid] = stamp
						var b_entry: Dictionary = blds_dict[bid] as Dictionary
						if not bool(b_entry.get("abandoned", false)):
							served_pop += int(b_entry.get("residents", 0))
			else:
				var direct_bid: int = tile_to_bld[nidx]
				if direct_bid >= 0 and _seen_bid_stamp[direct_bid] != stamp and blds_dict.has(direct_bid):
					_seen_bid_stamp[direct_bid] = stamp
					var db: Dictionary = blds_dict[direct_bid] as Dictionary
					covered_direct_blds.append(db)
					covered_direct_d.append(rd)
					if not bool(db.get("abandoned", false)):
						served_pop += int(db.get("residents", 0))
		if cy < h_max:
			var nidx: int = idx + width
			var lid: int = tile_to_lot[nidx]
			if lid >= 0:
				if lid >= _seen_lid_stamp.size():
					_seen_lid_stamp.resize(lid + 256)
				if _seen_lid_stamp[lid] != stamp:
					_seen_lid_stamp[lid] = stamp
					var lot_entry: Dictionary = lots_dict[lid] as Dictionary
					covered_lots.append(lot_entry)
					covered_lot_d.append(rd)
					var bid: int = int(lot_entry.get("building_id", -1))
					if bid >= 0 and _seen_bid_stamp[bid] != stamp and blds_dict.has(bid):
						_seen_bid_stamp[bid] = stamp
						var b_entry: Dictionary = blds_dict[bid] as Dictionary
						if not bool(b_entry.get("abandoned", false)):
							served_pop += int(b_entry.get("residents", 0))
			else:
				var direct_bid: int = tile_to_bld[nidx]
				if direct_bid >= 0 and _seen_bid_stamp[direct_bid] != stamp and blds_dict.has(direct_bid):
					_seen_bid_stamp[direct_bid] = stamp
					var db: Dictionary = blds_dict[direct_bid] as Dictionary
					covered_direct_blds.append(db)
					covered_direct_d.append(rd)
					if not bool(db.get("abandoned", false)):
						served_pop += int(db.get("residents", 0))
		if cy > 0:
			var nidx: int = idx - width
			var lid: int = tile_to_lot[nidx]
			if lid >= 0:
				if lid >= _seen_lid_stamp.size():
					_seen_lid_stamp.resize(lid + 256)
				if _seen_lid_stamp[lid] != stamp:
					_seen_lid_stamp[lid] = stamp
					var lot_entry: Dictionary = lots_dict[lid] as Dictionary
					covered_lots.append(lot_entry)
					covered_lot_d.append(rd)
					var bid: int = int(lot_entry.get("building_id", -1))
					if bid >= 0 and _seen_bid_stamp[bid] != stamp and blds_dict.has(bid):
						_seen_bid_stamp[bid] = stamp
						var b_entry: Dictionary = blds_dict[bid] as Dictionary
						if not bool(b_entry.get("abandoned", false)):
							served_pop += int(b_entry.get("residents", 0))
			else:
				var direct_bid: int = tile_to_bld[nidx]
				if direct_bid >= 0 and _seen_bid_stamp[direct_bid] != stamp and blds_dict.has(direct_bid):
					_seen_bid_stamp[direct_bid] = stamp
					var db: Dictionary = blds_dict[direct_bid] as Dictionary
					covered_direct_blds.append(db)
					covered_direct_d.append(rd)
					if not bool(db.get("abandoned", false)):
						served_pop += int(db.get("residents", 0))

	var cap_scale: float = minf(1.0, float(cap) / float(served_pop)) if served_pop > cap else 1.0
	var out: PackedFloat32Array = out_layer.raw_floats()
	# Money below the full budget weakens the service everywhere; more than full only adds capacity.
	var cov_scale: float = 255.0 * cap_scale * minf(1.0, level)
	var rad_div: float = float(radius + 1)
	var cov_lut: PackedFloat32Array = _cov_lut
	if cov_lut.size() < radius + 1:
		cov_lut.resize(radius + 1)
	for di: int in range(radius + 1):
		cov_lut[di] = maxf(0.0, (1.0 - float(di) / rad_div) * cov_scale)

	for qi: int in range(tail):
		var idx: int = queue[qi]
		var cov: float = cov_lut[_dist_arr[idx]]
		if cov > out[idx]:
			out[idx] = cov
		var cx: int = idx % width
		var cy: int = idx / width
		if cx < w_max:
			var nidx: int = idx + 1
			if road_b[nidx] == 0 and cov > out[nidx]: out[nidx] = cov
		if cx > 0:
			var nidx: int = idx - 1
			if road_b[nidx] == 0 and cov > out[nidx]: out[nidx] = cov
		if cy < h_max:
			var nidx: int = idx + width
			if road_b[nidx] == 0 and cov > out[nidx]: out[nidx] = cov
		if cy > 0:
			var nidx: int = idx - width
			if road_b[nidx] == 0 and cov > out[nidx]: out[nidx] = cov

	for li: int in range(covered_lots.size()):
		var lot: Dictionary = covered_lots[li]
		var cov: float = cov_lut[covered_lot_d[li]]
		var l_orig: Vector2i = lot["origin"] as Vector2i
		var l_sz: Vector2i = lot["size"] as Vector2i
		for y: int in range(l_orig.y, l_orig.y + l_sz.y):
			var r_off: int = y * width
			for x: int in range(l_orig.x, l_orig.x + l_sz.x):
				var pidx: int = r_off + x
				if cov > out[pidx]:
					out[pidx] = cov

	for bi: int in range(covered_direct_blds.size()):
		var b: Dictionary = covered_direct_blds[bi]
		var cov: float = cov_lut[covered_direct_d[bi]]
		var bo: Vector2i = b["origin"] as Vector2i
		var bs: Vector2i = b["size"] as Vector2i
		for y: int in range(bo.y, bo.y + bs.y):
			var r_off: int = y * width
			for x: int in range(bo.x, bo.x + bs.x):
				var pidx: int = r_off + x
				if cov > out[pidx]:
					out[pidx] = cov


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
