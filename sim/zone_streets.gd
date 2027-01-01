class_name ZoneStreets
extends RefCounted
## Lays small streets through a large new zone, so every plot inside has a road in front of it. Areas that are small or already used
## get none. A zone away from any road waits: its streets are laid when a road reaches it.

const STREET: String = "street"
const CROSS_EVERY: int = 16
## Half the land between two streets: denser zones get deeper blocks, with room for larger buildings.
const PLOT_DEPTH: Array[int] = [2, 2, 3, 4]
const MAX_WAITING: int = 40


## The streets for this zone as straight rows of tiles, ready to build. Empty when the roads around it are enough.
## `turned` lets the streets run the other way. `waiting` is for a zone that was painted earlier.
static func plan(world: SimWorld, area: Rect2i, zone_type: int, turned: bool = false, waiting: bool = false) -> Array[Array]:
	var rect: Rect2i = area.intersection(Rect2i(0, 0, world.width, world.height))
	# A zone dragged over a road is planned as the land on each side of it.
	var halves: Array[Rect2i] = _split_at_road(world, rect)
	if not halves.is_empty():
		var both: Array[Array] = []
		for half: Rect2i in halves:
			both.append_array(plan(world, half, zone_type, turned, waiting))
		return both
	if zone_type == Zones.Type.NONE or mini(rect.size.x, rect.size.y) < 3 or not _touches_road(world, rect) or not _is_fresh(world, rect, zone_type if waiting else -1):
		return []
	var plot: int = 4 if zone_type == Zones.Type.INDUSTRIAL_LOW else PLOT_DEPTH[clampi(Zones.density_of(zone_type), 0, 3)]
	var west: bool = _road_along(world, rect, Vector2i.LEFT)
	var east: bool = _road_along(world, rect, Vector2i.RIGHT)
	var north: bool = _road_along(world, rect, Vector2i.UP)
	var south: bool = _road_along(world, rect, Vector2i.DOWN)
	var along_x: bool = rect.size.x >= rect.size.y
	if (west or east) != (north or south):
		along_x = west or east
	if turned:
		along_x = not along_x
	var length: int = rect.size.x if along_x else rect.size.y
	var depth: int = rect.size.y if along_x else rect.size.x
	var near: bool = north if along_x else west
	var far: bool = south if along_x else east
	var rows: Array[int] = _rows(depth, plot, near, far)
	if rows.is_empty():
		return []

	var spans: Array[Rect2i] = []
	for r: int in rows:
		spans.append(Rect2i(0, r, length, 1))
	var from: int = 0 if near else rows[0]
	var to: int = depth - 1 if far else rows[rows.size() - 1]
	var crossings: int = floori(float(length) / float(CROSS_EVERY))
	if not ((west or east) if along_x else (north or south)):
		crossings = maxi(1, crossings)
	if to > from:
		for i: int in range(crossings):
			spans.append(Rect2i(floori(float(length * (i + 1)) / float(crossings + 1)), from, 1, to - from + 1))

	var lines: Array[Array] = []
	var used: Dictionary = {}
	for s: Rect2i in spans:
		var line: Array[Vector2i] = []
		for y: int in range(s.position.y, s.end.y):
			for x: int in range(s.position.x, s.end.x):
				line.append(rect.position + (Vector2i(x, y) if along_x else Vector2i(y, x)))
		_add_dry(world, line, lines, used)
	_join_to_road(world, rect, lines, used)
	return lines


## The two parts of an area left and right, or above and below, of the row or column with the most road in it. Empty when no row or
## column holds three tiles of road.
static func _split_at_road(world: SimWorld, rect: Rect2i) -> Array[Rect2i]:
	var rows: Dictionary = {}
	var columns: Dictionary = {}
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			if world.road_graph.has_road(Vector2i(x, y)):
				rows[y] = int(rows.get(y, 0)) + 1
				columns[x] = int(columns.get(x, 0)) + 1
	var most: int = 2
	var at: int = 0
	var across: bool = false
	for y: int in rows:
		if int(rows[y]) > most:
			most = int(rows[y])
			at = y
			across = true
	for x: int in columns:
		if int(columns[x]) > most:
			most = int(columns[x])
			at = x
			across = false
	if most < 3:
		return []
	if across:
		return [Rect2i(rect.position.x, rect.position.y, rect.size.x, at - rect.position.y), Rect2i(rect.position.x, at + 1, rect.size.x, rect.end.y - at - 1)]
	return [Rect2i(rect.position.x, rect.position.y, at - rect.position.x, rect.size.y), Rect2i(at + 1, rect.position.y, rect.end.x - at - 1, rect.size.y)]


## Remembers a zone that no road reaches yet, so its streets come later.
static func wait_for_road(world: SimWorld, area: Rect2i, zone_type: int, turned: bool) -> void:
	var rect: Rect2i = area.intersection(Rect2i(0, 0, world.width, world.height))
	if zone_type == Zones.Type.NONE or mini(rect.size.x, rect.size.y) < 3 or _touches_road(world, rect) or not _is_fresh(world, rect, -1):
		return
	world.wide.waiting_zones.append({"x": rect.position.x, "y": rect.position.y, "w": rect.size.x, "h": rect.size.y, "type": zone_type, "turned": turned})
	if world.wide.waiting_zones.size() > MAX_WAITING:
		world.wide.waiting_zones.pop_front()


## After roads were built: lays the streets of waiting zones that a road now touches. One the city can't pay for keeps waiting.
static func serve_waiting(world: SimWorld) -> void:
	for i: int in range(world.wide.waiting_zones.size() - 1, -1, -1):
		var z: Dictionary = world.wide.waiting_zones[i]
		var rect: Rect2i = Rect2i(int(z["x"]), int(z["y"]), int(z["w"]), int(z["h"]))
		if not _is_fresh(world, rect, int(z["type"])):
			world.wide.waiting_zones.remove_at(i)
			continue
		if not _touches_road(world, rect):
			continue
		var lines: Array[Array] = plan(world, rect, int(z["type"]), bool(z["turned"]), true)
		if cost_of(world, lines) > world.funds:
			continue
		world.wide.waiting_zones.remove_at(i)
		RoadBuilder.place_zone_streets(world, lines)
		return # the new streets call this again for the rest


static func tiles_of(lines: Array[Array]) -> Dictionary:
	var out: Dictionary = {}
	for line: Array in lines:
		for t: Vector2i in line:
			out[t] = true
	return out


static func cost_of(world: SimWorld, lines: Array[Array]) -> int:
	return tiles_of(lines).size() * int(world.road_graph.get_road_def(STREET).get("cost", 10))


## Where the streets go across the area, counted from its near side. Every strip between two of them holds two rows of plots back to back.
static func _rows(depth: int, plot: int, near: bool, far: bool) -> Array[int]:
	var rows: Array[int] = []
	var pos: int = 0
	var behind: bool = near
	while depth - pos > (plot if behind else 0) + (plot if far else 0):
		var next: int = pos + (plot * 2 if behind else plot)
		if far and next >= depth - 1:
			next = pos + plot
		next = mini(next, depth - 1)
		rows.append(next)
		pos = next + 1
		behind = true
	return rows


## Streets are only laid on land the player has not used yet; anything else would be in the way of what is there. A waiting zone
## (`painted` is its type) must still be as it was painted.
static func _is_fresh(world: SimWorld, rect: Rect2i, painted: int) -> bool:
	for y: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var i: int = y * world.width + x
			var zone: int = int(world.zone_layer.get_value(x, y))
			if painted >= 0 and zone != painted and not world.terrain.is_water_tile(x, y):
				return false
			if (zone != Zones.Type.NONE and zone != painted) or world.road_graph.has_road(Vector2i(x, y)):
				return false
			if world.tile_to_building[i] >= 0 or world.utilities.tile_to_utility[i] >= 0 or world.services.tile_to_service[i] >= 0:
				return false
	return true


static func _border(rect: Rect2i, side: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if side.x != 0:
		var x: int = rect.position.x if side.x < 0 else rect.end.x - 1
		for y: int in range(rect.position.y, rect.end.y):
			out.append(Vector2i(x, y))
	else:
		var y: int = rect.position.y if side.y < 0 else rect.end.y - 1
		for x: int in range(rect.position.x, rect.end.x):
			out.append(Vector2i(x, y))
	return out


static func _touches_road(world: SimWorld, rect: Rect2i) -> bool:
	for side: Vector2i in RoadGraph.DIRS:
		for t: Vector2i in _border(rect, side):
			if world.road_graph.has_road(t + side):
				return true
	return false


static func _road_along(world: SimWorld, rect: Rect2i, side: Vector2i) -> bool:
	var border: Array[Vector2i] = _border(rect, side)
	var count: int = 0
	for t: Vector2i in border:
		if world.road_graph.has_road(t + side):
			count += 1
	return count * 2 >= border.size()


## Leaves out water and slopes that are too steep; what is left over is kept in pieces.
static func _add_dry(world: SimWorld, line: Array[Vector2i], lines: Array[Array], used: Dictionary) -> void:
	var piece: Array[Vector2i] = []
	for t: Vector2i in line:
		var longer: Array[Vector2i] = piece.duplicate()
		longer.append(t)
		if world.road_graph.validate_road_line(longer.slice(-2), STREET, world.terrain).is_empty():
			piece = longer
			continue
		_keep(piece, lines, used)
		piece = []
		if world.road_graph.validate_road_line([t] as Array[Vector2i], STREET, world.terrain).is_empty():
			piece.append(t)
	_keep(piece, lines, used)


static func _keep(piece: Array[Vector2i], lines: Array[Array], used: Dictionary) -> void:
	if piece.size() < 2:
		return
	lines.append(piece)
	for t: Vector2i in piece:
		used[t] = true


## When a road only touches the area at one spot, the new streets get a short link to it.
static func _join_to_road(world: SimWorld, rect: Rect2i, lines: Array[Array], used: Dictionary) -> void:
	for t: Vector2i in used:
		for d: Vector2i in RoadGraph.DIRS:
			if world.road_graph.has_road(t + d):
				return
	var best: Array[Vector2i] = []
	for side: Vector2i in RoadGraph.DIRS:
		for start: Vector2i in _border(rect, side):
			if not world.road_graph.has_road(start + side):
				continue
			var link: Array[Vector2i] = []
			var t: Vector2i = start
			while rect.has_point(t) and not used.has(t):
				link.append(t)
				t -= side
			if used.has(t) and (best.is_empty() or link.size() < best.size()):
				link.append(t)
				best = link
	if not best.is_empty():
		_add_dry(world, best, lines, used)
