class_name ResponseReport
extends RefCounted
## Police, fire and health: how long help really takes by road, and why it is slow. Built on ResponseTimes (the driving times).
## A screen shows describe(world)["rows"], one per kind: {"kind", "label", "stations", "homes", "slow_homes", "unreached_homes",
## "average_minutes", "free_flow_minutes", "jam_share" 0..1, "reasons" Array[String], "fix"}.
## nearest(world, kind, tile) answers for one place: {"station", "minutes", "free_minutes"} (station -1 = none reaches it).

const LABELS: Dictionary = {"police": "Police", "fire": "Fire", "health": "Health"}
## Above this many minutes a home counts as slow to reach.
const SLOW_MINUTES: float = 2.5
const SAMPLE_HOMES: int = 300

static var _free: ResponseTimes = null


static func _free_times(world: SimWorld) -> ResponseTimes:
	if _free == null:
		_free = ResponseTimes.new()
		_free.free_flow = true
	_free.prepare(world)
	return _free


## Stations of one kind that have a road door: [{"id", "door"}].
static func stations_of(world: SimWorld, kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id_v: Variant in world.services.service_buildings.keys():
		var s: Dictionary = world.services.service_buildings[id_v] as Dictionary
		if str(s["category"]) != kind or s.has("broken") or s.has("unfinished"):
			continue
		var door: Vector2i = world.traffic.road_beside(world, s["origin"] as Vector2i, s["size"] as Vector2i)
		if door.x >= 0:
			out.append({"id": int(id_v), "door": door})
	return out


static func nearest(world: SimWorld, kind: String, tile: Vector2i) -> Dictionary:
	var best: Dictionary = {"station": -1, "minutes": INF, "free_minutes": INF}
	var stations: Array[Dictionary] = stations_of(world, kind)
	if stations.is_empty():
		return best
	var live: ResponseTimes = world.services.response
	live.prepare(world)
	var i: int = tile.y * world.width + tile.x
	if live.tile_edge.size() <= i or live.tile_edge[i] < 0:
		# Too far from any road for a vehicle to come to the door; walk time is not counted.
		return best
	var doors: Array[Vector2i] = []
	for st: Dictionary in stations:
		doors.append(st["door"] as Vector2i)
	var found: Dictionary = live.nearest_station(world, doors, i)
	if int(found["index"]) < 0:
		return best
	# Only the station that goes is timed on empty roads.
	var free: ResponseTimes = _free_times(world)
	var door: Vector2i = doors[int(found["index"])]
	return {"station": int(stations[int(found["index"])]["id"]), "minutes": float(found["minutes"]), "free_minutes": free.to_tile(free.from_station(world, door), i)}


## One sentence on why help is slow (or "" when it is not).
static func why(result: Dictionary) -> String:
	if int(result["station"]) < 0:
		return "No station can drive there."
	var m: float = float(result["minutes"])
	var f: float = float(result["free_minutes"])
	if m <= ResponseTimes.TARGET:
		return ""
	if m > f * 1.5 and m - f >= 0.5:
		return "Traffic: it takes %.1f minutes, but would take %.1f on empty roads." % [m, f]
	return "Too far: the nearest station is %.1f minutes away by road." % m


static func describe(world: SimWorld) -> Dictionary:
	var rows: Array[Dictionary] = []
	var homes: Array[Dictionary] = []
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if int(b.get("zone_cat", 0)) == Zones.Category.RESIDENTIAL and not bool(b.get("abandoned", false)):
			homes.append(b)
	var step: int = maxi(1, ceili(float(homes.size()) / float(SAMPLE_HOMES)))
	for kind: String in ResponseTimes.KINDS:
		var stations: int = stations_of(world, kind).size()
		var n: int = 0
		var slow: int = 0
		var none: int = 0
		var sum_m: float = 0.0
		var sum_f: float = 0.0
		var jam: int = 0
		if stations > 0:
			for k: int in range(0, homes.size(), step):
				var r: Dictionary = nearest(world, kind, homes[k]["origin"] as Vector2i)
				n += 1
				if int(r["station"]) < 0:
					none += 1
					continue
				sum_m += float(r["minutes"])
				sum_f += float(r["free_minutes"])
				if float(r["minutes"]) > SLOW_MINUTES:
					slow += 1
					if float(r["minutes"]) > float(r["free_minutes"]) * 1.5:
						jam += 1
		else:
			n = homes.size()
			none = homes.size()
		var reached: int = maxi(1, n - none)
		var reasons: Array[String] = []
		var fix: String = ""
		if homes.size() > 0 and stations == 0:
			reasons.append("There is no %s station with a road to its door." % str(LABELS[kind]).to_lower())
			fix = "Build one beside a road."
		elif n > 0:
			if none * 5 >= n:
				reasons.append("%d%% of homes are out of reach of any station." % roundi(100.0 * float(none) / float(n)))
				fix = "Build a station nearer those homes, or join them to the road network."
			if slow > 0:
				reasons.append("%d%% of homes wait more than %.1f minutes." % [roundi(100.0 * float(slow) / float(n)), SLOW_MINUTES])
				if jam * 2 >= slow:
					reasons.append("Mostly traffic: widen roads near the station or add another station.")
				else:
					reasons.append("Mostly distance: add a station or upgrade this one.")
				if fix.is_empty():
					fix = "Add a station in the slow area, or clear the jams around the station."
		rows.append({"kind": kind, "label": str(LABELS[kind]), "stations": stations, "homes": n, "slow_homes": slow, "unreached_homes": none,
			"average_minutes": snappedf(sum_m / float(reached), 0.1), "free_flow_minutes": snappedf(sum_f / float(reached), 0.1),
			"jam_share": 0.0 if slow == 0 else float(jam) / float(slow), "reasons": reasons, "fix": fix})
	return {"rows": rows}
