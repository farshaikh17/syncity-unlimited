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
	# A city that has used a cheat earns nothing more.
	if world.cheats.has_used():
		return
	for d: Dictionary in defs:
		var id: String = str(d["id"])
		if unlocked.has(id):
			continue
		if _met(world, d):
			unlocked.append(id)
			achievement_unlocked.emit(id, str(d["name"]))


## One condition is "stat", "op", "value". An achievement with "all" needs every [stat, op, value] in it at once.
## A value written "@stat" means the current number of that other stat.
func _met(world: SimWorld, d: Dictionary) -> bool:
	for c_v: Variant in d.get("all", [[d["stat"], d["op"], d["value"]]]) as Array:
		var c: Array = c_v as Array
		var want: float = world.wide.stat(world, str(c[2]).trim_prefix("@")) if str(c[2]).begins_with("@") else float(c[2])
		if not ScenarioSystem.compare(world.wide.stat(world, str(c[0])), str(c[1]), want):
			return false
	return true


## Scenario completion is still valid practice, but cannot award a trophy in a cheat city.
func award_scenario(world: SimWorld, id: String) -> bool:
	var trophy: String = "scenario:" + id
	if world.cheats.has_used() or unlocked.has(trophy):
		return false
	unlocked.append(trophy)
	return true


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
