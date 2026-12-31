class_name TransitPlanner
extends RefCounted
## Finds the quickest way by public transport, changing lines where stops lie close together. Works in rounds: everywhere you can be after one
## ride, then after two, then after three. All journeys from one street share the same search, so a big city stays quick.

const MAX_RIDES: int = 3
const LINK_TILES: int = 5 # how far people walk from one line's stop to another's
const MAX_SAVED: int = 1500

var _links: Dictionary = {} # line id -> per stop: [[other line, its stop, minutes on foot]]
var _links_ready: bool = false
var _from: Dictionary = {} # home tile key -> {line id: per stop [minutes, rides]}
var _funding_seen: float = -1.0


## Lines, stops, prices or journey times changed.
func forget(lines_changed: bool) -> void:
	_from.clear()
	if lines_changed:
		_links_ready = false


## The best journey between two tiles: {"minutes", "rides": [[line, from stop, to stop], ...]}, or {} when none is near enough.
func best(world: SimWorld, home: Vector2i, goal: Vector2i) -> Dictionary:
	var there: Array = world.transit.nearby(world, goal)
	if there.is_empty():
		return {}
	var reached: Dictionary = _reach(world, home)
	var least: float = INF
	var rides: Array = []
	for b_v: Variant in there:
		var b: Dictionary = b_v as Dictionary
		if not reached.has(b["line"]):
			continue
		var at: Array = (reached[b["line"]] as Array)[int(b["stop"])] as Array
		if not at.is_empty() and float(at[0]) + float(b["walk"]) < least:
			least = float(at[0]) + float(b["walk"])
			rides = at[1] as Array
	return {"minutes": least, "rides": rides} if least < INF else {}


func _reach(world: SimWorld, home: Vector2i) -> Dictionary:
	var funding: float = world.budget.get_funding("transit")
	if not is_equal_approx(funding, _funding_seen):
		forget(false)
		_funding_seen = funding
	var key: int = home.y * world.width + home.x
	if _from.has(key):
		return _from[key] as Dictionary
	var transit: TransitSystem = world.transit
	if not _links_ready:
		_find_links(world)
	var change_min: float = float(transit.cfg.get("change_minutes", 2.0))
	var reached: Dictionary = {}
	var boarding: Array = [] # [line, stop, minutes, rides so far]
	for a_v: Variant in transit.nearby(world, home):
		var a: Dictionary = a_v as Dictionary
		boarding.append([int(a["line"]), int(a["stop"]), float(a["walk"]), []])
	for ride: int in range(MAX_RIDES):
		var better: Dictionary = {} # [line, stop] pairs that this round improved
		for start_v: Variant in boarding:
			var start: Array = start_v as Array
			var id: int = int(start[0])
			var line: Dictionary = transit.lines[id] as Dictionary
			var cum: Array = line["cum"] as Array
			var on: int = int(start[1])
			if not reached.has(id):
				var none: Array = []
				for _i: int in range(cum.size()):
					none.append([])
				reached[id] = none
			var stops: Array = reached[id] as Array
			var fare_mult: float = 1.0 if ride == 0 else maxf(0.0, 1.0 - transit.transfer_discount)
			var aboard: float = float(start[2]) + transit.service_headway(world, line) * 0.5 + float(line["fare"]) * fare_mult * float(transit.cfg.get("fare_minutes_per_money", 10.0))
			for off: int in range(cum.size()):
				var t: float = aboard + absf(float(cum[off]) - float(cum[on]))
				if off != on and ((stops[off] as Array).is_empty() or t < float((stops[off] as Array)[0])):
					stops[off] = [t, (start[3] as Array) + [[id, on, off]]]
					better[Vector2i(id, off)] = true
		if ride == MAX_RIDES - 1:
			break
		var next: Dictionary = {}
		for spot_v: Variant in better:
			var spot: Vector2i = spot_v as Vector2i
			var here: Array = (reached[spot.x] as Array)[spot.y] as Array
			for link_v: Variant in (_links[spot.x] as Array)[spot.y] as Array:
				var link: Array = link_v as Array
				var to: Vector2i = Vector2i(int(link[0]), int(link[1]))
				var walk_time: float = float(link[2])
				var t: float = float(here[0]) + walk_time + change_min * (0.5 if walk_time <= 0.1 else 1.0) # a shared station or direct hub: seamless interchange
				if not next.has(to) or t < float((next[to] as Array)[2]):
					next[to] = [to.x, to.y, t, here[1]]
		boarding = next.values()
	if _from.size() > MAX_SAVED:
		_from.clear()
	_from[key] = reached
	return reached


func _find_links(world: SimWorld) -> void:
	_links.clear()
	_links_ready = true
	var cells: Dictionary = {} # stops by map square, so each stop only looks at those around it
	var lines: Dictionary = world.transit.lines
	for id_v: Variant in lines:
		var line: Dictionary = lines[id_v] as Dictionary
		var per_stop: Array = []
		var stops: Array = line["stops"] as Array
		for i: int in range(stops.size()):
			per_stop.append([])
			if bool(line.get("broken", false)):
				continue
			var cell: Vector2i = (stops[i] as Vector2i) / LINK_TILES
			if not cells.has(cell):
				cells[cell] = []
			(cells[cell] as Array).append([int(id_v), i, stops[i]])
		_links[int(id_v)] = per_stop
	var minutes_per_tile: float = world.terrain.tile_size / 1000.0 / float(world.transit.cfg.get("walk_kph", 4.8)) * 60.0 * 1.3
	for cell_v: Variant in cells:
		for a_v: Variant in cells[cell_v] as Array:
			var a: Array = a_v as Array
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					for b_v: Variant in cells.get((cell_v as Vector2i) + Vector2i(dx, dy), []) as Array:
						var b: Array = b_v as Array
						var apart: float = Vector2((a[2] as Vector2i) - (b[2] as Vector2i)).length()
						if int(a[0]) != int(b[0]) and apart <= float(LINK_TILES):
							((_links[int(a[0])] as Array)[int(a[1])] as Array).append([int(b[0]), int(b[1]), apart * minutes_per_tile])
