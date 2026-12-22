class_name LotSubdivider
extends RefCounted
## Subdivides zoned tiles into 1x1..4x4 lots anchored to adjacent road frontage.

var width: int
var height: int
var lots: Dictionary = {} # int lot_id -> Dictionary
var tile_to_lot: PackedInt32Array = PackedInt32Array()
var _next_lot_id: int = 1


func _init(p_width: int = 256, p_height: int = 256) -> void:
	width = maxi(1, p_width)
	height = maxi(1, p_height)
	tile_to_lot.resize(width * height)
	tile_to_lot.fill(-1)


func get_lot_at(tx: int, ty: int) -> Dictionary:
	if tx < 0 or tx >= width or ty < 0 or ty >= height:
		return {}
	var lid: int = tile_to_lot[ty * width + tx]
	return lots.get(lid, {}) as Dictionary


func lot_touches_road(lot: Dictionary, road_graph: RoadGraph) -> bool:
	var origin: Vector2i = lot["origin"] as Vector2i
	var size: Vector2i = lot["size"] as Vector2i
	for x: int in range(origin.x, origin.x + size.x):
		if road_graph.has_road(Vector2i(x, origin.y - 1)) or road_graph.has_road(Vector2i(x, origin.y + size.y)):
			return true
	for y: int in range(origin.y, origin.y + size.y):
		if road_graph.has_road(Vector2i(origin.x - 1, y)) or road_graph.has_road(Vector2i(origin.x + size.x, y)):
			return true
	return false


func update_region(changed_rect: Rect2i, zone_layer: GridLayer, road_graph: RoadGraph, terrain: TerrainMap) -> Array[int]:
	var bounds: Rect2i = Rect2i(0, 0, width, height)
	var scan_rect: Rect2i = changed_rect.grow(4).intersection(bounds)
	var removed_buildings: Array[int] = []

	# Validate existing lots and clear empty lots in scan_rect so they pack cleanly.
	for lid: int in _lots_near(scan_rect):
		var lot: Dictionary = lots[lid] as Dictionary
		var lot_rect: Rect2i = Rect2i(lot["origin"] as Vector2i, lot["size"] as Vector2i)
		var still_valid: bool = _is_lot_tiles_valid(lot_rect, int(lot["zone_type"]), zone_layer, road_graph, terrain) and lot_touches_road(lot, road_graph)
		var is_empty: bool = int(lot.get("building_id", -1)) < 0
		if not still_valid or (is_empty and lot_rect.intersects(scan_rect)):
			var bid: int = int(lot.get("building_id", -1))
			if bid >= 0:
				removed_buildings.append(bid)
			_erase_lot(lid)
		elif not road_graph.has_road(lot["road_tile"] as Vector2i):
			_face_another_road(lot, lot_rect, road_graph)

	# Greedily subdivide unassigned tiles adjacent to roads into 1x1..4x4 lots.
	for y: int in range(scan_rect.position.y, scan_rect.end.y):
		for x: int in range(scan_rect.position.x, scan_rect.end.x):
			var t: Vector2i = Vector2i(x, y)
			if tile_to_lot[y * width + x] >= 0:
				continue
			var z_type: int = int(zone_layer.get_value(x, y))
			if z_type == Zones.Type.NONE or road_graph.has_road(t) or terrain.is_water_tile(x, y):
				continue
			var road_dir: Vector2i = _adjacent_road_dir(t, road_graph)
			if road_dir == Vector2i.ZERO:
				continue
			var best_rect: Rect2i = _find_best_lot_rect(t, road_dir, z_type, zone_layer, road_graph, terrain)
			if best_rect.has_area():
				_create_lot(best_rect, z_type, t + road_dir, road_dir)

	return removed_buildings


func _lots_near(rect: Rect2i) -> Array[int]:
	var seen: Dictionary = {}
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var lid: int = tile_to_lot[y * width + x]
			if lid >= 0:
				seen[lid] = true
	var out: Array[int] = []
	out.assign(seen.keys())
	out.sort()
	return out


## The road this building used is gone but it still touches another one, so its people go in and out there.
func _face_another_road(lot: Dictionary, rect: Rect2i, road_graph: RoadGraph) -> void:
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var dir: Vector2i = _adjacent_road_dir(Vector2i(x, y), road_graph)
			if dir != Vector2i.ZERO:
				lot["road_tile"] = Vector2i(x, y) + dir
				lot["facing"] = dir
				return


func _adjacent_road_dir(t: Vector2i, road_graph: RoadGraph) -> Vector2i:
	var best_dir: Vector2i = Vector2i.ZERO
	var best_rank: int = -1
	for d: Vector2i in RoadGraph.DIRS:
		var nb: Vector2i = t + d
		if not road_graph.has_road(nb):
			continue
		var r_type: String = road_graph.get_road_type(nb)
		var rank: int = 3 if r_type == "avenue" else (2 if r_type == "road" else 1)
		if rank > best_rank:
			best_rank = rank
			best_dir = d
	return best_dir


func _find_best_lot_rect(anchor: Vector2i, road_dir: Vector2i, z_type: int, zone_layer: GridLayer, road_graph: RoadGraph, terrain: TerrainMap) -> Rect2i:
	var inward: Vector2i = -road_dir
	var tangent: Vector2i = Vector2i(1, 0) if road_dir.x == 0 else Vector2i(0, 1)
	# Farms need fields, so open industry land is divided into large plots too.
	# Everything else starts on house-sized plots; bigger buildings join plots together when the city is ready for them.
	var max_span: int = 4 if z_type == Zones.Type.INDUSTRIAL_LOW else 2
	var max_depth: int = max_span
	var best_rect: Rect2i = Rect2i()
	var best_score: int = -1

	for span: int in range(max_span, 0, -1):
		for depth: int in range(max_depth, 0, -1):
			# Prioritize filling road frontage cleanly first, then depth.
			var score: int = span * 10 + depth
			if score <= best_score:
				continue
			var p_end: Vector2i = anchor + inward * (depth - 1) + tangent * (span - 1)
			var candidate: Rect2i = TilePicking.rect_between(anchor, p_end, Rect2i(0, 0, width, height))
			if candidate.size.x * candidate.size.y != depth * span:
				continue
			if _can_place_lot(candidate, z_type, zone_layer, road_graph, terrain):
				best_score = score
				best_rect = candidate
	# Also try extending in negative tangent direction so block corners pack with zero gaps.
	if not best_rect.has_area():
		for span: int in range(max_span, 0, -1):
			for depth: int in range(max_depth, 0, -1):
				var p_end: Vector2i = anchor + inward * (depth - 1) - tangent * (span - 1)
				var candidate: Rect2i = TilePicking.rect_between(anchor, p_end, Rect2i(0, 0, width, height))
				if candidate.size.x * candidate.size.y == depth * span and _can_place_lot(candidate, z_type, zone_layer, road_graph, terrain):
					return candidate
	return best_rect


func _can_place_lot(rect: Rect2i, z_type: int, zone_layer: GridLayer, road_graph: RoadGraph, terrain: TerrainMap) -> bool:
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			if tile_to_lot[y * width + x] >= 0:
				return false
			if int(zone_layer.get_value(x, y)) != z_type:
				return false
			if road_graph.has_road(Vector2i(x, y)) or terrain.is_water_tile(x, y):
				return false
	return true


func _is_lot_tiles_valid(rect: Rect2i, z_type: int, zone_layer: GridLayer, road_graph: RoadGraph, terrain: TerrainMap) -> bool:
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			if int(zone_layer.get_value(x, y)) != z_type:
				return false
			if road_graph.has_road(Vector2i(x, y)) or terrain.is_water_tile(x, y):
				return false
	return true


func _create_lot(rect: Rect2i, z_type: int, road_tile: Vector2i, facing: Vector2i) -> void:
	var lid: int = _next_lot_id
	_next_lot_id += 1
	lots[lid] = {
		"id": lid,
		"origin": rect.position,
		"size": rect.size,
		"zone_type": z_type,
		"road_tile": road_tile,
		"facing": facing,
		"building_id": -1,
	}
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			tile_to_lot[y * width + x] = lid


## A square of `side` tiles that starts at this lot's street and only swallows whole lots of the same zone. Empty when there is none.
func find_merge_rect(lot: Dictionary, side: int) -> Rect2i:
	var origin: Vector2i = lot["origin"] as Vector2i
	var size: Vector2i = lot["size"] as Vector2i
	var facing: Vector2i = lot["facing"] as Vector2i
	for shift: int in range(side):
		var pos: Vector2i = origin
		if facing.x == 0:
			pos.x = origin.x - shift
			pos.y = origin.y if facing.y < 0 else origin.y + size.y - side
		else:
			pos.y = origin.y - shift
			pos.x = origin.x if facing.x < 0 else origin.x + size.x - side
		var rect: Rect2i = Rect2i(pos, Vector2i(side, side))
		if rect.encloses(Rect2i(origin, size)) and _can_merge(rect, int(lot["zone_type"])):
			return rect
	return Rect2i()


func _can_merge(rect: Rect2i, z_type: int) -> bool:
	if not Rect2i(0, 0, width, height).encloses(rect):
		return false
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var other: Dictionary = lots.get(tile_to_lot[y * width + x], {}) as Dictionary
			if other.is_empty() or int(other["zone_type"]) != z_type or not rect.encloses(Rect2i(other["origin"] as Vector2i, other["size"] as Vector2i)):
				return false
	return true


func lots_inside(rect: Rect2i) -> Array[int]:
	return _lots_near(rect)


## Replaces every lot in the rectangle by one, facing the same street as `lead`.
func merge(rect: Rect2i, lead: Dictionary) -> int:
	var road_tile: Vector2i = lead["road_tile"] as Vector2i
	var facing: Vector2i = lead["facing"] as Vector2i
	var z_type: int = int(lead["zone_type"])
	for lid: int in _lots_near(rect):
		_erase_lot(lid)
	_create_lot(rect, z_type, road_tile, facing)
	return _next_lot_id - 1


func _erase_lot(lid: int) -> void:
	if not lots.has(lid):
		return
	var lot: Dictionary = lots[lid] as Dictionary
	var origin: Vector2i = lot["origin"] as Vector2i
	var size: Vector2i = lot["size"] as Vector2i
	for y: int in range(origin.y, origin.y + size.y):
		for x: int in range(origin.x, origin.x + size.x):
			if tile_to_lot[y * width + x] == lid:
				tile_to_lot[y * width + x] = -1
	lots.erase(lid)


func to_bytes() -> PackedByteArray:
	return tile_to_lot.to_byte_array()


func get_next_id() -> int:
	return _next_lot_id


func set_next_id(val: int) -> void:
	_next_lot_id = val
