class_name AchievementSystem
extends RefCounted
## Achievements (data/achievements.json). Unlocked ones are kept in the save and also in one file for the player, so they carry
## over to every city.

signal achievement_unlocked(id: String, name: String)

const DEFAULT_PATH: String = "res://data/achievements.json"
const STORE_PATH: String = "user://achievements.json"

var defs: Array[Dictionary] = []
var unlocked: Array[String] = []


func _init(extra: Array[Dictionary] = []) -> void:
	var file: FileAccess = FileAccess.open(DEFAULT_PATH, FileAccess.READ)
	if file != null:
		var parsed: Variant = JSON.parse_string(file.get_as_text())
		if typeof(parsed) == TYPE_ARRAY:
			for d_v: Variant in (parsed as Array):
				if typeof(d_v) == TYPE_DICTIONARY:
					defs.append(d_v as Dictionary)
	defs.append_array(extra)


func evaluate(world: SimWorld) -> void:
	for d: Dictionary in defs:
		var id: String = str(d["id"])
		if unlocked.has(id):
			continue
		if ScenarioSystem.compare(world.wide.stat(world, str(d["stat"])), str(d["op"]), float(d["value"])):
			unlocked.append(id)
			achievement_unlocked.emit(id, str(d["name"]))


func is_unlocked(id: String) -> bool:
	return unlocked.has(id)


## The player's list across cities. Reads user://, so the pure simulation never calls this by itself.
static func load_store() -> Array[String]:
	var out: Array[String] = []
	var file: FileAccess = FileAccess.open(STORE_PATH, FileAccess.READ)
	if file == null:
		return out
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_ARRAY:
		for v: Variant in (parsed as Array):
			out.append(str(v))
	return out


static func save_store(ids: Array[String]) -> void:
	var file: FileAccess = FileAccess.open(STORE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(ids))
