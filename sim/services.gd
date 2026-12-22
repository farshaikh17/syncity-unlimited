class_name ServicesSystem
extends RefCounted
## Road-network service coverage (police, fire, health, education) and parks (§10).

const DEFAULT_PATH: String = "res://data/services.json"

var width: int
var height: int
var defs: Dictionary = {}
var service_buildings: Dictionary = {} # int sid -> Dictionary
var tile_to_service: PackedInt32Array = PackedInt32Array()
var _next_sid: int = 1


func _init(p_width: int = 256, p_height: int = 256, path: String = DEFAULT_PATH) -> void:
	width = maxi(1, p_width)
	height = maxi(1, p_height)
	tile_to_service.resize(width * height)
	tile_to_service.fill(-1)
	_load_defs(path)


func _load_defs(path: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Failed to open services data: %s" % path)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		defs = parsed as Dictionary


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
				_erase_service(sid)
				changed = true
	return changed


func total_upkeep() -> int:
	var total: int = 0
	for s_v: Variant in service_buildings.values():
		total += int((s_v as Dictionary).get("upkeep", 0))
	return total


func get_next_id() -> int:
	return _next_sid


func set_next_id(val: int) -> void:
	_next_sid = val


func recompute(world: SimWorld) -> void:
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
		if cat == "park":
			_apply_park(s, world, park_bonus)
		else:
			var layer: GridLayer = _layer_for_category(world, cat)
			if layer != null:
				_apply_road_service(s, world, layer)


func _apply_park(s: Dictionary, world: SimWorld, park_bonus: float) -> void:
	var origin: Vector2i = s["origin"] as Vector2i
	var r: int = int(s["radius_tiles"])
	world.park_tiles.append(origin)
	var out: PackedFloat32Array = world.park_layer.raw_floats()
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
				out[idx] = maxf(out[idx], val)


func _apply_road_service(s: Dictionary, world: SimWorld, out_layer: GridLayer) -> void:
	var origin: Vector2i = s["origin"] as Vector2i
	var sz: Vector2i = s["size"] as Vector2i
	var radius: int = maxi(1, int(s["radius_tiles"]))
	var cap: int = maxi(1, int(s["capacity"]))

	var dist_map: Dictionary = {} # Vector2i road_tile -> int distance
	var queue: Array[Vector2i] = []
	for y: int in range(origin.y - 1, origin.y + sz.y + 1):
		for x: int in range(origin.x - 1, origin.x + sz.x + 1):
			var pt: Vector2i = Vector2i(x, y)
			if world.road_graph.has_road(pt) and not dist_map.has(pt):
				dist_map[pt] = 0
				queue.append(pt)

	var head: int = 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		var d: int = int(dist_map[cur])
		if d >= radius:
			continue
		for dir: Vector2i in RoadGraph.DIRS:
			var nxt: Vector2i = cur + dir
			if world.road_graph.has_road(nxt) and not dist_map.has(nxt):
				dist_map[nxt] = d + 1
				queue.append(nxt)

	if dist_map.is_empty():
		return

	# Compute served population from buildings whose lot road_tile (or adjacent road) is covered.
	var served_pop: int = 0
	var covered_buildings: Array[Dictionary] = []
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		var lid: int = int(b.get("lot_id", -1))
		var r_tile: Vector2i = Vector2i(-1, -1)
		if world.lot_subdivider.lots.has(lid):
			r_tile = world.lot_subdivider.lots[lid]["road_tile"] as Vector2i
		if not dist_map.has(r_tile):
			r_tile = _find_building_adjacent_road(b, dist_map)
		if dist_map.has(r_tile):
			covered_buildings.append(b)
			served_pop += int(b.get("residents", 0))

	var cap_scale: float = minf(1.0, float(cap) / float(served_pop)) if served_pop > cap else 1.0
	var out: PackedFloat32Array = out_layer.raw_floats()

	for rt_v: Variant in dist_map.keys():
		var rt: Vector2i = rt_v as Vector2i
		var d: int = int(dist_map[rt])
		var cov: float = maxf(0.0, 255.0 * (1.0 - float(d) / float(radius + 1)) * cap_scale)
		_paint_cov(out, rt.x, rt.y, cov)
		for dir: Vector2i in RoadGraph.DIRS:
			var adj: Vector2i = rt + dir
			if adj.x >= 0 and adj.x < width and adj.y >= 0 and adj.y < height and not world.road_graph.has_road(adj):
				_paint_cov(out, adj.x, adj.y, cov)

	for lot_v: Variant in world.lot_subdivider.lots.values():
		var lot: Dictionary = lot_v as Dictionary
		var r_tile: Vector2i = lot["road_tile"] as Vector2i
		if not dist_map.has(r_tile):
			continue
		var d: int = int(dist_map[r_tile])
		var cov: float = maxf(0.0, 255.0 * (1.0 - float(d) / float(radius + 1)) * cap_scale)
		var l_orig: Vector2i = lot["origin"] as Vector2i
		var l_sz: Vector2i = lot["size"] as Vector2i
		for y: int in range(l_orig.y, l_orig.y + l_sz.y):
			for x: int in range(l_orig.x, l_orig.x + l_sz.x):
				_paint_cov(out, x, y, cov)

	for b: Dictionary in covered_buildings:
		var r_tile: Vector2i = _find_building_adjacent_road(b, dist_map)
		if dist_map.has(r_tile):
			var d: int = int(dist_map[r_tile])
			var cov: float = maxf(0.0, 255.0 * (1.0 - float(d) / float(radius + 1)) * cap_scale)
			var bo: Vector2i = b["origin"] as Vector2i
			var bs: Vector2i = b["size"] as Vector2i
			for y: int in range(bo.y, bo.y + bs.y):
				for x: int in range(bo.x, bo.x + bs.x):
					_paint_cov(out, x, y, cov)


func _find_building_adjacent_road(b: Dictionary, dist_map: Dictionary) -> Vector2i:
	var bo: Vector2i = b["origin"] as Vector2i
	var bs: Vector2i = b["size"] as Vector2i
	for y: int in range(bo.y - 1, bo.y + bs.y + 1):
		for x: int in range(bo.x - 1, bo.x + bs.x + 1):
			var pt: Vector2i = Vector2i(x, y)
			if dist_map.has(pt):
				return pt
	return Vector2i(-1, -1)


func _paint_cov(out: PackedFloat32Array, x: int, y: int, cov: float) -> void:
	var idx: int = y * width + x
	out[idx] = maxf(out[idx], cov)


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
	service_buildings.erase(sid)
