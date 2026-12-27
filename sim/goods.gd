class_name Goods
extends RefCounted
## Whether deliveries get through. A shop needs a road to a factory or to a way out of the city; a factory needs one to a shop
## or a way out. Cut off from both, it fails like a building without power. Deliveries stuck in jams cost shops and factories money.

const LATE_COST: float = 0.2 # share of their taxes lost when every delivery is very late

var cut_off: Dictionary = {} # building id -> true
var _area: PackedInt32Array = PackedInt32Array()
var _roads: int = 0 # hash of the roads _area was worked out from


var _keys: Array = []
var _here: Dictionary = {} # building id -> road area
var _gate: Dictionary = {}
var _shop: Dictionary = {}
var _factory: Dictionary = {}


## All at once, for a month that is not spread over the frames.
func step(world: SimWorld) -> void:
	step_part(world, 0, 1)


## The same work in `parts` pieces, so that a big city never stutters. The answer changes with the last piece.
func step_part(world: SimWorld, part: int, parts: int) -> void:
	var w: int = world.width
	if part == 0:
		# Roads change far less often than months pass.
		var now: int = hash([world.road_graph.tile_layer.raw_bytes(), world.road_graph.extras.levels.size(), world.road_graph.edges.size()])
		if now != _roads or _area.is_empty():
			_roads = now
			_area = _areas(world)
		_keys = world.buildings.keys()
		_here.clear()
		_gate.clear()
		_shop.clear()
		_factory.clear()
		for at: Vector2i in Freight.ways_out(world):
			_gate[_area[at.y * w + at.x]] = true
	for i: int in range(_keys.size() * part / parts, _keys.size() * (part + 1) / parts):
		if not world.buildings.has(_keys[i]):
			continue
		var b: Dictionary = world.buildings[_keys[i]] as Dictionary
		var cat: int = int(b["zone_cat"])
		if cat != Zones.Category.COMMERCIAL and cat != Zones.Category.INDUSTRIAL:
			continue
		var road: Vector2i = world.traffic.building_road_tile(b, world)
		if road.x < 0:
			continue
		var a: int = _area[road.y * w + road.x]
		_here[_keys[i]] = a
		if not bool(b.get("abandoned", false)) and int(b.get("jobs", 0)) > 0:
			(_shop if cat == Zones.Category.COMMERCIAL else _factory)[a] = true
	if part == parts - 1:
		_decide(world)


func _decide(world: SimWorld) -> void:
	cut_off.clear()
	for bid_v: Variant in _here:
		if not world.buildings.has(bid_v):
			continue
		var shop: bool = int((world.buildings[bid_v] as Dictionary)["zone_cat"]) == Zones.Category.COMMERCIAL
		var partners: Dictionary = _factory if shop else _shop
		var a: int = _here[bid_v]
		# Only a city that has somewhere to get goods from, or send them to, can be cut off from it.
		if not _gate.has(a) and not partners.has(a) and not (_gate.is_empty() and partners.is_empty()):
			cut_off[int(bid_v)] = true


## What shops and factories still earn when deliveries run late.
static func earnings(world: SimWorld) -> float:
	return 1.0 - LATE_COST * world.traffic.freight_late


## A number for every road tile; tiles joined by road share it.
static func _areas(world: SimWorld) -> PackedInt32Array:
	var w: int = world.width
	var road: PackedByteArray = world.road_graph.tile_layer.raw_bytes()
	var area: PackedInt32Array = PackedInt32Array()
	area.resize(road.size())
	area.fill(0)
	var next: int = 0
	for start: int in range(road.size()):
		if road[start] == 0 or area[start] != 0:
			continue
		next += 1
		area[start] = next
		var queue: PackedInt32Array = PackedInt32Array([start])
		var head: int = 0
		while head < queue.size():
			var i: int = queue[head]
			head += 1
			var x: int = i % w
			var y: int = i / w
			var a: Vector2i = Vector2i(x, y)
			for j: int in [i - w, i + w, i - 1 if x > 0 else -1, i + 1 if x < w - 1 else -1]:
				if j >= 0 and j < road.size() and road[j] != 0 and area[j] == 0:
					if world.road_graph.connects(a, Vector2i(j % w, j / w)):
						area[j] = next
						queue.append(j)
	return area
