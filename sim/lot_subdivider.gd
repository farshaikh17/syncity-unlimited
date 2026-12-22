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
	for lid_v: Variant in lots.keys():
		var lid: int = int(lid_v)
		var lot: Dictionary = lots[lid] as Dictionary
		var lot_rect: Rect2i = Rect2i(lot["origin"] as Vector2i, lot["size"] as Vector2i)
		var still_valid: bool = _is_lot_tiles_valid(lot_rect, int(lot["zone_type"]), zone_layer, road_graph, terrain) and lot_touches_road(lot, road_graph)
		var is_empty: bool = int(lot.get("building_id", -1)) < 0
		if not still_valid or (is_empty and lot_rect.intersects(scan_rect)):
			var bid: int = int(lot.get("building_id", -1))
			if bid >= 0:
				removed_buildings.append(bid)
			_erase_lot(lid)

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


func _adjacent_road_dir(t: Vector2i, road_graph: RoadGraph) -> Vector2i:
	for d: Vector2i in RoadGraph.DIRS:
		if road_graph.has_road(t + d):
			return d
	return Vector2i.ZERO


func _find_best_lot_rect(anchor: Vector2i, road_dir: Vector2i, z_type: int, zone_layer: GridLayer, road_graph: RoadGraph, terrain: TerrainMap) -> Rect2i:
	var inward: Vector2i = -road_dir
	var tangent: Vector2i = Vector2i(1, 0) if road_dir.x == 0 else Vector2i(0, 1)
	var best_rect: Rect2i = Rect2i()
	var best_score: int = -1

	for depth: int in range(4, 0, -1):
		for span: int in range(4, 0, -1):
			var area: int = depth * span
			if area <= best_score:
				continue
			var p_end: Vector2i = anchor + inward * (depth - 1) + tangent * (span - 1)
			var candidate: Rect2i = TilePicking.rect_between(anchor, p_end, Rect2i(0, 0, width, height))
			if candidate.size.x * candidate.size.y != area:
				continue
			if _can_place_lot(candidate, z_type, zone_layer, road_graph, terrain):
				best_score = area
				best_rect = candidate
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
