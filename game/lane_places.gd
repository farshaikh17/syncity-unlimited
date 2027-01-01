class_name LanePlaces
extends RefCounted
## One vehicle per lane and tile, so cars line up behind each other instead of driving through one another, and wait at red lights.
## Only what is seen: the simulation counts trips and doesn't know about single cars.

const NOBODY: int = -1
## Seconds of green for one direction, and the pause in between while the junction clears.
const GREEN_S: float = 7.0
const CLEAR_S: float = 1.2
const EMPTY_S: float = 1.0 # nobody came for this long: the road is empty
## Jammed cars crawl at this share of their speed.
const CRAWL: float = 0.16
const QUEUE_TILES: int = 4 # how far an overloaded junction slows the cars in front of it

var _width: int = 0
var _taken: PackedInt32Array = PackedInt32Array() # place -> vehicle
var _slow: PackedFloat32Array = PackedFloat32Array() # tile -> share of the normal speed at the busiest hour
var _lights: Dictionary = {} # tile index -> its number
var _crossings: Dictionary = {} # tile index -> true
var _asked: PackedFloat32Array = PackedFloat32Array() # when somebody last came to each light, east-west and north-south apart
var _clock: float = 0.0


## Empties every place and looks up where the roads are jammed.
func reset(world: SimWorld) -> void:
	_width = world.width
	_taken.resize(world.width * world.height * 8)
	_taken.fill(NOBODY)
	_slow.resize(world.width * world.height)
	_slow.fill(1.0)
	_lights.clear()
	_crossings.clear()
	var rg: RoadGraph = world.road_graph
	for eid_v: Variant in world.traffic.edge_volumes.keys():
		var eid: int = int(eid_v)
		if eid < 0 or eid >= rg.edges.size():
			continue
		var share: float = clampf(rg.get_edge_minutes(eid, 0.0) / maxf(0.0001, rg.get_edge_minutes(eid, float(world.traffic.edge_volumes[eid]))), CRAWL, 1.0)
		for t: Vector2i in (rg.edges[eid]["tiles"] as Array[Vector2i]):
			_slow_down(t, share)
	for node_v: Variant in rg.nodes.keys():
		var node: Vector2i = node_v as Vector2i
		if (rg.adjacency.get(node, []) as Array).size() >= 3:
			_crossings[node.y * _width + node.x] = true
		var info: Dictionary = rg.junction_info(node, world.traffic.node_volumes)
		if info.is_empty():
			continue
		if str(info["control"]) == "lights":
			_lights[node.y * _width + node.x] = _lights.size()
		var over: float = float(info["ratio"]) - 0.7
		if over <= 0.0:
			continue
		for eid_v: Variant in (rg.adjacency.get(node, []) as Array):
			var tiles: Array[Vector2i] = rg.edges[int(eid_v)]["tiles"] as Array[Vector2i]
			for i: int in range(mini(QUEUE_TILES, tiles.size())):
				_slow_down(tiles[i] if tiles[0] == node else tiles[tiles.size() - 1 - i], clampf(1.0 / (1.0 + 2.0 * over), CRAWL, 1.0))
	_asked.resize(_lights.size() * 2)
	_asked.fill(-100.0)


func _slow_down(t: Vector2i, share: float) -> void:
	var i: int = t.y * _width + t.x
	_slow[i] = minf(_slow[i], share)


func is_ready() -> bool:
	return _width > 0


func advance(delta: float) -> void:
	_clock += delta


## The place on a tile for someone heading this way. Avenues have an inner and an outer lane each way.
static func place(tile: Vector2i, heading: Vector3, outer: bool, width: int) -> int:
	var way: int = (0 if heading.x > 0.0 else 1) if absf(heading.x) > absf(heading.z) else (2 if heading.z > 0.0 else 3)
	return (tile.y * width + tile.x) * 8 + way * 2 + int(outer)


func speed_at(where: int) -> float:
	return _slow[where >> 3]


func is_crossing(where: int) -> bool:
	return _crossings.has(where >> 3)


func holder(where: int) -> int:
	return _taken[where]


## Who is on the same tile driving across the path of this place, or NOBODY. Cars going the same or the opposite way pass freely.
func crossing_holder(where: int) -> int:
	var first: int = (where >> 3) * 8 + (4 if ((where >> 1) & 3) < 2 else 0)
	for k: int in range(first, first + 4):
		if _taken[k] != NOBODY:
			return _taken[k]
	return NOBODY


func take(where: int, who: int) -> void:
	_taken[where] = who


func leave(where: int, who: int) -> void:
	if where >= 0 and _taken[where] == who:
		_taken[where] = NOBODY


## Whether a vehicle may drive onto this place now, coming from `from`. Only traffic lights ever say no.
func is_green(from: int, where: int) -> bool:
	var tile: int = where >> 3
	if not _lights.has(tile) or (from >> 3) == tile:
		return true
	# Heading east or west shares one green, north or south the other. Neighbouring junctions are not all green at once.
	var across: int = 0 if ((from >> 1) & 3) < 2 else 1
	var light: int = int(_lights[tile]) * 2
	_asked[light + across] = _clock
	# The light stays green for as long as nobody waits on the other road.
	if _clock - _asked[light + 1 - across] > EMPTY_S:
		return true
	var phase: float = _phase(tile, across)
	return phase >= 0.0 and phase < GREEN_S


## Every tile with traffic lights.
func light_tiles() -> Array:
	return _lights.keys()


## The lamp a light shows to traffic heading east or west (`across` 0) or north or south (1): 0 red, 1 amber, 2 green. Always what `is_green` answers a car that waits there.
func lamp(tile: int, across: int) -> int:
	var light: int = int(_lights[tile]) * 2
	var mine: bool = _clock - _asked[light + across] <= EMPTY_S
	var theirs: bool = _clock - _asked[light + 1 - across] <= EMPTY_S
	if mine != theirs:
		return 2 if mine else 0
	var phase: float = _phase(tile, across)
	if phase < 0.0 or phase >= GREEN_S + CLEAR_S:
		return 0
	return 2 if phase < GREEN_S else 1


## Seconds since this direction last turned green. Below zero, or more than green and clearing together, the other direction has its turn.
func _phase(tile: int, across: int) -> float:
	return fposmod(_clock + float(tile % 5) * 2.3, (GREEN_S + CLEAR_S) * 2.0) - float(across) * (GREEN_S + CLEAR_S)
