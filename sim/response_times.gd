class_name ResponseTimes
extends RefCounted
## How long police, fire engines and ambulances take to drive from their station with the traffic there is. Within TARGET
## minutes help counts in full; it fades to FLOOR at TOO_LONG. See docs/LIVING-SERVICES.md.

const KINDS: Array[String] = ["police", "fire", "health"]
const TARGET: float = 1.0
const TOO_LONG: float = 4.0
const FLOOR: float = 0.25
## Homes further than this from any road are left as they are.
const WALK_TILES: int = 4

## Times the roads as if empty, to tell a long way from a jam.
var free_flow: bool = false
## Per map tile: the road it is served from (-1 for none) and how far along that road it lies.
var tile_edge: PackedInt32Array = PackedInt32Array()
var tile_along: PackedFloat32Array = PackedFloat32Array()
var _roads_key: Array = []
var _minutes_key: Array = []
var _edge_minutes: PackedFloat32Array = PackedFloat32Array()
var _from: PackedInt32Array = PackedInt32Array()
var _to: PackedInt32Array = PackedInt32Array()
var _ways: Array = [] # node -> PackedInt32Array of (edge, node at the other end) pairs
var _calls: Dictionary = {} # road tile a station drives out from -> [minutes to each edge's start, to its end]


static func factor(minutes: float) -> float:
	return lerpf(1.0, FLOOR, clampf((minutes - TARGET) / (TOO_LONG - TARGET), 0.0, 1.0))


## Brings the road map and the driving times up to date. Cheap when nothing has changed.
func prepare(world: SimWorld) -> void:
	var rg: RoadGraph = world.road_graph
	var roads: Array = [world.get_instance_id(), rg.road_tiles.size(), rg.edges.size(), rg.revision]
	if roads != _roads_key:
		_roads_key = roads
		_map_roads(world)
		_minutes_key = []
	# Empty roads take the same time however much traffic there is, so those times are only redone when the roads change.
	var now: Array = [roads] if free_flow else [roads, world.traffic.counted, rg.capacity_mult]
	if now != _minutes_key:
		_minutes_key = now
		_time_roads(world)


func _map_roads(world: SimWorld) -> void:
	var rg: RoadGraph = world.road_graph
	var total: int = world.width * world.height
	tile_edge.resize(total)
	tile_edge.fill(-1)
	tile_along.resize(total)
	tile_along.fill(0.0)
	var front: PackedInt32Array = PackedInt32Array()
	for eid: int in range(rg.edges.size()):
		var tiles: Array = rg.edges[eid]["tiles"] as Array
		var last: float = float(maxi(1, tiles.size() - 1))
		for k: int in range(tiles.size()):
			var t: Vector2i = tiles[k] as Vector2i
			var i: int = t.y * world.width + t.x
			if tile_edge[i] < 0:
				tile_edge[i] = eid
				tile_along[i] = float(k) / last
				front.append(i)
	for step: int in range(WALK_TILES):
		var next: PackedInt32Array = PackedInt32Array()
		for i: int in front:
			var x: int = i % world.width
			for j: int in [i - 1 if x > 0 else -1, i + 1 if x < world.width - 1 else -1, i - world.width, i + world.width]:
				if j >= 0 and j < total and tile_edge[j] < 0:
					tile_edge[j] = tile_edge[i]
					tile_along[j] = tile_along[i]
					next.append(j)
		front = next


func _time_roads(world: SimWorld) -> void:
	var rg: RoadGraph = world.road_graph
	var count: int = rg.edges.size()
	_edge_minutes.resize(count)
	_from.resize(count)
	_to.resize(count)
	_calls.clear()
	var ids: Dictionary = {}
	_ways.clear()
	# The queues of the last finished count, never those of one half done.
	var queues: Dictionary = rg.node_volumes
	rg.node_volumes = {} if free_flow else world.traffic.node_volumes
	for eid: int in range(count):
		var edge: Dictionary = rg.edges[eid]
		_edge_minutes[eid] = rg.get_edge_minutes(eid, 0.0 if free_flow else float(world.traffic.edge_volumes.get(eid, 0.0)))
		for end: String in ["from", "to"]:
			if not ids.has(edge[end]):
				ids[edge[end]] = _ways.size()
				_ways.append(PackedInt32Array())
		var a: int = int(ids[edge["from"]])
		var b: int = int(ids[edge["to"]])
		_from[eid] = a
		_to[eid] = b
		if rg.edge_enterable(edge, edge["from"] as Vector2i):
			var out: PackedInt32Array = _ways[a]
			out.append(eid)
			out.append(b)
			_ways[a] = out
		if rg.edge_enterable(edge, edge["to"] as Vector2i):
			var back: PackedInt32Array = _ways[b]
			back.append(eid)
			back.append(a)
			_ways[b] = back
	rg.node_volumes = queues


## Driving minutes from this road tile to both ends of every road: [to the starts, to the ends]. INF when too long.
func from_station(world: SimWorld, road_tile: Vector2i) -> Array:
	if _calls.has(road_tile):
		return _calls[road_tile] as Array
	var node_minutes: PackedFloat64Array = PackedFloat64Array()
	node_minutes.resize(_ways.size())
	node_minutes.fill(INF)
	var open: MinHeap = MinHeap.new()
	var i: int = road_tile.y * world.width + road_tile.x
	var home: int = tile_edge[i]
	var along: float = tile_along[i]
	if home >= 0:
		for start: Array in [[_from[home], _edge_minutes[home] * along], [_to[home], _edge_minutes[home] * (1.0 - along)]]:
			if float(start[1]) < node_minutes[int(start[0])]:
				node_minutes[int(start[0])] = float(start[1])
				open.push(float(start[1]), int(start[0]))
	while not open.is_empty():
		var at: float = open.peek_key()
		var node: int = int(open.pop())
		if at > node_minutes[node] or at >= TOO_LONG:
			continue
		var ways: PackedInt32Array = _ways[node]
		for k: int in range(0, ways.size(), 2):
			var reached: float = at + _edge_minutes[ways[k]]
			var other: int = ways[k + 1]
			if reached < node_minutes[other]:
				node_minutes[other] = reached
				open.push(reached, other)
	var starts: PackedFloat32Array = PackedFloat32Array()
	var ends: PackedFloat32Array = PackedFloat32Array()
	starts.resize(_from.size())
	ends.resize(_from.size())
	for eid: int in range(_from.size()):
		starts[eid] = node_minutes[_from[eid]]
		ends[eid] = node_minutes[_to[eid]]
	# The station's own road: straight along it.
	if home >= 0:
		starts[home] = minf(starts[home], _edge_minutes[home] * along)
		ends[home] = minf(ends[home], _edge_minutes[home] * (1.0 - along))
	var out: Array = [starts, ends, home, along]
	_calls[road_tile] = out
	return out


## The quickest of many stations to one tile, found in a single search: {"index" into doors (-1: none), "minutes"}.
## Asking from_station() about every station instead costs a whole search each, which stalled big cities.
func nearest_station(world: SimWorld, doors: Array[Vector2i], i: int) -> Dictionary:
	var best: Dictionary = {"index": -1, "minutes": INF}
	var eid: int = tile_edge[i]
	if eid < 0:
		return best
	var node_minutes: PackedFloat64Array = PackedFloat64Array()
	node_minutes.resize(_ways.size())
	node_minutes.fill(INF)
	var source: PackedInt32Array = PackedInt32Array()
	source.resize(_ways.size())
	source.fill(-1)
	var open: MinHeap = MinHeap.new()
	var run: float = _edge_minutes[eid]
	for d: int in range(doors.size()):
		var j: int = doors[d].y * world.width + doors[d].x
		var home: int = tile_edge[j]
		if home < 0:
			continue
		var along: float = tile_along[j]
		# A station on the same road drives straight along it.
		if home == eid and run * absf(tile_along[i] - along) < float(best["minutes"]):
			best = {"index": d, "minutes": run * absf(tile_along[i] - along)}
		for start: Array in [[_from[home], _edge_minutes[home] * along], [_to[home], _edge_minutes[home] * (1.0 - along)]]:
			var node: int = int(start[0])
			if float(start[1]) < node_minutes[node]:
				node_minutes[node] = float(start[1])
				source[node] = d
				open.push(float(start[1]), node)
	while not open.is_empty():
		var at: float = open.peek_key()
		var node: int = int(open.pop())
		if at > node_minutes[node] or at >= TOO_LONG:
			continue
		var ways: PackedInt32Array = _ways[node]
		for k: int in range(0, ways.size(), 2):
			var reached: float = at + _edge_minutes[ways[k]]
			var other: int = ways[k + 1]
			if reached < node_minutes[other]:
				node_minutes[other] = reached
				source[other] = source[node]
				open.push(reached, other)
	for end: Array in [[_from[eid], run * tile_along[i]], [_to[eid], run * (1.0 - tile_along[i])]]:
		var m: float = node_minutes[int(end[0])] + float(end[1])
		if m < float(best["minutes"]):
			best = {"index": source[int(end[0])], "minutes": m}
	return best


## Minutes to the tile with this index from a station, given what from_station() returned. 0 where no road is near.
func to_tile(call: Array, i: int) -> float:
	var eid: int = tile_edge[i]
	if eid < 0:
		return 0.0
	var run: float = _edge_minutes[eid]
	var along: float = tile_along[i]
	if eid == int(call[2]):
		return run * absf(along - float(call[3]))
	return minf((call[0] as PackedFloat32Array)[eid] + run * along, (call[1] as PackedFloat32Array)[eid] + run * (1.0 - along))


## Changes only when a road is so full that driving times really differ.
static func jam_mark(world: SimWorld) -> int:
	var rg: RoadGraph = world.road_graph
	var jammed: Array[int] = []
	for eid: int in range(rg.edges.size()):
		var full: float = float(world.traffic.edge_volumes.get(eid, 0.0)) / maxf(1.0, float(rg.edges[eid].get("capacity", 1.0)) * rg.capacity_mult)
		if full > 1.0:
			jammed.append(eid)
			jammed.append(floori(full * 4.0))
	return hash(jammed) if not jammed.is_empty() else 0
