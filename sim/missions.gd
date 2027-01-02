class_name CityMissions
extends RefCounted
## Missions the mayor may take on (V3-404, data/missions.json). One at a time, a prize in money when every part is met. Running out
## of time or giving up costs nothing, and the city builds freely with or without one.

const DEFAULT_PATH: String = "res://data/missions.json"
const SHOWN: int = 3

static var _defs: Array[Dictionary] = []
static var _defs_read: bool = false

var active: String = ""
var started: int = 0
var done: Array[String] = []
## Set for one month when something happened, for the notice.
var last_title: String = ""
var last_prize: int = 0


const DEF_SHAPE: Dictionary = {"id": TYPE_STRING, "name": TYPE_STRING, "needs_people": TYPE_FLOAT, "months": TYPE_FLOAT, "reward": TYPE_FLOAT, "text": TYPE_STRING, "goals": TYPE_ARRAY}


static func read_definitions(path: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for d: Dictionary in DefinitionJson.rows(DefinitionJson.read(path), DEF_SHAPE):
		if not d["goals"].is_empty() and (d["goals"] as Array).all(func(g: Variant) -> bool: return DefinitionJson.fields(g, {"stat": TYPE_STRING, "op": TYPE_STRING, "value": TYPE_FLOAT, "label": TYPE_STRING})):
			result.append(d)
	return result


static func all() -> Array[Dictionary]:
	if not _defs_read:
		_defs = read_definitions(DEFAULT_PATH)
		_defs_read = true
	return _defs


static func find(id: String) -> Dictionary:
	for d: Dictionary in all():
		if str(d["id"]) == id:
			return d
	return {}


static func met(w: SimWorld, goal: Dictionary) -> bool:
	return ScenarioSystem.compare(w.wide.stat(w, str(goal["stat"])), str(goal["op"]), float(goal["value"]))


static func _all_met(w: SimWorld, def: Dictionary) -> bool:
	for g_v: Variant in (def["goals"] as Array):
		if not met(w, g_v as Dictionary):
			return false
	return true


## Up to three missions the city is big enough for and has not already done or met.
func offered(w: SimWorld) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d: Dictionary in all():
		var id: String = str(d["id"])
		if id != active and not done.has(id) and w.demand_model.pop_total >= int(d["needs_people"]) and not _all_met(w, d):
			out.append(d)
			if out.size() >= SHOWN:
				break
	return out


func months_left(w: SimWorld) -> int:
	var limit: int = int(find(active).get("months", 0))
	return maxi(0, started + limit - w.month_count) if limit > 0 else -1


## Takes a mission on. Returns why not, or nothing.
func take(w: SimWorld, id: String) -> String:
	if not active.is_empty():
		return "One mission at a time. Finish or drop the one you have"
	for d: Dictionary in offered(w):
		if str(d["id"]) == id:
			active = id
			started = w.month_count
			return ""
	return "That mission is not on offer"


func drop() -> String:
	if active.is_empty():
		return "There is no mission to drop"
	active = ""
	return ""


func step_month(w: SimWorld) -> void:
	last_title = ""
	last_prize = 0
	var d: Dictionary = find(active)
	if d.is_empty():
		active = ""
		return
	if _all_met(w, d):
		last_prize = int(d["reward"])
		last_title = "Mission done: %s" % str(d["name"])
		w.funds += last_prize
		done.append(active)
		active = ""
	elif months_left(w) == 0:
		last_title = "Out of time: %s" % str(d["name"])
		active = ""
