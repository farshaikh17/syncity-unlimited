class_name ServiceGaps
extends RefCounted
## Who a service covers and, for a building it does not cover well, why not. It only reads what the simulation has worked
## out, and is made on demand for the map view and the info panel. See docs/LIVING-SERVICES.md.

enum Reason { COVERED, TOO_FAR, JAM, FULL, SHORT_STAFF, NO_ROAD }

## Coverage below this (of 255) counts as not covered: less than a quarter of full help.
const WEAK: float = 64.0
## A drive this much longer than on empty roads is the jam's fault.
const JAM_SLOWER: float = 1.25

var kind: String = ""
var _layer: GridLayer
var _waiting: Array[Dictionary] = [] # stations still to be looked at
var _score: PackedFloat32Array = PackedFloat32Array()
var _why: PackedByteArray = PackedByteArray()
var _free: ResponseTimes = ResponseTimes.new()


func _init() -> void:
	_free.free_flow = true


## Looks at every station of one kind: "police", "fire", "health" or "education".
func prepare(world: SimWorld, p_kind: String) -> void:
	begin(world, p_kind)
	step(world, _waiting.size())


## The same work in pieces, so that a big city's view never stutters.
func begin(world: SimWorld, p_kind: String) -> void:
	kind = p_kind
	match kind:
		"police":
			_layer = world.coverage_police_layer
		"fire":
			_layer = world.coverage_fire_layer
		"health":
			_layer = world.coverage_health_layer
		_:
			_layer = world.coverage_education_layer
	var total: int = world.width * world.height
	_score.resize(total)
	_score.fill(-1.0)
	_why.resize(total)
	_why.fill(Reason.TOO_FAR)
	_waiting.clear()
	for s_v: Variant in world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if str(s["category"]) == kind and int(s.get("capacity", 0)) > 0 and not s.has("broken") and not s.has("unfinished"):
			_waiting.append(s)


## Looks at up to this many more stations. True when all are done.
func step(world: SimWorld, count: int) -> bool:
	for n: int in range(mini(count, _waiting.size())):
		_look_at(world, _waiting.pop_back() as Dictionary)
	return _waiting.is_empty()


## Why the building on this tile is where it is. COVERED when help reaches it well.
func reason_at(world: SimWorld, tx: int, ty: int) -> Reason:
	if _layer.get_value(tx, ty) >= WEAK:
		return Reason.COVERED
	return _why[ty * world.width + tx] as Reason


func _look_at(world: SimWorld, s: Dictionary) -> void:
	var origin: Vector2i = s["origin"] as Vector2i
	var sz: Vector2i = s["size"] as Vector2i
	var far: Vector2i = origin + sz - Vector2i.ONE
	var funding: float = world.budget.get_funding(kind)
	var strength: float = ServicesSystem.strength(s)
	var full_r: int = ServicesSystem.reach(int(s["radius_tiles"]), funding)
	var staffed_r: int = maxi(1, roundi(float(full_r) * strength))
	var open: bool = world.services._beside_road(world, origin, sz)

	# Places: how many live in the circle against how many it can take, with and without the missing staff.
	var served: int = 0
	var seen: Dictionary = {}
	for y: int in range(maxi(0, origin.y - staffed_r), mini(world.height, far.y + staffed_r + 1)):
		var dy: int = maxi(0, maxi(origin.y - y, y - far.y))
		for x: int in range(maxi(0, origin.x - staffed_r), mini(world.width, far.x + staffed_r + 1)):
			var dx: int = maxi(0, maxi(origin.x - x, x - far.x))
			var bid: int = world.tile_to_building[y * world.width + x]
			if bid >= 0 and dx * dx + dy * dy <= staffed_r * staffed_r and not seen.has(bid) and world.buildings.has(bid):
				seen[bid] = true
				var b: Dictionary = world.buildings[bid] as Dictionary
				if not bool(b.get("abandoned", false)):
					served += int(b.get("residents", 0))
	var places: float = maxf(1.0, float(int(s["capacity"])) * funding)
	var room: float = minf(1.0, places * strength / float(maxi(1, served)))
	var room_if_staffed: float = minf(1.0, places / float(maxi(1, served)))

	var call: Array = []
	var door: Vector2i = Vector2i(-1, -1)
	if open and ResponseTimes.KINDS.has(kind):
		world.services.response.prepare(world)
		door = world.traffic.road_beside(world, origin, sz)
		if door.x >= 0:
			call = world.services.response.from_station(world, door)
	var free_call: Array = []

	for y: int in range(maxi(0, origin.y - full_r), mini(world.height, far.y + full_r + 1)):
		var dy: int = maxi(0, maxi(origin.y - y, y - far.y))
		for x: int in range(maxi(0, origin.x - full_r), mini(world.width, far.x + full_r + 1)):
			var i: int = y * world.width + x
			var dx: int = maxi(0, maxi(origin.x - x, x - far.x))
			var d: float = sqrt(float(dx * dx + dy * dy))
			if world.tile_to_building[i] < 0 or d > float(full_r):
				continue
			var near: float = 1.0 - d / float(full_r + 1)
			if not open:
				if near * 0.001 > _score[i]:
					_score[i] = near * 0.001
					_why[i] = Reason.NO_ROAD
				continue
			var staff: float = 0.0
			if d <= float(staffed_r):
				staff = (1.0 - d / float(staffed_r + 1)) / near
			var drive: float = 1.0
			var minutes: float = 0.0
			if not call.is_empty():
				minutes = world.services.response.to_tile(call, i)
				drive = ResponseTimes.factor(minutes)
			var score: float = near * staff * room * drive + near * 0.001
			if score <= _score[i]:
				continue
			_score[i] = score
			# The biggest loss is the reason.
			var short_of: float = staff
			var full: float = room
			if room < room_if_staffed: # places are missing partly because people are
				short_of = staff * room / room_if_staffed
				full = room_if_staffed
			var worst: float = minf(minf(near, drive), minf(short_of, full))
			if worst == short_of and short_of < 1.0:
				_why[i] = Reason.SHORT_STAFF
			elif worst == full and full < 1.0:
				_why[i] = Reason.FULL
			elif worst == drive and drive < 1.0:
				if free_call.is_empty():
					_free.prepare(world)
					free_call = _free.from_station(world, door)
				_why[i] = Reason.JAM if minutes > _free.to_tile(free_call, i) * JAM_SLOWER else Reason.TOO_FAR
			else:
				_why[i] = Reason.TOO_FAR


## The middle driving time from this station to the homes within its reach, in minutes. -1 when it cannot drive to any.
static func typical_minutes(world: SimWorld, s: Dictionary) -> float:
	var origin: Vector2i = s["origin"] as Vector2i
	var sz: Vector2i = s["size"] as Vector2i
	if not ResponseTimes.KINDS.has(str(s["category"])) or int(s.get("capacity", 0)) <= 0 or not world.services._beside_road(world, origin, sz):
		return -1.0
	world.services.response.prepare(world)
	var door: Vector2i = world.traffic.road_beside(world, origin, sz)
	if door.x < 0:
		return -1.0
	var call: Array = world.services.response.from_station(world, door)
	var radius: int = maxi(1, roundi(float(ServicesSystem.reach(int(s["radius_tiles"]), world.budget.get_funding(str(s["category"])))) * ServicesSystem.strength(s)))
	var centre: Vector2i = origin + (sz - Vector2i.ONE) / 2
	var times: PackedFloat32Array = PackedFloat32Array()
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if int(b.get("residents", 0)) <= 0:
			continue
		var at: Vector2i = b["origin"] as Vector2i
		if Vector2(at - centre).length() <= float(radius):
			var minutes: float = world.services.response.to_tile(call, at.y * world.width + at.x)
			if minutes < INF:
				times.append(minutes)
	if times.is_empty():
		return -1.0
	times.sort()
	return times[times.size() / 2]
