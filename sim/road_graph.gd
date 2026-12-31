class_name RoadGraph
extends RefCounted
## Pure simulation road tile map and intersection/edge graph with cost, upkeep, and shortest paths.

## The stretches of road have new numbers, or there are new ones.
signal renumbered()

const DEFAULT_ROADS_PATH: String = "res://data/roads.json"
const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const MAX_ROAD_SLOPE: float = 4.0
const LEVEL_GROUND: int = 0
const LEVEL_BRIDGE: int = 1
const LEVEL_TUNNEL: int = 2
## A ramp joins the ground to a bridge, a tunnel, or a highway to the streets beside it.
const LEVEL_RAMP: int = 3
const LEVEL_COST: Array[float] = [1.0, 4.0, 6.0, 3.0]
const RAMP_COST: int = 400
const ROUNDABOUT_KPH: float = 30.0
## Minutes lost at a junction with nobody waiting, and how much a full junction adds on top.
const JUNCTION_BASE_MIN: float = 0.06
const PLACE_STEP: int = 4096
## Per kind of junction control: minutes lost even when quiet, and how much traffic it passes as a multiple of the biggest road into it.
const CONTROLS: Dictionary = {
	"stop": {"base": 0.06, "cap": 1.5, "name": "Stop signs"},
	"lights": {"base": 0.10, "cap": 2.5, "name": "Traffic lights"},
	"round": {"base": 0.03, "cap": 2.0, "name": "Roundabout"},
	"free": {"base": 0.0, "cap": 3.0, "name": "Free flowing"},
}
const JAM_KPH: float = 4.0
const JUNCTION_QUEUE_MIN: float = 0.5

## Road types that behave as highways (joined by ramps only), and city roads with a planted middle.
const HIGHWAY_TYPES: Array[String] = ["highway", "expressway"]
const AVENUE_TYPES: Array[String] = ["avenue", "boulevard", "grand_boulevard"]

var width: int
var height: int
var tile_size: float
var road_defs: Dictionary = {}
var tile_layer: GridLayer
var road_tiles: Dictionary = {} # Vector2i -> String road_type
var nodes: Dictionary = {} # Vector2i -> int node_id
var edges: Array[Dictionary] = []
var adjacency: Dictionary = {} # Vector2i -> Array[int] edge indices
var _tile_to_edge: Dictionary = {} # Vector2i -> int edge_id (for non-node tiles)
var _cached_upkeep: int = 0
var _upkeep_dirty: bool = true
var _next_node_id: int = 0
var extras: RoadExtras = RoadExtras.new()
## How many more cars traffic lights pass when the city times them together (the "junction_capacity" city rule).
var lights_mult: float = 1.0
## Rules that widen or narrow the roads scale every road's capacity.
var capacity_mult: float = 1.0
## Cars through each junction so far in the current traffic step (half of the traffic on its roads), set by the traffic system.
var node_volumes: Dictionary = {}
var revision: int = 0 # goes up when roads change, for anyone keeping something worked out from them; not saved
var _turn_bans: Dictionary = {} # junction -> {arm: bits of the arms its cars may drive to}, only where the player's lanes forbid a turn
var _special_roads: bool = false
var _nbr_cache: Dictionary = {}
const LOCAL_LIMIT: int = 200
var _deck_cache: Dictionary = {}
var _slope_cache: Dictionary = {}


func _init(p_width: int = 256, p_height: int = 256, p_tile_size: float = 8.0, roads_path: String = DEFAULT_ROADS_PATH) -> void:
	width = maxi(1, p_width)
	height = maxi(1, p_height)
	tile_size = maxf(0.5, p_tile_size)
	tile_layer = GridLayer.new(width, height, GridLayer.DataType.BYTE, 0.0)
	_load_defs(roads_path)


func _load_defs(path: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Failed to open roads data: %s" % path)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		road_defs = ModLoader.changed("roads", parsed) as Dictionary


func has_road(tile: Vector2i) -> bool:
	return road_tiles.has(tile)


func get_road_type(tile: Vector2i) -> String:
	return str(road_tiles.get(tile, ""))


func get_road_def(road_type: String) -> Dictionary:
	return road_defs.get(road_type, {}) as Dictionary


func get_neighbor_mask(tile: Vector2i) -> int:
	var mask: int = 0
	for i: int in range(DIRS.size()):
		if road_tiles.has(tile + DIRS[i]) and connects(tile, tile + DIRS[i]):
			mask |= (1 << i)
		elif not extras.span.is_empty() and _jump_to(tile, i) != NO_TILE:
			mask |= (1 << i)
	return mask


static func is_highway(road_type: String) -> bool:
	return HIGHWAY_TYPES.has(road_type)


static func is_avenue(road_type: String) -> bool:
	return AVENUE_TYPES.has(road_type)


## The most road tiles in a row that one deck or tunnel can pass.
const MAX_SPAN: int = 24
## A bridge over another bridge stands this much higher, and climbs there over this many tiles.
## A tunnel only goes under ground that stands this much above its line.
const HILL_COVER_M: float = 1.0
const OVER_BRIDGE_M: float = 3.4
const OVER_REACH: int = 4
const NO_TILE: Vector2i = Vector2i(-99999, -99999)


## The raised or sunken tile on the far side of a deck (or tunnel) that passes over (or under) the roads next to this tile in
## direction i, or NO_TILE.
func _jump_to(tile: Vector2i, i: int) -> Vector2i:
	var level: int = get_level(tile)
	if (level != LEVEL_BRIDGE and level != LEVEL_TUNNEL) or not road_tiles.has(tile) or _passed_along(tile, i):
		return NO_TILE
	var far: Vector2i = _past_spans(tile, i)
	if far != tile + DIRS[i] and road_tiles.has(far) and get_level(far) == level:
		return far
	return NO_TILE


## Whether another deck (or tunnel) passes this tile, running in direction i.
func _passed_along(tile: Vector2i, i: int) -> bool:
	return extras.span.has(tile) and (int(extras.span[tile]) - i) % 2 == 0


## The first tile from here in direction i that no deck running that way passes over.
func _past_spans(tile: Vector2i, i: int) -> Vector2i:
	var c: Vector2i = tile + DIRS[i]
	for _k: int in range(MAX_SPAN):
		if not extras.span.has(c) or (int(extras.span[c]) - i) % 2 != 0:
			break
		c += DIRS[i]
	return c


## The two bridge (or tunnel) tiles either side of a deck over this tile, or empty when nothing passes over or under it.
func span_flanks(c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if not extras.span.has(c):
		return out
	var i: int = int(extras.span[c])
	var a: Vector2i = _past_spans(c, (i + 2) % 4)
	var b: Vector2i = _past_spans(c, i)
	if road_tiles.has(a) and road_tiles.has(b) and get_level(a) == get_level(b) and (get_level(a) == LEVEL_BRIDGE or get_level(a) == LEVEL_TUNNEL):
		out.append(a)
		out.append(b)
	return out


func get_level(tile: Vector2i) -> int:
	return int(extras.levels.get(tile, LEVEL_GROUND))


## Height of the road surface above the sea for a raised tile (bridge, ramp up to a bridge, or a road over water), or NAN for a tile
## that follows the ground.
func raised_y(tile: Vector2i, terrain: TerrainMap) -> float:
	var level: int = get_level(tile)
	if level == LEVEL_BRIDGE:
		return _deck_y(tile, terrain)
	if level == LEVEL_RAMP:
		for d: Vector2i in DIRS:
			var n: Vector2i = tile + d
			if get_level(n) == LEVEL_BRIDGE and road_tiles.has(n):
				var ground: float = maxf(terrain.get_tile_height(tile.x, tile.y), terrain.sea_level)
				return lerpf(ground, _deck_y(n, terrain), 0.5)
	if level == LEVEL_GROUND and terrain.is_water_tile(tile.x, tile.y):
		return terrain.sea_level + 2.8
	if level == LEVEL_TUNNEL:
		# Through a hill the road runs level from mouth to mouth. Where the ground is no higher than that it stays on the ground.
		var bore: float = _bent_mouth_line(tile, terrain) if extras.historic.has(tile) else _mouth_line(tile, terrain)
		if not is_nan(bore) and bore < terrain.get_tile_height(tile.x, tile.y) - HILL_COVER_M:
			return bore
	return NAN


## The straight line between the ground at the two ends of the bridge or tunnel this tile is part of, at this tile, or NAN when it
## does not run straight to two ends.
func _mouth_line(tile: Vector2i, terrain: TerrainMap) -> float:
	var level: int = get_level(tile)
	for i: int in [1, 2]: # east-west, then north-south
		var a: Vector2 = _run_end(tile, (i + 2) % 4, level, terrain)
		if a.x < 0.0:
			continue
		var b: Vector2 = _run_end(tile, i, level, terrain)
		if b.x >= 0.0:
			return lerpf(a.y, b.y, a.x / (a.x + b.x))
	return NAN


## The same for a tunnel that was on the map from the start, which may curve: the way to each mouth is followed tile by tile.
## With only one mouth on the map (the line leaves it underground) the road stays level with that mouth.
func _bent_mouth_line(tile: Vector2i, terrain: TerrainMap) -> float:
	if _deck_cache.has(tile):
		return float(_deck_cache[tile])
	var mouths: Array[Vector2] = [] # (tiles to the mouth, ground height there)
	var seen: Dictionary = {tile: 0}
	var queue: Array[Vector2i] = [tile]
	var head: int = 0
	while head < queue.size() and mouths.size() < 2:
		var c: Vector2i = queue[head]
		head += 1
		for d: Vector2i in DIRS:
			var n: Vector2i = c + d
			if seen.has(n) or not road_tiles.has(n) or not is_highway(str(road_tiles[n])):
				continue
			seen[n] = int(seen[c]) + 1
			if get_level(n) == LEVEL_TUNNEL:
				queue.append(n)
			elif mouths.is_empty() or int(seen[n]) + int(mouths[0].x) > 6: # not the tile beside the first mouth
				mouths.append(Vector2(float(seen[n]), maxf(terrain.get_tile_height(n.x, n.y), terrain.sea_level)))
	var y: float = NAN
	if mouths.size() == 1:
		y = mouths[0].y
	elif mouths.size() >= 2:
		y = lerpf(mouths[0].y, mouths[1].y, mouths[0].x / (mouths[0].x + mouths[1].x))
	_deck_cache[tile] = y
	return y


## (tiles to the end of the run in direction i, ground height there), or x = -1 when the road stops without one.
func _run_end(tile: Vector2i, i: int, level: int, terrain: TerrainMap) -> Vector2:
	var c: Vector2i = tile
	for _k: int in range(maxi(width, height)):
		var next: Vector2i = _past_spans(c, i)
		if not road_tiles.has(next):
			break
		if get_level(next) != level:
			var d: Vector2i = next - tile
			return Vector2(float(absi(d.x) + absi(d.y)), maxf(terrain.get_tile_height(next.x, next.y), terrain.sea_level))
		c = next
	return Vector2(-1.0, 0.0)


func _deck_y(tile: Vector2i, terrain: TerrainMap) -> float:
	if _deck_cache.has(tile):
		return float(_deck_cache[tile])
	var y: float = _low_deck_y(tile, terrain)
	var line: float = _mouth_line(tile, terrain)
	if not is_nan(line):
		y = maxf(y, line) # over a valley the deck goes straight across instead of dipping to its floor
	_deck_cache[tile] = y # so two bridges that each pass over the other somewhere can't look each other up for ever
	if extras.span.is_empty():
		return y
	# Where this bridge passes over another one it climbs in good time.
	for i: int in range(DIRS.size()):
		for k: int in range(OVER_REACH):
			var c: Vector2i = tile + DIRS[i] * k
			var next: Vector2i = c + DIRS[i]
			var passes: bool = false
			for _n: int in range(MAX_SPAN):
				if not _passed_along(next, i):
					break
				if get_level(next) == LEVEL_BRIDGE:
					y = maxf(y, _deck_y(next, terrain) + OVER_BRIDGE_M - float(k) * OVER_BRIDGE_M / float(OVER_REACH))
				passes = true
				next += DIRS[i]
			if passes or get_level(next) != LEVEL_BRIDGE or not road_tiles.has(next):
				break
	_deck_cache[tile] = y
	return y


func _low_deck_y(tile: Vector2i, terrain: TerrainMap) -> float:
	var top: float = terrain.sea_level
	for dy: int in range(-4, 5):
		for dx: int in range(-4, 5):
			if terrain.in_tile_bounds(tile.x + dx, tile.y + dy):
				top = maxf(top, terrain.get_tile_height(tile.x + dx, tile.y + dy))
	return top + 2.6


## Height of a raised road at a point of its tile (u and v from 0 to 1), so decks and ramps slope instead of going up in steps. NAN for a
## tile that follows the ground.
func raised_at(tile: Vector2i, u: float, v: float, terrain: TerrainMap) -> float:
	if not _slope_cache.has(tile):
		_slope_cache[tile] = _slope_of(tile, terrain)
	var s: Vector3 = _slope_cache[tile] as Vector3
	return s.x + (u - 0.5) * s.y + (v - 0.5) * s.z


## (height in the middle, rise from west to east, rise from north to south) of a raised tile. Only straight pieces slope.
func _slope_of(tile: Vector2i, terrain: TerrainMap) -> Vector3:
	var y: float = raised_y(tile, terrain)
	var mask: int = get_neighbor_mask(tile)
	if is_nan(y) or get_level(tile) == LEVEL_GROUND or (mask != 5 and mask != 10):
		return Vector3(y, 0.0, 0.0)
	var first: int = 0 if mask == 5 else 3 # north, or west
	var a: float = _edge_y(tile, first, y, terrain)
	var b: float = _edge_y(tile, (first + 2) % 4, y, terrain)
	return Vector3((a + b) * 0.5, 0.0, b - a) if mask == 5 else Vector3((a + b) * 0.5, b - a, 0.0)


## Height where a raised tile meets the next one in direction i.
func _edge_y(tile: Vector2i, i: int, y: float, terrain: TerrainMap) -> float:
	var next: Vector2i = _past_spans(tile, i)
	var there: float = raised_y(next, terrain)
	if is_nan(there):
		return maxf((terrain.get_tile_height(tile.x, tile.y) + terrain.get_tile_height(next.x, next.y)) * 0.5, terrain.sea_level)
	var mask: int = get_neighbor_mask(next)
	return (y + there) * 0.5 if mask == 5 or mask == 10 else there


func is_roundabout(tile: Vector2i) -> bool:
	return extras.roundabout.has(tile)


## Direction traffic must follow on this tile, or -1 when it runs both ways.
func get_one_way(tile: Vector2i) -> int:
	return int(extras.one_way.get(tile, -1))


## Whether traffic can pass between two touching road tiles. Bridges and tunnels only open at their ramps, and a highway only joins
## the streets beside it at a ramp.
func connects(a: Vector2i, b: Vector2i) -> bool:
	if not _special_roads:
		return true
	var la: int = get_level(a)
	var lb: int = get_level(b)
	if la == LEVEL_RAMP or lb == LEVEL_RAMP:
		return true
	if la != lb:
		return false
	var i: int = _dir_of(a, b)
	if la != LEVEL_GROUND and not extras.span.is_empty() and (_passed_along(a, i) or _passed_along(b, i)):
		return false # one of them lies under a bridge that runs this way
	if is_highway(str(road_tiles.get(a, ""))) and is_highway(str(road_tiles.get(b, ""))) and _side_by_side(a, b, i):
		return false
	return is_highway(str(road_tiles.get(a, ""))) == is_highway(str(road_tiles.get(b, "")))


## Whether two one-way highway tiles lie beside each other and neither leads to the other: the two halves of a twin highway.
func _side_by_side(a: Vector2i, b: Vector2i, i: int) -> bool:
	if not extras.one_way.has(a) or not extras.one_way.has(b) or extras.roundabout.has(a) or extras.roundabout.has(b):
		return false
	return (int(extras.one_way[a]) - i) % 2 != 0 and (int(extras.one_way[b]) - i) % 2 != 0


## What drawing an ordinary ground road does to one tile of its line.
enum Act {
	BUILD, ## lay the road, or change the type of the road that is there
	RETYPE, ## a bridge, tunnel or ramp the line runs along: new type, same height
	UNDER, ## cross a bridge underneath, or a tunnel on top; both roads stay whole
	JOIN, ## an ordinary road meets a highway: the tile becomes a ramp that joins them
	KEEP, ## already does what the line needs
	BLOCKED,
}


## Decides what happens on tile i of a ground road, so that a new road never silently cuts one that is already there.
func ground_act(tiles: Array[Vector2i], i: int, road_type: String, in_line: Dictionary, ring: bool = false) -> Act:
	var t: Vector2i = tiles[i]
	if not road_tiles.has(t):
		return Act.BLOCKED if not ring and extras.inside_roundabout(t) else Act.BUILD
	var is_end: bool = i == 0 or i == tiles.size() - 1
	var level: int = get_level(t)
	var along: bool = false # the line follows the road that is here
	for k: int in [i - 1, i + 1]:
		if k >= 0 and k < tiles.size() and road_tiles.has(tiles[k]) and connects(t, tiles[k]):
			along = true
	if level == LEVEL_RAMP:
		if ring:
			return Act.BLOCKED
		return Act.RETYPE if along and _same_way(tiles, i) else Act.KEEP
	if level != LEVEL_GROUND:
		if extras.span.has(t) and not span_flanks(t).is_empty() and not along:
			# Two bridges cross here already. A line can only follow the upper one.
			var follows: bool = not is_end and not ring and _passed_along(t, _dir_of(t, tiles[i + 1]))
			return Act.KEEP if follows else Act.BLOCKED
		if along and not ring:
			return Act.RETYPE
		if (is_end and not ring) or _deck_axis_across(tiles, i) < 0:
			return Act.BLOCKED
		return Act.UNDER
	if extras.span.has(t) and not is_end and not ring:
		var step: int = DIRS.find(tiles[i + 1] - t)
		if step >= 0 and (int(extras.span[t]) - step) % 2 == 0 and not span_flanks(t).is_empty() and _past_spans(tiles[i - 1], step) != t:
			return Act.KEEP # following a bridge over this road
	if extras.roundabout.has(t) and not ring:
		return Act.KEEP
	if is_highway(str(road_tiles[t])) != is_highway(road_type):
		if ring:
			return Act.BLOCKED
		for d: Vector2i in DIRS:
			if road_tiles.has(t + d) and not in_line.has(t + d) and connects(t, t + d):
				return Act.JOIN
	elif not ring and tiles.size() > 1 and _crosses_bigger(tiles, i, road_type):
		return Act.KEEP
	return Act.BUILD


## Whether the line only crosses or meets a bigger road here. That road keeps its width; it used to shrink to a street at every crossing.
func _crosses_bigger(tiles: Array[Vector2i], i: int, road_type: String) -> bool:
	var t: Vector2i = tiles[i]
	var here: String = str(road_tiles[t])
	if int(get_road_def(here).get("id", 0)) <= int(get_road_def(road_type).get("id", 0)):
		return false
	var passes: bool = false
	for d: Vector2i in DIRS:
		var nb: Vector2i = t + d
		if str(road_tiles.get(nb, "")) == here and connects(t, nb):
			if (i > 0 and tiles[i - 1] == nb) or (i < tiles.size() - 1 and tiles[i + 1] == nb):
				return false # the line runs along it, so it is being changed on purpose
			passes = true
	return passes


## Whether the road already on tile i continues both ways along the line (at an end: the one way there is).
func _same_way(tiles: Array[Vector2i], i: int) -> bool:
	if i == 0 or i == tiles.size() - 1:
		return false
	return road_tiles.has(tiles[i - 1]) and road_tiles.has(tiles[i + 1]) and connects(tiles[i], tiles[i - 1]) and connects(tiles[i], tiles[i + 1])


## Direction index of a straight bridge or tunnel on tile i that the line crosses squarely, or -1.
func _deck_axis_across(tiles: Array[Vector2i], i: int) -> int:
	var t: Vector2i = tiles[i]
	var prev: Vector2i = tiles[(i - 1 + tiles.size()) % tiles.size()]
	var next: Vector2i = tiles[(i + 1) % tiles.size()]
	if next - t != t - prev:
		return -1
	var side: int = (DIRS.find(next - t) + 1) % 4
	var level: int = get_level(t)
	for far: Vector2i in [_past_spans(t, side), _past_spans(t, (side + 2) % 4)]:
		if not road_tiles.has(far) or get_level(far) != level:
			return -1
	return side


static func line_set(tiles: Array[Vector2i]) -> Dictionary:
	var out: Dictionary = {}
	for t: Vector2i in tiles:
		out[t] = true
	return out


## What a line does to the roads already there, for the hint beside the mouse: {"joins": ramps added, "under": bridges or tunnels crossed}.
func line_effects(tiles: Array[Vector2i], road_type: String, level: int) -> Dictionary:
	var joins: int = 0
	var under: int = 0
	if level == LEVEL_GROUND:
		var in_line: Dictionary = line_set(tiles)
		for i: int in range(tiles.size()):
			match ground_act(tiles, i, road_type, in_line):
				Act.JOIN:
					joins += 1
				Act.UNDER:
					under += 1
	return {"joins": joins, "under": under}


func validate_road_line(tiles: Array[Vector2i], road_type: String, terrain: TerrainMap = null, level: int = LEVEL_GROUND, ring: bool = false) -> String:
	if tiles.is_empty() or not road_defs.has(road_type):
		return "invalid"
	var raised: bool = level == LEVEL_BRIDGE or level == LEVEL_TUNNEL
	if raised and tiles.size() < 3:
		return "short"
	var in_line: Dictionary = line_set(tiles)
	var follows: bool = false # the last tile keeps its height, so the ground under it does not matter
	for i: int in range(tiles.size()):
		var t: Vector2i = tiles[i]
		var is_end: bool = i == 0 or i == tiles.size() - 1
		if extras.historic.has(t):
			if raised or ring or is_highway(road_type):
				return "historic_highway"
			if (i > 0 and extras.historic.has(tiles[i - 1])) or (i + 1 < tiles.size() and extras.historic.has(tiles[i + 1])):
				return "historic_highway"
			var h_act: Act = ground_act(tiles, i, road_type, in_line, ring)
			if h_act != Act.JOIN and not (h_act == Act.KEEP and get_level(t) == LEVEL_RAMP):
				return "historic_highway"
		if raised and not is_end:
			if road_tiles.has(t):
				if not _can_pass_over(tiles, i, level):
					return "occupied"
				continue
			if level == LEVEL_TUNNEL and terrain != null and terrain.is_water_tile(t.x, t.y):
				return "water"
			continue
		var follows_before: bool = follows
		follows = false
		if not raised:
			var act: Act = ground_act(tiles, i, road_type, in_line, ring)
			if act == Act.BLOCKED:
				return "ring" if get_level(t) == LEVEL_GROUND else "raised"
			follows = act == Act.RETYPE or (act == Act.KEEP and not extras.roundabout.has(t))
			if follows:
				continue
		if terrain != null:
			if terrain.is_water_tile(t.x, t.y):
				return "water"
			if _tile_slope(t, terrain) > MAX_ROAD_SLOPE and not raised:
				return "slope"
			if i > 0 and not raised and not follows_before:
				var h_prev: float = terrain.get_tile_height(tiles[i - 1].x, tiles[i - 1].y)
				var h_cur: float = terrain.get_tile_height(t.x, t.y)
				if absf(h_cur - h_prev) > MAX_ROAD_SLOPE:
					return "slope"
	return ""


## Whether a raised or sunken line may pass the ground road already on tile i: at most MAX_SPAN road tiles in a row, going straight,
## with room for the line's own tiles either side and nothing else passing there.
func _can_pass_over(tiles: Array[Vector2i], i: int, level: int) -> bool:
	var first: int = i
	while first > 0 and road_tiles.has(tiles[first - 1]):
		first -= 1
	var last: int = i
	while last < tiles.size() - 1 and road_tiles.has(tiles[last + 1]):
		last += 1
	if first < 2 or last > tiles.size() - 3 or last - first + 1 > MAX_SPAN:
		return false
	var t: Vector2i = tiles[i]
	if get_level(t) == LEVEL_RAMP or extras.roundabout.has(t) or not span_flanks(t).is_empty():
		return false
	if get_level(t) != LEVEL_GROUND:
		# Another bridge or tunnel: only squarely across, and with room for a bridge to climb over a bridge.
		if _deck_axis_across(tiles, i) < 0 or connects(t, tiles[i - 1]) and road_tiles.has(tiles[i - 1]) or connects(t, tiles[i + 1]) and road_tiles.has(tiles[i + 1]):
			return false
		if level == LEVEL_BRIDGE and get_level(t) == LEVEL_BRIDGE and (first < OVER_REACH or last > tiles.size() - 1 - OVER_REACH):
			return false
	var step: Vector2i = tiles[first] - tiles[first - 1]
	if DIRS.find(step) < 0:
		return false
	for k: int in range(first, last + 2):
		if tiles[k] - tiles[k - 1] != step:
			return false
	return true


func _tile_slope(t: Vector2i, terrain: TerrainMap) -> float:
	var h00: float = terrain.get_corner_height(t.x, t.y)
	var h10: float = terrain.get_corner_height(t.x + 1, t.y)
	var h01: float = terrain.get_corner_height(t.x, t.y + 1)
	var h11: float = terrain.get_corner_height(t.x + 1, t.y + 1)
	var lo: float = minf(minf(h00, h10), minf(h01, h11))
	var hi: float = maxf(maxf(h00, h10), maxf(h01, h11))
	return hi - lo


func estimate_cost(tiles: Array[Vector2i], road_type: String, terrain: TerrainMap = null, level: int = LEVEL_GROUND, ring: bool = false) -> int:
	var def: Dictionary = get_road_def(road_type)
	if def.is_empty():
		return -1
	if not validate_road_line(tiles, road_type, terrain, level, ring).is_empty():
		return -1
	var unit_cost: int = int(def.get("cost", 10))
	var in_line: Dictionary = line_set(tiles)
	var total: float = 0.0
	for i: int in range(tiles.size()):
		var t: Vector2i = tiles[i]
		var tile_level: int = _level_of_index(level, i, tiles.size())
		if tile_level == LEVEL_GROUND:
			match ground_act(tiles, i, road_type, in_line, ring):
				Act.KEEP:
					continue
				Act.RETYPE:
					tile_level = get_level(t)
				Act.UNDER:
					total += float(unit_cost)
					continue
				Act.JOIN:
					total += float(RAMP_COST) + (float(unit_cost) if is_highway(road_type) else 0.0)
					continue
		if (get_road_type(t) != road_type or get_level(t) != tile_level):
			total += float(unit_cost) * LEVEL_COST[tile_level]
	return roundi(total)


func _level_of_index(level: int, i: int, count: int) -> int:
	if level != LEVEL_BRIDGE and level != LEVEL_TUNNEL:
		return level
	return LEVEL_RAMP if (i == 0 or i == count - 1) else level


func place_road_line(start: Vector2i, end: Vector2i, road_type: String, terrain: TerrainMap = null) -> Dictionary:
	var line: Array[Vector2i] = TilePicking.axis_line_to_tiles(start, end, Rect2i(0, 0, width, height))
	return place_tiles(line, road_type, terrain)


## Lays a chain of tiles in the order given. Options: "one_way" (traffic follows the order), "level" (LEVEL_BRIDGE or LEVEL_TUNNEL),
## "roundabout" (the chain is a closed ring that turns one way).
func place_tiles(line: Array[Vector2i], road_type: String, terrain: TerrainMap = null, opts: Dictionary = {}) -> Dictionary:
	var level: int = int(opts.get("level", LEVEL_GROUND))
	var one_way_on: bool = bool(opts.get("one_way", false)) or bool(opts.get("roundabout", false))
	var ring: bool = bool(opts.get("roundabout", false))
	var reason: String = validate_road_line(line, road_type, terrain, level, ring)
	if not reason.is_empty():
		return {"changed": [], "cost": 0, "valid": false, "reason": reason}
	var cost: int = estimate_cost(line, road_type, terrain, level, ring)
	if cost < 0:
		return {"changed": [], "cost": 0, "valid": false, "reason": "invalid"}

	var def: Dictionary = get_road_def(road_type)
	var type_id: int = int(def.get("id", 1))
	var changed: Array[Vector2i] = []
	# Decided before anything changes, so one tile's change can't alter what the next one does.
	var acts: PackedInt32Array = PackedInt32Array()
	if level == LEVEL_GROUND:
		var in_line: Dictionary = line_set(line)
		for i: int in range(line.size()):
			acts.append(ground_act(line, i, road_type, in_line, ring))
	for i: int in range(line.size()):
		var t: Vector2i = line[i]
		var tile_level: int = _level_of_index(level, i, line.size())
		var touched: bool = false
		if level == LEVEL_GROUND:
			match acts[i]:
				Act.KEEP:
					continue
				Act.RETYPE:
					tile_level = get_level(t)
				Act.UNDER:
					extras.span[t] = _deck_axis_across(line, i)
					extras.one_way.erase(t)
				Act.JOIN:
					if is_highway(road_type):
						road_tiles[t] = road_type
						tile_layer.set_value(t.x, t.y, float(type_id))
						extras.junction.erase(t)
					extras.levels[t] = LEVEL_RAMP
					changed.append(t)
					continue
		var retyped: bool = road_tiles.has(t) and str(road_tiles[t]) != road_type
		if level != LEVEL_GROUND and road_tiles.has(t) and get_level(t) != LEVEL_RAMP and i > 0 and i < line.size() - 1:
			# The deck (or tunnel) passes this road: the road stays as it is and the tile only remembers the deck.
			extras.span[t] = DIRS.find(line[i + 1] - t)
			changed.append(t)
			continue
		if get_road_type(t) != road_type or get_level(t) != tile_level:
			road_tiles[t] = road_type
			tile_layer.set_value(t.x, t.y, float(type_id))
			touched = true
		if tile_level != LEVEL_GROUND:
			if get_level(t) != tile_level:
				extras.levels[t] = tile_level
		elif extras.levels.has(t):
			extras.levels.erase(t)
		if one_way_on:
			var nxt: Vector2i = line[(i + 1) % line.size()] if ring else (line[i + 1] if i + 1 < line.size() else t + (t - line[maxi(0, i - 1)]))
			var d: int = DIRS.find(nxt - t)
			if d >= 0 and int(extras.one_way.get(t, -1)) != d:
				extras.one_way[t] = d
				touched = true
		elif extras.one_way.has(t) and bool(opts.get("two_way", true)) and not (retyped and bool(opts.get("upgrade", false))):
			# Drawing a plain road over a one-way road of the same type makes it two-way again. With the upgrade option (hold Shift) a different type is an upgrade or downgrade and the direction stays.
			extras.one_way.erase(t)
			touched = true
		if ring:
			extras.roundabout[t] = true
		if touched:
			changed.append(t)
	if not changed.is_empty():
		update_local(changed)
	return {"changed": changed, "cost": cost, "valid": true, "reason": ""}


## Sets one tile exactly, "" for no road. The caller rebuilds the graph afterwards. Used by undo.
func set_tile(t: Vector2i, road_type: String, extras_state: Array) -> void:
	if road_type.is_empty():
		road_tiles.erase(t)
	else:
		road_tiles[t] = road_type
	tile_layer.set_value(t.x, t.y, float(int(get_road_def(road_type).get("id", 0))))
	extras.set_tile_state(t, extras_state)


## Gives many tiles a wider type at once: {tile: type}. Height, direction, bus lanes and junction control stay as they are.
func widen_tiles(types: Dictionary) -> void:
	var changed: Array[Vector2i] = []
	for t_v: Variant in types:
		var t: Vector2i = t_v as Vector2i
		if extras.historic.has(t):
			continue
		road_tiles[t] = str(types[t_v])
		tile_layer.set_value(t.x, t.y, float(int(get_road_def(str(types[t_v])).get("id", 0))))
		changed.append(t)
	if not changed.is_empty():
		update_local(changed)


## Turns a highway or bridge tile into a ramp, so traffic can join the streets beside it.
func place_ramp(tile: Vector2i) -> bool:
	if not road_tiles.has(tile) or get_level(tile) == LEVEL_RAMP or extras.historic.has(tile):
		return false
	extras.levels[tile] = LEVEL_RAMP
	update_local([tile] as Array[Vector2i])
	return true


func remove_rect(rect: Rect2i) -> Array[Vector2i]:
	var clipped: Rect2i = rect.intersection(Rect2i(0, 0, width, height))
	var removed: Array[Vector2i] = []
	if not clipped.has_area():
		return removed
	for y: int in range(clipped.position.y, clipped.end.y):
		for x: int in range(clipped.position.x, clipped.end.x):
			var t: Vector2i = Vector2i(x, y)
			if road_tiles.has(t) and not extras.historic.has(t):
				road_tiles.erase(t)
				extras.erase_tile(t)
				tile_layer.set_value(x, y, 0.0)
				removed.append(t)
	if not removed.is_empty():
		extras.drop_broken_roundabouts()
		var touched: Array[Vector2i] = removed.duplicate()
		_settle_spans(touched)
		update_local(touched)
	return removed


## After roads went: a bridge or tunnel whose crossing road is gone gets an ordinary tile of its own there, and a crossing whose
## bridge is gone is forgotten. Every tile whose joins may differ is added to `touched`.
func _settle_spans(touched: Array[Vector2i]) -> void:
	for c_v: Variant in extras.span.keys():
		var c: Vector2i = c_v as Vector2i
		var i: int = int(extras.span[c])
		var ends: Array[Vector2i] = [_past_spans(c, (i + 2) % 4), _past_spans(c, i)]
		var flanks: Array[Vector2i] = span_flanks(c)
		if not flanks.is_empty() and road_tiles.has(c):
			continue
		if not flanks.is_empty():
			var deck_type: String = get_road_type(flanks[0])
			road_tiles[c] = deck_type
			tile_layer.set_value(c.x, c.y, float(int(get_road_def(deck_type).get("id", 1))))
			extras.levels[c] = get_level(flanks[0])
			if extras.one_way.has(flanks[0]):
				extras.one_way[c] = extras.one_way[flanks[0]]
		extras.span.erase(c)
		touched.append(c)
		touched.append_array(ends)


func total_upkeep() -> int:
	if _upkeep_dirty:
		_upkeep_dirty = false
		_cached_upkeep = 0
		for t_v: Variant in road_tiles.keys():
			# Existing regional infrastructure is maintained outside the city budget.
			if extras.historic.has(t_v):
				continue
			var r_t: String = str(road_tiles[t_v])
			_cached_upkeep += roundi(float(get_road_def(r_t).get("upkeep", 1)) * (LEVEL_COST[get_level(t_v as Vector2i)] if not extras.levels.is_empty() else 1.0))
	return _cached_upkeep


func load_from_bytes(bytes: PackedByteArray) -> void:
	tile_layer.from_bytes(bytes)
	road_tiles.clear()
	var id_to_name: Dictionary = {}
	for k_v: Variant in road_defs.keys():
		var def: Dictionary = road_defs[k_v] as Dictionary
		id_to_name[int(def.get("id", 0))] = str(k_v)
	for y: int in range(height):
		for x: int in range(width):
			var rid: int = int(tile_layer.get_value(x, y))
			if rid > 0 and id_to_name.has(rid):
				road_tiles[Vector2i(x, y)] = id_to_name[rid]
	rebuild_graph()


func rebuild_graph() -> void:
	revision += 1
	_deck_cache.clear()
	_slope_cache.clear()
	# Most cities have only flat ordinary streets; then every neighbouring road tile connects and the checks can be skipped.
	_special_roads = not extras.levels.is_empty()
	if not _special_roads:
		for rt_v: Variant in road_tiles.values():
			if is_highway(str(rt_v)):
				_special_roads = true
				break
	nodes.clear()
	edges.clear()
	adjacency.clear()
	_tile_to_edge.clear()
	_upkeep_dirty = true

	# Tiles in row order, sorted as packed integers (much faster than a custom comparison).
	var keys: PackedInt64Array = PackedInt64Array()
	for t_v: Variant in road_tiles.keys():
		var kt: Vector2i = t_v as Vector2i
		keys.append(int(kt.y) * 65536 + int(kt.x))
	keys.sort()
	var sorted_tiles: Array[Vector2i] = []
	sorted_tiles.resize(keys.size())
	_nbr_cache.clear()
	for i: int in range(keys.size()):
		var kk: int = keys[i]
		var tt: Vector2i = Vector2i(kk % 65536, kk / 65536)
		sorted_tiles[i] = tt
		_nbr_cache[tt] = _neighbors_of(tt)

	var next_node_id: int = 0
	for t: Vector2i in sorted_tiles:
		var nbrs: Array[Vector2i] = _nbr_cache[t] as Array[Vector2i]
		var is_node: bool = nbrs.size() != 2
		if not is_node:
			is_node = not _same_kind(t, nbrs[0]) or not _same_kind(t, nbrs[1])
		if is_node:
			nodes[t] = next_node_id
			adjacency[t] = []
			next_node_id += 1

	var visited_half: Dictionary = {}
	var visited_tiles: Dictionary = {}
	for t: Vector2i in sorted_tiles:
		if not nodes.has(t):
			continue
		for nxt: Vector2i in (_nbr_cache[t] as Array[Vector2i]):
			_trace_edge(t, nxt, visited_half, visited_tiles)

	# Handle closed pure cycles (every tile has degree 2 and no node reached them).
	for t: Vector2i in sorted_tiles:
		var nbrs: Array[Vector2i] = _nbr_cache[t] as Array[Vector2i]
		if not nodes.has(t) and not visited_tiles.has(t) and nbrs.size() == 2:
			nodes[t] = next_node_id
			adjacency[t] = []
			next_node_id += 1
			_trace_edge(t, nbrs[0], visited_half, visited_tiles)
	_next_node_id = next_node_id
	refresh_lanes()
	for edge: Dictionary in edges:
		_set_junction(edge)
	_nbr_cache.clear()
	renumbered.emit()


func _set_junction(edge: Dictionary) -> void:
	var j: float = 0.0
	if (adjacency.get(edge["from"], []) as Array).size() >= 3:
		j += 0.5
	if (adjacency.get(edge["to"], []) as Array).size() >= 3:
		j += 0.5
	edge["junction"] = j
	var a: Vector2 = _junction_numbers(edge["from"] as Vector2i)
	var b: Vector2 = _junction_numbers(edge["to"] as Vector2i)
	edge["jf_base"] = a.x
	edge["jf_cap"] = a.y
	edge["jt_base"] = b.x
	edge["jt_cap"] = b.y


## The closest road end or junction to a tile within `radius` tiles, or (-1, -1). Used to snap new roads onto existing ones.
func nearest_node(tile: Vector2i, radius: int) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	var best_d: int = 1 << 30
	for dy: int in range(-radius, radius + 1):
		for dx: int in range(-radius, radius + 1):
			var t: Vector2i = tile + Vector2i(dx, dy)
			if not nodes.has(t):
				continue
			var d: int = dx * dx + dy * dy
			if d < best_d:
				best_d = d
				best = t
	return best


## For a dead end: the direction a road continuing from it would run (a unit step, away from the road). (0, 0) for anything else.
func end_direction(node: Vector2i) -> Vector2i:
	var adj: Array = adjacency.get(node, []) as Array
	if adj.size() != 1:
		return Vector2i.ZERO
	var e: Dictionary = edges[int(adj[0])]
	var tl: Array = e["tiles"] as Array
	if tl.size() < 2:
		return Vector2i.ZERO
	var a: Vector2i
	var b: Vector2i
	if tl[0] == node:
		a = tl[0]
		b = tl[1]
	elif tl[tl.size() - 1] == node:
		a = tl[tl.size() - 1]
		b = tl[tl.size() - 2]
	else:
		return Vector2i.ZERO
	return Vector2i(signi(a.x - b.x), signi(a.y - b.y))


## The control a junction really has: the player's choice, a roundabout, or automatic (lights where a bigger road meets, else stop signs).
func junction_control(node: Vector2i) -> String:
	if extras.roundabout.has(node):
		return "round"
	if extras.junction.has(node):
		return str(extras.junction[node])
	var result: String = "stop"
	for eid_v: Variant in (adjacency.get(node, []) as Array):
		var e: Dictionary = edges[int(eid_v)]
		if is_highway(str(e["road_type"])) or int(e["level"]) != LEVEL_GROUND:
			return "free"
		if str(e["road_type"]) != "street":
			result = "lights"
	return result


func is_junction(node: Vector2i) -> bool:
	return (adjacency.get(node, []) as Array).size() >= 3


## (minutes lost when quiet, cars it passes) for a junction, or (0, 0) for a node that is only a bend or an end.
func _junction_numbers(node: Vector2i) -> Vector2:
	var adj: Array = adjacency.get(node, []) as Array
	if adj.size() < 3:
		return Vector2.ZERO
	var biggest: float = 0.0
	for eid_v: Variant in adj:
		biggest = maxf(biggest, float(get_road_def(str(edges[int(eid_v)]["road_type"])).get("capacity", 400.0)))
	var control: String = junction_control(node)
	var ctrl: Dictionary = CONTROLS[control] as Dictionary
	var relief: float = 1.0
	var kept: float = 1.0
	for axis: int in [Flyovers.EAST_WEST, Flyovers.NORTH_SOUTH]:
		if Flyovers.level_at(self, node, axis) > 0 and not (axis == Flyovers.NORTH_SOUTH and Flyovers.is_turn(self, node)):
			relief *= Flyovers.RELIEF
			kept *= Flyovers.DELAY_KEPT
	if extras.footbridge.has(node):
		relief *= Footbridges.RELIEF
	var lane_mult: float = float(extras.lane_fit.get(node, 1.0)) if (extras.lanes.has(node) or extras.auto_lanes.has(node)) else 1.0
	var sig_eff: float = maxf(0.001, float(extras.signal_efficiency.get(node, 1.0))) if control == "lights" else 1.0
	var base_delay: float = float(ctrl["base"]) * kept / sig_eff
	var total_cap: float = biggest * float(ctrl["cap"]) * (lights_mult if control == "lights" else 1.0) * sig_eff * lane_mult * relief
	return Vector2(base_delay, total_cap)


func set_footbridge(node: Vector2i, add: bool) -> void:
	if add:
		extras.footbridge[node] = true
	else:
		extras.footbridge.erase(node)
	refresh_junction(node)


## Times the lights together, or not. Only junctions with lights pass more cars.
func set_lights_mult(value: float) -> void:
	if is_equal_approx(value, lights_mult):
		return
	lights_mult = value
	for edge: Dictionary in edges:
		_set_junction(edge)


## Works out again which turns the player's or automatic lanes forbid.
func refresh_lanes() -> void:
	_turn_bans.clear()
	var all_nodes: Dictionary = {}
	for node_v: Variant in extras.lanes:
		all_nodes[node_v] = true
	for node_v: Variant in extras.auto_lanes:
		all_nodes[node_v] = true
	for node_v: Variant in all_nodes:
		if LaneControl.can_control(self, node_v as Vector2i):
			var bans: Dictionary = LaneControl.bans(self, node_v as Vector2i)
			if not bans.is_empty():
				_turn_bans[node_v] = bans


func refresh_junction(node: Vector2i) -> void:
	for eid_v: Variant in adjacency.get(node, []) as Array:
		_set_junction(edges[int(eid_v)])


static func dir_between(from: Vector2i, to: Vector2i) -> int:
	return _dir_of(from, to)


## By which side of a junction a road meets it.
func arm_of(eid: int, node: Vector2i) -> int:
	var tiles: Array[Vector2i] = edges[eid]["tiles"] as Array[Vector2i]
	return _dir_of(node, tiles[1] if tiles[0] == node else tiles[tiles.size() - 2])


## Route searches keep one best way per place. Where turns are forbidden the way in matters, so such a junction counts as one place per
## road that leads into it. Those places are written as the junction's tile moved far off the map; place_tile gives the tile back.
func place_after(node: Vector2i, eid: int) -> Vector2i:
	return Vector2i(node.x + PLACE_STEP * (eid + 1), node.y) if eid >= 0 and _turn_bans.has(node) else node


static func place_tile(place: Vector2i) -> Vector2i:
	return Vector2i(place.x % PLACE_STEP, place.y)


func bans_turns() -> bool:
	return not _turn_bans.is_empty()


func may_turn(node: Vector2i, in_eid: int, out_eid: int) -> bool:
	if in_eid < 0 or out_eid < 0 or not _turn_bans.has(node):
		return true
	return (int((_turn_bans[node] as Dictionary)[arm_of(in_eid, node)]) & (1 << arm_of(out_eid, node))) != 0


## Sets the control of a junction. "auto" gives the choice back to the road network.
func set_junction_control(node: Vector2i, control: String) -> bool:
	if not is_junction(node) or extras.roundabout.has(node):
		return false
	if control == "auto":
		extras.junction.erase(node)
	elif control == "stop" or control == "lights":
		extras.junction[node] = control
	else:
		return false
	if junction_control(node) != "lights":
		extras.signal_plans.erase(node)
		extras.signal_efficiency.erase(node)
	for eid_v: Variant in (adjacency[node] as Array):
		_set_junction(edges[int(eid_v)])
	return true


## How a junction is doing: control, cars through it, share of its limit used and minutes lost per car.
func junction_info(node: Vector2i, volumes: Dictionary) -> Dictionary:
	var nums: Vector2 = _junction_numbers(node)
	if nums.y <= 0.0:
		return {}
	var vol: float = float(volumes.get(node, 0.0))
	var ratio: float = vol / (nums.y * capacity_mult)
	var r: float = minf(ratio, 2.0)
	var out: Dictionary = {
		"control": junction_control(node),
		"volume": vol,
		"limit": nums.y * capacity_mult,
		"ratio": ratio,
		"delay_min": nums.x + JUNCTION_QUEUE_MIN * r * r,
		"lane_fit": float(extras.lane_fit.get(node, 1.0)),
	}
	if junction_control(node) == "lights" and extras.signal_plans.has(node):
		out["signal_plan"] = extras.signal_plans[node]
		out["signal_eff"] = float(extras.signal_efficiency.get(node, 1.0))
	return out


## Neighbours of a road tile, remembered while the graph is being rebuilt.
func _nbrs(tile: Vector2i) -> Array[Vector2i]:
	if _nbr_cache.has(tile):
		return _nbr_cache[tile] as Array[Vector2i]
	var out: Array[Vector2i] = _neighbors_of(tile)
	_nbr_cache[tile] = out
	return out


## Brings the road graph up to date after a few tiles changed, redoing only the stretches next to them. The result is the same
## network as rebuild_graph() makes (the edge numbers and node numbers may differ).
func update_local(changed: Array[Vector2i]) -> void:
	revision += 1
	if changed.is_empty():
		return
	if changed.size() > LOCAL_LIMIT or edges.is_empty():
		rebuild_graph()
		return
	var region: Dictionary = {}
	for t: Vector2i in changed:
		region[t] = true
		for d: Vector2i in DIRS:
			region[t + d] = true
			if extras.span.has(t + d):
				region[_past_spans(t, DIRS.find(d))] = true
	var affected: Dictionary = {}
	for t_v: Variant in region.keys():
		var rt: Vector2i = t_v as Vector2i
		var e: int = int(_tile_to_edge.get(rt, -1))
		if e >= 0:
			affected[e] = true
		if nodes.has(rt):
			for e2_v: Variant in (adjacency[rt] as Array):
				affected[int(e2_v)] = true
	var affected_tiles: int = 0
	for e_v: Variant in affected.keys():
		affected_tiles += (edges[int(e_v)]["tiles"] as Array).size()
	if road_tiles.size() > 400 and affected_tiles * 3 > road_tiles.size():
		rebuild_graph()
		return

	_deck_cache.clear()
	_slope_cache.clear()
	_upkeep_dirty = true
	_nbr_cache.clear()
	if not _special_roads:
		for t: Vector2i in changed:
			if extras.levels.has(t) or is_highway(str(road_tiles.get(t, ""))):
				_special_roads = true
				break

	var frontier: Dictionary = {}
	var freed: Array[Vector2i] = []
	var ids: Array = affected.keys()
	ids.sort()
	for i: int in range(ids.size() - 1, -1, -1):
		var id: int = int(ids[i])
		var edge: Dictionary = edges[id]
		var tiles: Array[Vector2i] = edge["tiles"] as Array[Vector2i]
		for k: int in range(1, tiles.size() - 1):
			if int(_tile_to_edge.get(tiles[k], -1)) == id:
				_tile_to_edge.erase(tiles[k])
			freed.append(tiles[k])
		for key: String in ["from", "to"]:
			var p: Vector2i = edge[key] as Vector2i
			if adjacency.has(p):
				(adjacency[p] as Array).erase(id)
			if road_tiles.has(p):
				frontier[p] = true
			if key == "from" and (edge["to"] as Vector2i) == p:
				break
		var last: int = edges.size() - 1
		if id != last:
			var moved: Dictionary = edges[last]
			edges[id] = moved
			moved["id"] = id
			for key2: String in ["from", "to"]:
				var q: Vector2i = moved[key2] as Vector2i
				var lst: Array = adjacency[q] as Array
				var at: int = lst.find(last)
				if at >= 0:
					lst[at] = id
				if key2 == "from" and (moved["to"] as Vector2i) == q:
					break
			var mt: Array[Vector2i] = moved["tiles"] as Array[Vector2i]
			for k2: int in range(1, mt.size() - 1):
				_tile_to_edge[mt[k2]] = id
		edges.pop_back()

	for t_v: Variant in region.keys():
		var rt2: Vector2i = t_v as Vector2i
		if road_tiles.has(rt2):
			var nbrs: Array[Vector2i] = _nbrs(rt2)
			var is_node: bool = nbrs.size() != 2
			if not is_node:
				is_node = not _same_kind(rt2, nbrs[0]) or not _same_kind(rt2, nbrs[1])
			if is_node and not nodes.has(rt2):
				nodes[rt2] = _next_node_id
				_next_node_id += 1
				adjacency[rt2] = []
			elif not is_node and nodes.has(rt2):
				nodes.erase(rt2)
				adjacency.erase(rt2)
		else:
			nodes.erase(rt2)
			adjacency.erase(rt2)
			_tile_to_edge.erase(rt2)

	var first_new: int = edges.size()
	var starts: Dictionary = {}
	for p_v: Variant in frontier.keys():
		if nodes.has(p_v):
			starts[p_v] = true
	for t_v: Variant in region.keys():
		if nodes.has(t_v):
			starts[t_v] = true
	var visited_half: Dictionary = {}
	var visited_tiles: Dictionary = {}
	for s_v: Variant in starts.keys():
		var st: Vector2i = s_v as Vector2i
		for nxt: Vector2i in _nbrs(st):
			if not _step_covered(st, nxt):
				_trace_edge(st, nxt, visited_half, visited_tiles)
	# Closed rings that lost every junction.
	var check: Array[Vector2i] = freed.duplicate()
	for t_v: Variant in region.keys():
		check.append(t_v as Vector2i)
	for ct: Vector2i in check:
		if road_tiles.has(ct) and not nodes.has(ct) and not _tile_to_edge.has(ct):
			if _nbrs(ct).size() == 2:
				# A ring with no junction on it is numbered after all the other roads, which is easiest to get right by starting afresh.
				rebuild_graph()
				return
	_canonical_order(first_new)
	refresh_lanes()
	for s2_v: Variant in starts.keys():
		for e3_v: Variant in (adjacency[s2_v] as Array):
			_set_junction(edges[int(e3_v)])
	_nbr_cache.clear()
	renumbered.emit()


## Direction index from a tile to the next one of its road, which is further than one step away across a bridge's crossing.
static func _dir_of(from: Vector2i, to: Vector2i) -> int:
	return maxi(0, DIRS.find(Vector2i(signi(to.x - from.x), signi(to.y - from.y))))


static func _tile_key(t: Vector2i) -> int:
	return t.y * 65536 + t.x


## Puts the edges in the order rebuild_graph() would number them, so a city plays the same however its roads were built.
func _canonical_order(first_new: int) -> void:
	for i: int in range(first_new, edges.size()):
		var e: Dictionary = edges[i]
		var a: Vector2i = e["from"] as Vector2i
		var b: Vector2i = e["to"] as Vector2i
		var tiles: Array[Vector2i] = e["tiles"] as Array[Vector2i]
		var flip: bool = false
		if a != b:
			flip = _tile_key(a) > _tile_key(b)
		else:
			flip = _dir_of(a, tiles[tiles.size() - 2]) < _dir_of(a, tiles[1])
		if flip:
			tiles.reverse()
			e["from"] = b
			e["to"] = a
			e["flow"] = -int(e["flow"])
			# A short edge between two kinds of road takes its kind from the tile it leaves by, so it must follow the new direction.
			var r_type: String = str(road_tiles[tiles[1]])
			var def: Dictionary = get_road_def(r_type)
			e["road_type"] = r_type
			e["speed_kph"] = minf(float(def.get("speed_kph", 30.0)), ROUNDABOUT_KPH) if is_roundabout(tiles[1]) else float(def.get("speed_kph", 30.0))
			_set_room(e)
			e["level"] = get_level(tiles[1]) if tiles.size() > 2 else get_level(tiles[0])
			e["roundabout"] = is_roundabout(tiles[1])
	var keys: PackedInt64Array = PackedInt64Array()
	for i: int in range(edges.size()):
		var e2: Dictionary = edges[i]
		var f: Vector2i = e2["from"] as Vector2i
		var tl: Array[Vector2i] = e2["tiles"] as Array[Vector2i]
		keys.append((_tile_key(f) * 4 + _dir_of(f, tl[1])) * 65536 + i)
	keys.sort()
	var moved: bool = false
	for i: int in range(keys.size()):
		if int(keys[i] % 65536) != i:
			moved = true
			break
	if not moved:
		return
	var fresh: Array[Dictionary] = []
	var old_ids: PackedInt32Array = PackedInt32Array()
	for i: int in range(keys.size()):
		var oid: int = int(keys[i] % 65536)
		old_ids.append(oid)
		fresh.append(edges[oid])
	edges.assign(fresh)
	for i: int in range(edges.size()):
		edges[i]["id"] = i
	for n_v: Variant in adjacency.keys():
		(adjacency[n_v] as Array).clear()
	for i: int in range(edges.size()):
		var e3: Dictionary = edges[i]
		(adjacency[e3["from"]] as Array).append(i)
		if (e3["to"] as Vector2i) != (e3["from"] as Vector2i):
			(adjacency[e3["to"]] as Array).append(i)
		if old_ids[i] != i:
			var t3: Array[Vector2i] = e3["tiles"] as Array[Vector2i]
			for k: int in range(1, t3.size() - 1):
				_tile_to_edge[t3[k]] = i


## Whether a stretch of road already leaves node `from` through tile `first`.
func _step_covered(from: Vector2i, first: Vector2i) -> bool:
	for eid_v: Variant in (adjacency[from] as Array):
		var e: Dictionary = edges[int(eid_v)]
		var tiles: Array[Vector2i] = e["tiles"] as Array[Vector2i]
		if (e["from"] as Vector2i) == from and tiles[1] == first:
			return true
		if (e["to"] as Vector2i) == from and tiles[tiles.size() - 2] == first:
			return true
	return false


func _same_kind(a: Vector2i, b: Vector2i) -> bool:
	if not _special_roads and extras.one_way.is_empty() and extras.roundabout.is_empty():
		return road_tiles[a] == road_tiles[b]
	return str(road_tiles[a]) == str(road_tiles[b]) and get_level(a) == get_level(b) \
		and extras.one_way.has(a) == extras.one_way.has(b) and extras.roundabout.has(a) == extras.roundabout.has(b)


## +1 when traffic may only go from the edge's first tile to its last, -1 for the other way, 0 for both ways.
func _edge_flow(path: Array[Vector2i]) -> int:
	if extras.one_way.is_empty():
		return 0
	var score: int = 0
	for i: int in range(path.size()):
		var d: int = int(extras.one_way.get(path[i], -1))
		if d < 0:
			continue
		# A junction at either end belongs to several streets, so it does not decide this one's direction.
		if (i == 0 or i == path.size() - 1) and _nbrs(path[i]).size() >= 3:
			continue
		var dir: Vector2i = DIRS[d]
		if i + 1 < path.size() and path[i + 1] - path[i] == dir:
			score += 1
		elif i > 0 and path[i - 1] - path[i] == dir:
			score -= 1
	return signi(score)


## Whether a vehicle standing at the node `from_node` may drive onto this edge.
func edge_enterable(edge: Dictionary, from_node: Vector2i) -> bool:
	var flow: int = int(edge.get("flow", 0))
	if flow == 0:
		return true
	if (edge["from"] as Vector2i) == (edge["to"] as Vector2i):
		return true
	return from_node == ((edge["from"] as Vector2i) if flow > 0 else (edge["to"] as Vector2i))


func _half_key(a: Vector2i, b: Vector2i) -> String:
	return "%d,%d>%d,%d" % [a.x, a.y, b.x, b.y]


func _trace_edge(start_node: Vector2i, first_step: Vector2i, visited_half: Dictionary, visited_tiles: Dictionary) -> void:
	if visited_half.has(_half_key(start_node, first_step)):
		return
	var path: Array[Vector2i] = [start_node, first_step]
	visited_tiles[start_node] = true
	visited_tiles[first_step] = true
	var prev: Vector2i = start_node
	var curr: Vector2i = first_step
	var r_type: String = str(road_tiles[first_step])

	while not nodes.has(curr):
		var nbrs: Array[Vector2i] = _nbrs(curr)
		var nxt: Vector2i = nbrs[0] if nbrs[0] != prev else nbrs[1]
		prev = curr
		curr = nxt
		path.append(curr)
		visited_tiles[curr] = true
		if curr == start_node:
			break

	visited_half[_half_key(start_node, first_step)] = true
	visited_half[_half_key(curr, prev)] = true

	var edge_id: int = edges.size()
	var def: Dictionary = get_road_def(r_type)
	var edge: Dictionary = {
		"id": edge_id,
		"from": start_node,
		"to": curr,
		"tiles": path,
		"road_type": r_type,
		"length_m": float(maxi(1, _path_steps(path))) * tile_size,
		"speed_kph": minf(float(def.get("speed_kph", 30.0)), ROUNDABOUT_KPH) if is_roundabout(first_step) else float(def.get("speed_kph", 30.0)),
		"flow": _edge_flow(path),
		"level": get_level(first_step) if path.size() > 2 else get_level(start_node),
		"roundabout": is_roundabout(first_step),
	}
	_set_room(edge)
	edges.append(edge)
	(adjacency[start_node] as Array).append(edge_id)
	if curr != start_node:
		(adjacency[curr] as Array).append(edge_id)
	for i: int in range(1, path.size() - 1):
		_tile_to_edge[path[i]] = edge_id


## Whether this stretch has a lane to spare for buses.
func can_have_bus_lane(eid: int) -> bool:
	var edge: Dictionary = edges[eid]
	var r_type: String = str(edge["road_type"])
	if (edge["tiles"] as Array).size() < 3 or bool(edge["roundabout"]) or not get_road_def(r_type).has("bus_lane_keeps"):
		return false
	return r_type != "road" or int(edge["flow"]) != 0


func has_bus_lane(tile: Vector2i) -> bool:
	return extras.bus_lane.has(tile) and _tile_to_edge.has(tile) and bool(edges[int(_tile_to_edge[tile])]["bus_lane"])


## Gives a stretch a bus lane or takes it away. Returns the tiles it changed; the junctions at its ends stay as they are.
func set_bus_lane(eid: int, on: bool) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = edges[eid]["tiles"] as Array[Vector2i]
	var inner: Array[Vector2i] = tiles.slice(1, tiles.size() - 1)
	for t: Vector2i in inner:
		if on:
			extras.bus_lane[t] = true
		else:
			extras.bus_lane.erase(t)
	_set_room(edges[eid])
	return inner


## How many cars a day the stretch has room for, and whether it has a bus lane: at least half of its tiles must be marked.
## Tiles where a bus halts in the traffic lane, see Transit.mark_stops. Worked out from the lines, never saved.
var kerb_stops: Dictionary = {}
const STOPPED_BUS_KEEPS: float = 0.92


func set_kerb_stops(tiles: Dictionary) -> bool:
	if tiles.hash() == kerb_stops.hash():
		return false
	kerb_stops = tiles
	for e: Dictionary in edges:
		_set_room(e)
	return true


func _set_room(edge: Dictionary) -> void:
	var def: Dictionary = get_road_def(str(edge["road_type"]))
	var tiles: Array[Vector2i] = edge["tiles"] as Array[Vector2i]
	var marked: int = 0
	if not extras.bus_lane.is_empty() and def.has("bus_lane_keeps") and (str(edge["road_type"]) != "road" or int(edge["flow"]) != 0):
		for i: int in range(1, tiles.size() - 1):
			marked += int(extras.bus_lane.has(tiles[i]))
	edge["bus_lane"] = marked > 0 and marked * 2 >= tiles.size() - 2
	edge["capacity"] = float(def.get("capacity", 400.0)) * (float(def["bus_lane_keeps"]) if bool(edge["bus_lane"]) else 1.0)
	if not kerb_stops.is_empty() and not bool(edge["bus_lane"]):
		for t: Vector2i in tiles:
			if kerb_stops.has(t):
				edge["capacity"] = float(edge["capacity"]) * STOPPED_BUS_KEEPS
				break
	if not extras.flyover.is_empty():
		var over: int = 0
		for i: int in range(1, tiles.size() - 1):
			var axis: int = Flyovers.EAST_WEST if tiles[i + 1].x != tiles[i - 1].x else Flyovers.NORTH_SOUTH
			over += int(Flyovers.level_at(self, tiles[i], axis) > 0)
		if over > 0 and over * 2 >= tiles.size() - 2:
			edge["capacity"] = float(edge["capacity"]) + Flyovers.ROOM # the lanes overhead
	if not extras.flyover.is_empty():
		for i: int in range(1, tiles.size() - 1):
			if (int(extras.flyover.get(tiles[i], 0)) & Flyovers.RAMP) != 0:
				edge["capacity"] = float(edge["capacity"]) + Flyovers.RAMP_ROOM # cars join and leave part way
	if not extras.middle.is_empty():
		var used: Dictionary = {}
		for t: Vector2i in tiles:
			if extras.middle.has(t) and not RoadReshape.covered(self, t):
				used[extras.middle[t]] = int(used.get(extras.middle[t], 0)) + 1
		for use: Variant in used:
			# Most of the stretch between its junctions has to be reshaped before it slows anybody.
			if int(used[use]) * 2 >= tiles.size() - 2:
				edge["capacity"] = float(edge["capacity"]) * RoadReshape.room_kept(str(edge["road_type"]), int(edge["flow"]) != 0, str(use))
	if not extras.side.is_empty():
		edge["capacity"] = float(edge["capacity"]) * SideWalks.room_kept(self, str(edge["road_type"]), tiles)
	if not extras.rail.is_empty():
		var on_rail: int = 0
		for t: Vector2i in tiles:
			on_rail += int(extras.rail.has(t))
		if on_rail * 2 >= tiles.size() - 2 and on_rail > 0:
			# The rails take the middle lane each way.
			var lanes: int = int(LaneControl.LANES_OF.get(str(edge["road_type"]), 2))
			edge["capacity"] = float(edge["capacity"]) * float(maxi(1, lanes - 1)) / float(lanes)


## Gives the middle of these tiles a use, or back to the cars with "open".
func set_middle(tiles: Array[Vector2i], use: String) -> void:
	for t: Vector2i in tiles:
		if use == "open":
			extras.middle.erase(t)
		else:
			extras.middle[t] = use
	for e: Dictionary in edges:
		_set_room(e)


## Puts a flyover of this level over these tiles, along one axis; level 0 takes it down.
func set_flyover(values: Dictionary) -> void:
	for t: Vector2i in values:
		if int(values[t]) == 0:
			extras.flyover.erase(t)
		else:
			extras.flyover[t] = int(values[t])
	for t: Vector2i in values:
		if not extras.flyover.has(t) and extras.middle.has(t) and not RoadReshape.fits(self, t):
			extras.middle.erase(t) # nothing covers it now, and the cars need the lane
	for e: Dictionary in edges:
		_set_junction(e)
		_set_room(e)


## Widens footpaths into the outside lane, or gives the lane back where the value is 0.
func set_side(values: Dictionary) -> void:
	for t: Vector2i in values:
		if int(values[t]) == 0:
			extras.side.erase(t)
		else:
			extras.side[t] = int(values[t])
	for e: Dictionary in edges:
		_set_room(e)


## Where railways run down the middle of roads now. Returns the tiles that changed.
func set_rail(tiles: Dictionary) -> Array[Vector2i]:
	var changed: Array[Vector2i] = []
	for t_v: Variant in tiles:
		if not extras.rail.has(t_v):
			changed.append(t_v as Vector2i)
	for t_v: Variant in extras.rail:
		if not tiles.has(t_v):
			changed.append(t_v as Vector2i)
	if not changed.is_empty():
		extras.rail = tiles
		for t_v: Variant in tiles:
			extras.middle.erase(t_v) # the rails have it now
		for e: Dictionary in edges:
			_set_room(e)
	return changed


## Number of tile steps along a path (a deck over a road counts for two).
func _path_steps(path: Array[Vector2i]) -> int:
	if extras.span.is_empty():
		return path.size() - 1
	var steps: int = 0
	for i: int in range(1, path.size()):
		var dv: Vector2i = path[i] - path[i - 1]
		steps += absi(dv.x) + absi(dv.y)
	return steps


func _neighbors_of(tile: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d: Vector2i in DIRS:
		var nb: Vector2i = tile + d
		if road_tiles.has(nb) and connects(tile, nb):
			out.append(nb)
		elif not extras.span.is_empty():
			var far: Vector2i = _jump_to(tile, DIRS.find(d))
			if far != NO_TILE:
				out.append(far)
	return out


func nearest_road_tile(tile: Vector2i) -> Vector2i:
	if road_tiles.has(tile):
		return tile
	for d: Vector2i in DIRS:
		var nb: Vector2i = tile + d
		if road_tiles.has(nb):
			return nb
	return Vector2i(-1, -1)


func get_edge_for_tile(tile: Vector2i) -> int:
	return int(_tile_to_edge.get(tile, -1))


func get_edge_minutes(eid: int, volume: float) -> float:
	if eid < 0 or eid >= edges.size():
		return INF
	return _edge_minutes(edges[eid], volume)


func find_shortest_path(start_tile: Vector2i, end_tile: Vector2i, edge_volumes: Dictionary = {}) -> Dictionary:
	var s_road: Vector2i = nearest_road_tile(start_tile)
	var e_road: Vector2i = nearest_road_tile(end_tile)
	if s_road.x < 0 or e_road.x < 0:
		return {"reachable": false, "minutes": INF, "edge_ids": [], "tiles": []}
	if s_road == e_road:
		return {"reachable": true, "minutes": 0.0, "edge_ids": [], "tiles": [s_road]}

	var dist: Dictionary = {}
	var prev_tile: Dictionary = {}
	var prev_edge: Dictionary = {}
	var open: MinHeap = MinHeap.new()

	var start_anchors: Array[Dictionary] = _tile_anchors(s_road, edge_volumes, true)
	for anc: Dictionary in start_anchors:
		var n_pos: Vector2i = place_after(anc["node"] as Vector2i, int(anc["edge_id"]))
		var cost_m: float = float(anc["minutes"])
		if not dist.has(n_pos) or cost_m < float(dist[n_pos]):
			dist[n_pos] = cost_m
			prev_tile[n_pos] = s_road
			prev_edge[n_pos] = int(anc["edge_id"])
			open.push(cost_m, n_pos)

	# Once every place nearer than the best way in has been looked at, no shorter route can turn up and the search stops.
	var end_anchors: Array[Dictionary] = _tile_anchors(e_road, edge_volumes, false)
	var best_end_cost: float = INF
	var best_end_node: Vector2i = Vector2i(-1, -1)
	var best_end_eid: int = -1
	var some_banned: bool = bans_turns()

	while not open.is_empty():
		var best_d: float = open.peek_key()
		var u: Vector2i = open.pop() as Vector2i
		if best_d > float(dist[u]):
			continue # a shorter way to this place was found since
		if best_d > best_end_cost:
			break
		var node: Vector2i = place_tile(u)
		var came_by: int = int(prev_edge.get(u, -1))
		for anc: Dictionary in end_anchors:
			if (anc["node"] as Vector2i) == node and best_d + float(anc["minutes"]) < best_end_cost and may_turn(node, came_by, int(anc["edge_id"])):
				best_end_cost = best_d + float(anc["minutes"])
				best_end_node = u
				best_end_eid = int(anc["edge_id"])

		var adj_edges: Array = adjacency.get(node, []) as Array
		for eid_v: Variant in adj_edges:
			var eid: int = int(eid_v)
			var edge: Dictionary = edges[eid]
			if eid == came_by or not edge_enterable(edge, node) or (some_banned and not may_turn(node, came_by, eid)):
				continue
			var v: Vector2i = edge["to"] as Vector2i if (edge["from"] as Vector2i) == node else (edge["from"] as Vector2i)
			if some_banned:
				v = place_after(v, eid)
			var w: float = _edge_minutes(edge, float(edge_volumes.get(eid, 0.0)))
			var nd: float = best_d + w
			if not dist.has(v) or nd < float(dist[v]):
				dist[v] = nd
				prev_tile[v] = u
				prev_edge[v] = eid
				open.push(nd, v)

	# Handle same-edge direct route without crossing a node.
	if _tile_to_edge.has(s_road) and _tile_to_edge.has(e_road) and int(_tile_to_edge[s_road]) == int(_tile_to_edge[e_road]) \
			and _direction_ok(edges[int(_tile_to_edge[s_road])], edges[int(_tile_to_edge[s_road])]["tiles"].find(s_road), edges[int(_tile_to_edge[s_road])]["tiles"].find(e_road)):
		var same_eid: int = int(_tile_to_edge[s_road])
		var edge: Dictionary = edges[same_eid]
		var path_tiles: Array[Vector2i] = edge["tiles"] as Array[Vector2i]
		var idx_a: int = path_tiles.find(s_road)
		var idx_b: int = path_tiles.find(e_road)
		var frac: float = float(absi(idx_b - idx_a)) / float(maxi(1, path_tiles.size() - 1))
		var mins: float = _edge_minutes(edge, float(edge_volumes.get(same_eid, 0.0))) * frac
		return {"reachable": true, "minutes": mins, "edge_ids": [same_eid], "tiles": _slice_edge_tiles(path_tiles, idx_a, idx_b)}

	if best_end_cost == INF:
		return {"reachable": false, "minutes": INF, "edge_ids": [], "tiles": []}

	var edge_ids: Array[int] = []
	if best_end_eid >= 0:
		edge_ids.append(best_end_eid)
	var cur: Vector2i = best_end_node
	while prev_tile.has(cur):
		var pe: int = int(prev_edge.get(cur, -1))
		if pe >= 0 and (edge_ids.is_empty() or edge_ids[edge_ids.size() - 1] != pe):
			edge_ids.append(pe)
		var p: Vector2i = prev_tile[cur] as Vector2i
		if p == s_road:
			break
		cur = p
	edge_ids.reverse()
	return {"reachable": true, "minutes": best_end_cost, "edge_ids": edge_ids, "tiles": trip_tiles(s_road, e_road, edge_ids)}


## Whether moving from tile index a to tile index b along an edge goes with the flow of a one-way street.
func _direction_ok(edge: Dictionary, a: int, b: int) -> bool:
	var flow: int = int(edge.get("flow", 0))
	return flow == 0 or (flow > 0 and b >= a) or (flow < 0 and b <= a)


func _tile_anchors(tile: Vector2i, edge_volumes: Dictionary, leaving: bool = true) -> Array[Dictionary]:
	if nodes.has(tile):
		return [{"node": tile, "minutes": 0.0, "edge_id": -1}]
	if not _tile_to_edge.has(tile):
		return []
	var eid: int = int(_tile_to_edge[tile])
	var edge: Dictionary = edges[eid]
	var path_tiles: Array[Vector2i] = edge["tiles"] as Array[Vector2i]
	var idx: int = path_tiles.find(tile)
	var total_steps: float = float(maxi(1, path_tiles.size() - 1))
	var full_min: float = _edge_minutes(edge, float(edge_volumes.get(eid, 0.0)))
	var out: Array[Dictionary] = []
	var flow: int = int(edge.get("flow", 0))
	# Leaving a one-way street's tile only goes on to the end it flows towards; arriving only comes from the end it flows from.
	if flow == 0 or (flow < 0) == leaving:
		out.append({"node": edge["from"], "minutes": full_min * (float(idx) / total_steps), "edge_id": eid})
	if flow == 0 or (flow > 0) == leaving:
		out.append({"node": edge["to"], "minutes": full_min * (float(path_tiles.size() - 1 - idx) / total_steps), "edge_id": eid})
	return out


func _edge_minutes(edge: Dictionary, volume: float) -> float:
	var length_km: float = float(edge["length_m"]) / 1000.0
	var speed_kph: float = maxf(5.0, float(edge["speed_kph"]))
	var cap: float = maxf(1.0, float(edge["capacity"]) * capacity_mult)
	var ratio: float = volume / cap
	# However bad the jam, cars still creep on at walking pace.
	var drive: float = length_km * 60.0 * minf((1.0 + 0.15 * pow(ratio, 4.0)) / speed_kph, 1.0 / JAM_KPH)
	var cap_a: float = float(edge.get("jf_cap", 0.0))
	if cap_a > 0.0:
		var r_a: float = minf(float(node_volumes.get(edge["from"], 0.0)) / (cap_a * capacity_mult), 2.0)
		drive += 0.5 * (float(edge["jf_base"]) + JUNCTION_QUEUE_MIN * r_a * r_a)
	var cap_b: float = float(edge.get("jt_cap", 0.0))
	if cap_b > 0.0:
		var r_b: float = minf(float(node_volumes.get(edge["to"], 0.0)) / (cap_b * capacity_mult), 2.0)
		drive += 0.5 * (float(edge["jt_base"]) + JUNCTION_QUEUE_MIN * r_b * r_b)
	return drive + float(edge.get("toll_minutes", 0.0)) + float(edge.get("wear_minutes", 0.0)) # see Tolls and RoadWear


## Minutes for a bus along part of a route, tile by tile. In a bus lane it passes the queue, also the one at the junction.
func bus_minutes(path: Array, from: int, to: int, volumes: Dictionary) -> float:
	var total: float = 0.0
	for i: int in range(from, to):
		var a: Vector2i = path[i] as Vector2i
		var b: Vector2i = path[i + 1] as Vector2i
		var eid: int = int(_tile_to_edge.get(a, _tile_to_edge.get(b, -1)))
		if eid < 0:
			for eid_v: Variant in adjacency.get(a, []) as Array:
				var ends: Dictionary = edges[int(eid_v)]
				if (ends["tiles"] as Array).size() == 2 and ((ends["from"] as Vector2i) == b or (ends["to"] as Vector2i) == b):
					eid = int(eid_v)
		if eid < 0:
			continue
		var edge: Dictionary = edges[eid]
		var minutes: float = 0.0
		if bool(edge["bus_lane"]):
			minutes = float(edge["length_m"]) * 0.06 / maxf(5.0, float(edge["speed_kph"])) + 0.5 * (float(edge.get("jf_base", 0.0)) + float(edge.get("jt_base", 0.0)))
		else:
			minutes = _edge_minutes(edge, float(volumes.get(eid, 0.0)))
		total += minutes / float((edge["tiles"] as Array).size() - 1)
	return total


func _slice_edge_tiles(path_tiles: Array[Vector2i], idx_a: int, idx_b: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var step: int = 1 if idx_b >= idx_a else -1
	for i: int in range(idx_a, idx_b + step, step):
		out.append(path_tiles[i])
	return out


## The road tiles of a trip along these edges. Trips begin and end part of the way along an edge.
func trip_tiles(s_road: Vector2i, e_road: Vector2i, edge_ids: Array[int]) -> Array[Vector2i]:
	var result: Array[Vector2i] = [s_road]
	for i: int in range(edge_ids.size()):
		var pts: Array[Vector2i] = edges[edge_ids[i]]["tiles"] as Array[Vector2i]
		var from: int = pts.find(result[result.size() - 1])
		if from < 0:
			continue
		var to: int = pts.find(e_road) if i == edge_ids.size() - 1 else -1
		if to < 0:
			to = _end_towards(edge_ids[i], edge_ids[i + 1], from) if i < edge_ids.size() - 1 else (0 if from == pts.size() - 1 else pts.size() - 1)
		for t: Vector2i in _slice_edge_tiles(pts, from, to):
			if t != result[result.size() - 1]:
				result.append(t)
	return result


## Which end of an edge (its first or last tile) leads on to the next one, for someone at tile number `from` of it.
func _end_towards(eid: int, next_eid: int, from: int) -> int:
	var edge: Dictionary = edges[eid]
	var next: Dictionary = edges[next_eid]
	var last: int = (edge["tiles"] as Array).size() - 1
	var at_start: bool = edge["from"] == next["from"] or edge["from"] == next["to"]
	var at_end: bool = edge["to"] == next["from"] or edge["to"] == next["to"]
	var flow: int = int(edge.get("flow", 0))
	if at_start and at_end:
		# Both ends meet the next road: a one-way street decides, else someone at one end is on the way to the other.
		if flow != 0:
			return last if flow > 0 else 0
		return last if from == 0 or (from != last and last - from < from) else 0
	return 0 if at_start else last
