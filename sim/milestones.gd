class_name MilestonesSystem
extends RefCounted
## Data-driven population milestones that progressively unlock roads, zones, utilities, and services.

const DEFAULT_PATH: String = "res://data/milestones.json"

signal milestone_unlocked(milestone_id: String, milestone_name: String)

var milestones: Array[Dictionary] = []
var unlocked_milestones: Array[String] = []
var unlocked_keys: Dictionary = {}
## No levels and no unlocking (Sakshi, 31 Dec 2026): every tool, road, zone and building is open from the first day.
## The population milestones stay only as city-size names and a list of what arrives; nothing waits for them.
var enforce_unlocks: bool = false
var current_name: String = "Hamlet"
var options: CityOptions ## the city's switches: futuristic buildings can be open from the start, or never


func _init(path: String = DEFAULT_PATH) -> void:
	load_from_file(path)
	evaluate(0)


func load_from_file(path: String = DEFAULT_PATH) -> void:
	milestones.clear()
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Failed to open milestones data: %s" % path)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_ARRAY:
		for item_v: Variant in (parsed as Array):
			if typeof(item_v) == TYPE_DICTIONARY:
				milestones.append(item_v as Dictionary)
	if path == DEFAULT_PATH:
		_list_imported_buildings()


## Imported buildings open together with the building they are priced like, and show up in that milestone's list.
func _list_imported_buildings() -> void:
	var keys: Dictionary = ModelDefs.unlock_keys()
	for id_v: Variant in keys.keys():
		var id: String = str(id_v)
		var key: String = str(keys[id])
		if key == id:
			continue
		for m: Dictionary in milestones:
			var list: Array = m.get("unlocks", []) as Array
			if list.has(key) and not list.has(id):
				list.append(id)
				m["unlocks"] = list
				break


func evaluate(pop_total: int) -> Array[String]:
	var newly_unlocked: Array[String] = []
	for m: Dictionary in milestones:
		var mid: String = str(m.get("id", ""))
		var req_pop: int = int(m.get("population", 0))
		if pop_total >= req_pop and not unlocked_milestones.has(mid):
			unlocked_milestones.append(mid)
			current_name = str(m.get("name", mid))
			for key_v: Variant in (m.get("unlocks", []) as Array):
				unlocked_keys[str(key_v)] = true
			newly_unlocked.append(mid)
			milestone_unlocked.emit(mid, current_name)
	return newly_unlocked


func unlock_all() -> void:
	enforce_unlocks = false
	for m: Dictionary in milestones:
		var mid: String = str(m.get("id", ""))
		if not unlocked_milestones.has(mid):
			unlocked_milestones.append(mid)
		for key_v: Variant in (m.get("unlocks", []) as Array):
			unlocked_keys[str(key_v)] = true


func is_unlocked(key: String) -> bool:
	if options != null and options.future == "never" and CityOptions.FUTURE_KEYS.has(key):
		return false
	if not enforce_unlocks or ModelDefs.is_always_open(key):
		return true
	return unlocked_keys.has(key)


func is_zone_unlocked(zone_type: int) -> bool:
	if not enforce_unlocks or zone_type == Zones.Type.NONE:
		return true
	var den: Zones.Density = Zones.density_of(zone_type)
	match den:
		Zones.Density.LOW:
			return is_unlocked("zone_low")
		Zones.Density.MEDIUM:
			return is_unlocked("zone_medium")
		Zones.Density.HIGH:
			return is_unlocked("zone_high")
		_:
			return true


func next_milestone(pop_total: int) -> Dictionary:
	for m: Dictionary in milestones:
		var req: int = int(m.get("population", 0))
		if pop_total < req:
			return m
	return {}


func next_threshold(pop_total: int) -> int:
	var nxt: Dictionary = next_milestone(pop_total)
	if nxt.is_empty():
		return -1
	return int(nxt.get("population", -1))
