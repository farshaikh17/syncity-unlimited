class_name LotSubdivider
extends RefCounted
## Subdivides zoned tiles into 1x1..4x4 lots anchored to adjacent road frontage.

var width: int
var height: int
var lots: Dictionary = {} # int lot_id -> Dictionary
var tile_to_lot: PackedInt32Array = PackedInt32Array()
## Zoned land behind the plots that no street reaches: tile -> the plot in front, which uses it as a garden, yard or car park.
var tile_to_yard: PackedInt32Array = PackedInt32Array()
const YARD_DEPTH: int = 4
## Pedestrian streets (see WalkPaths): footpath tiles joined to a normal road within a short walk. A plot beside one is as good as a plot
## beside a road, except for industry. Worked out from the paths and roads, so never saved: street_link maps such a tile to the
## road tile it joins, street_near marks the tiles beside it (for land value and shop customers).
var street_front: PackedByteArray = PackedByteArray()
var street_link: Dictionary = {} # tile index -> Vector2i road tile
var street_near: PackedByteArray = PackedByteArray()
var street_near_list: PackedInt32Array = PackedInt32Array()
var _next_lot_id: int = 1


func _init(p_width: int = 256, p_height: int = 256) -> void:
	width = maxi(1, p_width)
	height = maxi(1, p_height)
	tile_to_lot.resize(width * height)
	tile_to_lot.fill(-1)
	tile_to_yard.resize(width * height)
	tile_to_yard.fill(-1)
	street_front.resize(width * height)
	street_near.resize(width * height)


func get_lot_at(tx: int, ty: int) -> Dictionary:
	if tx < 0 or tx >= width or ty < 0 or ty >= height:
		return {}
	var lid: int = tile_to_lot[ty * width + tx]
	return lots.get(lid, {}) as Dictionary


func lot_touches_road(lot: Dictionary, road_graph: RoadGraph) -> bool:
	var origin: Vector2i = lot["origin"] as Vector2i
	var size: Vector2i = lot["size"] as Vector2i
	var walk: bool = walk_street_ok(int(lot.get("zone_type", 0)))
	for x: int in range(origin.x, origin.x + size.x):
		if _is_front(Vector2i(x, origin.y - 1), road_graph, walk) or _is_front(Vector2i(x, origin.y + size.y), road_graph, walk):
			return true
	for y: int in range(origin.y, origin.y + size.y):
		if _is_front(Vector2i(origin.x - 1, y), road_graph, walk) or _is_front(Vector2i(origin.x + size.x, y), road_graph, walk):
			return true
	return false


## Everything but industry may front onto a pedestrian street: lorries, sheds and loading yards need a real road.
static func walk_street_ok(zone_type: int) -> bool:
	return Zones.category_of(zone_type) != Zones.Category.INDUSTRIAL


## A road, or (when allowed) a footpath that is part of a pedestrian street.
func _is_front(t: Vector2i, road_graph: RoadGraph, walk: bool) -> bool:
	if road_graph.has_road(t):
		return true
	if not walk or t.x < 0 or t.y < 0 or t.x >= width or t.y >= height:
		return false
	return street_front[t.y * width + t.x] != 0


## The road tile that deliveries, rubbish trucks and ambulances use for a front tile: the road itself, or the one its street joins.
func _road_for(front: Vector2i, road_graph: RoadGraph) -> Vector2i:
	if road_graph.has_road(front):
		return front
	return street_link.get(front.y * width + front.x, front) as Vector2i


func update_region(changed_rect: Rect2i, zone_layer: GridLayer, road_graph: RoadGraph, terrain: TerrainMap, keep_buildings: bool = false) -> Array[int]:
	var bounds: Rect2i = Rect2i(0, 0, width, height)
	var scan_rect: Rect2i = changed_rect.grow(4).intersection(bounds)
	var removed_buildings: Array[int] = []
	# Empty lots that reach out of the scanned area are cleared too, so the land they leave behind must be looked at again as well.
	var rescan: Rect2i = scan_rect

	# Validate existing lots and clear empty lots in scan_rect so they pack cleanly.
	for lid: int in _lots_near(scan_rect):
		var lot: Dictionary = lots[lid] as Dictionary
		var lot_rect: Rect2i = Rect2i(lot["origin"] as Vector2i, lot["size"] as Vector2i)
		var is_empty: bool = int(lot.get("building_id", -1)) < 0
		var zone: int = int(lot["zone_type"])
		var keep: bool = not is_empty and (keep_buildings or bool(lot.get("zoning_mismatch", false)))
		var still_valid: bool = false
		if keep:
			var painted: int = int(zone_layer.get_value(lot_rect.position.x, lot_rect.position.y))
			if painted != Zones.Type.NONE and Zones.category_of(painted) == Zones.category_of(zone) 					and _is_lot_tiles_valid(lot_rect, painted, zone_layer, road_graph, terrain):
				lot["zone_type"] = painted
				lot.erase("zoning_mismatch")
				still_valid = true
			else:
				lot["zoning_mismatch"] = true
				still_valid = _is_lot_tiles_valid(lot_rect, -1, zone_layer, road_graph, terrain)
		else:
			still_valid = _is_lot_tiles_valid(lot_rect, zone, zone_layer, road_graph, terrain)
		still_valid = still_valid and lot_touches_road(lot, road_graph)
		if not still_valid or (is_empty and lot_rect.intersects(scan_rect)):
			var bid: int = int(lot.get("building_id", -1))
			if bid >= 0:
				removed_buildings.append(bid)
			_erase_lot(lid)
			rescan = rescan.merge(lot_rect.intersection(bounds))
		elif not road_graph.has_road(lot["road_tile"] as Vector2i):
			_face_another_road(lot, lot_rect, road_graph)
		elif lot.has("walk_front"):
			# The pedestrian street may join another road now.
			var wf: Vector2i = lot["walk_front"] as Vector2i
			var now: Vector2i = _road_for(wf, road_graph)
			if road_graph.has_road(now):
				lot["road_tile"] = now

	# Greedily subdivide unassigned tiles adjacent to roads into 1x1..4x4 lots.
	for y: int in range(rescan.position.y, rescan.end.y):
		for x: int in range(rescan.position.x, rescan.end.x):
			var t: Vector2i = Vector2i(x, y)
			if tile_to_lot[y * width + x] >= 0:
				continue
			var z_type: int = int(zone_layer.get_value(x, y))
			if z_type == Zones.Type.NONE or road_graph.has_road(t) or _blocked(terrain, x, y) or _is_path_tile(t):
				continue
			var road_dir: Vector2i = _adjacent_road_dir(t, road_graph, walk_street_ok(z_type))
			if road_dir == Vector2i.ZERO:
				continue
			var best_rect: Rect2i = _find_best_lot_rect(t, road_dir, z_type, zone_layer, road_graph, terrain)
			if best_rect.has_area():
				var door: Vector2i = t + road_dir
				var front: Vector2i = Vector2i(-1, -1)
				if not road_graph.has_road(door):
					front = door
					door = _road_for(door, road_graph)
				_create_lot(best_rect, z_type, door, road_dir, front)
	update_yards(rescan.grow(YARD_DEPTH), zone_layer, road_graph, terrain)
	return removed_buildings


## The plot that uses this tile as its yard, or an empty Dictionary.
func yard_owner(tx: int, ty: int) -> Dictionary:
	if tx < 0 or tx >= width or ty < 0 or ty >= height:
		return {}
	return lots.get(tile_to_yard[ty * width + tx], {}) as Dictionary


## Gives left-over zoned tiles to the plots in front of them, one row at a time so the nearest plot gets them. It follows from the
## plots alone, so it is worked out again after loading and never saved.
func update_yards(area: Rect2i, zone_layer: GridLayer, road_graph: RoadGraph, terrain: TerrainMap) -> void:
	var rect: Rect2i = area.intersection(Rect2i(0, 0, width, height))
	var open: Array[Vector2i] = []
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var i: int = y * width + x
			tile_to_yard[i] = -1
			if tile_to_lot[i] < 0 and int(zone_layer.get_value(x, y)) != Zones.Type.NONE and not road_graph.has_road(Vector2i(x, y)) and not _blocked(terrain, x, y):
				open.append(Vector2i(x, y))
	for step: int in range(YARD_DEPTH):
		var found: Dictionary = {}
		var rest: Array[Vector2i] = []
		for t: Vector2i in open:
			var lid: int = _plot_in_front(t, int(zone_layer.get_value(t.x, t.y)))
			if lid >= 0:
				found[t.y * width + t.x] = lid
			else:
				rest.append(t)
		if found.is_empty():
			return
		for i_v: Variant in found.keys():
			tile_to_yard[int(i_v)] = int(found[i_v])
		open = rest


## A plot of the same zone next to this tile: best the one that faces away from it, so a back garden lies behind its house.
func _plot_in_front(t: Vector2i, z_type: int) -> int:
	var beside: int = -1
	for d: Vector2i in RoadGraph.DIRS:
		var n: Vector2i = t + d
		if n.x < 0 or n.y < 0 or n.x >= width or n.y >= height:
			continue
		var i: int = n.y * width + n.x
		var lid: int = tile_to_lot[i] if tile_to_lot[i] >= 0 else tile_to_yard[i]
		var lot: Dictionary = lots.get(lid, {}) as Dictionary
		if lot.is_empty() or int(lot["zone_type"]) != z_type:
			continue
		if lot["facing"] as Vector2i == d:
			return lid
		beside = maxi(beside, lid)
	return beside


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
	var walk: bool = walk_street_ok(int(lot["zone_type"]))
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var dir: Vector2i = _adjacent_road_dir(Vector2i(x, y), road_graph, walk)
			if dir != Vector2i.ZERO:
				var door: Vector2i = Vector2i(x, y) + dir
				if road_graph.has_road(door):
					lot.erase("walk_front")
				else:
					lot["walk_front"] = door
				lot["road_tile"] = _road_for(door, road_graph)
				lot["facing"] = dir
				return


func _adjacent_road_dir(t: Vector2i, road_graph: RoadGraph, walk: bool = true) -> Vector2i:
	var best_dir: Vector2i = Vector2i.ZERO
	var best_rank: int = -1
	for d: Vector2i in RoadGraph.DIRS:
		var nb: Vector2i = t + d
		if not _is_front(nb, road_graph, walk):
			continue
		var rank: int = 0 # a pedestrian street counts less than any road
		if road_graph.has_road(nb):
			var r_type: String = road_graph.get_road_type(nb)
			rank = 3 if RoadGraph.is_avenue(r_type) else (2 if r_type == "road" else 1)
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
			if road_graph.has_road(Vector2i(x, y)) or _blocked(terrain, x, y) or _is_path_tile(Vector2i(x, y)):
				return false
	return true


func _is_lot_tiles_valid(rect: Rect2i, z_type: int, zone_layer: GridLayer, road_graph: RoadGraph, terrain: TerrainMap) -> bool:
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			if z_type >= 0 and int(zone_layer.get_value(x, y)) != z_type:
				return false
			if road_graph.has_road(Vector2i(x, y)) or _blocked(terrain, x, y):
				return false
	return true


## True for a footpath that belongs to a pedestrian street: nothing is built on it.
func _is_path_tile(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < width and t.y < height and street_front[t.y * width + t.x] != 0


## `front` is the footpath tile a plot faces when it has no road beside it; road_tile is then the road that street joins.
func _create_lot(rect: Rect2i, z_type: int, road_tile: Vector2i, facing: Vector2i, front: Vector2i = Vector2i(-1, -1)) -> void:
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
	if front.x >= 0:
		(lots[lid] as Dictionary)["walk_front"] = front
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			tile_to_lot[y * width + x] = lid


## A square of `side` tiles at this lot's street, made of plots and yards of the same zone. Best is one that takes whole plots; with
## `cut` it may also take part of a plot, and what is left of that one is divided again. Empty when there is none.
func find_merge_rect(lot: Dictionary, side: int, cut: bool = false) -> Rect2i:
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
		if rect.encloses(Rect2i(origin, size)) and _can_merge(rect, int(lot["zone_type"]), cut):
			return rect
	return Rect2i()


func _can_merge(rect: Rect2i, z_type: int, cut: bool) -> bool:
	if not Rect2i(0, 0, width, height).encloses(rect):
		return false
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var i: int = y * width + x
			var is_yard: bool = tile_to_lot[i] < 0
			var other: Dictionary = lots.get(tile_to_yard[i] if is_yard else tile_to_lot[i], {}) as Dictionary
			if other.is_empty() or int(other["zone_type"]) != z_type:
				return false
			if not is_yard and not cut and not rect.encloses(Rect2i(other["origin"] as Vector2i, other["size"] as Vector2i)):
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


## Water, or a slope too steep to build on.
func _blocked(terrain: TerrainMap, x: int, y: int) -> bool:
	return terrain.is_water_tile(x, y) or terrain.is_too_steep(x, y) or terrain.is_outside_limits(x, y)
