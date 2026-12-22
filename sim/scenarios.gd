class_name ScenarioSystem
extends RefCounted
## P6-5 Scenarios: goals with a time limit (data/scenarios.json, extendable by mods). A scenario city is a normal city plus a goal list.

signal scenario_won(id: String)
signal scenario_lost(id: String)

const DEFAULT_PATH: String = "res://data/scenarios.json"

var active_id: String = ""
var status: String = "" # "", "playing", "won", "lost"
var start_month: int = 0
var progress: Array[bool] = []


static func load_all(extra_paths: Array[String] = []) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var paths: Array[String] = [DEFAULT_PATH]
	paths.append_array(extra_paths)
	for path: String in paths:
		var file: FileAccess = FileAccess.open(path, FileAccess.READ)
		if file == null:
			continue
		var parsed: Variant = JSON.parse_string(file.get_as_text())
		if typeof(parsed) != TYPE_ARRAY:
			continue
		for item_v: Variant in (parsed as Array):
			if typeof(item_v) == TYPE_DICTIONARY and (item_v as Dictionary).has("id") and (item_v as Dictionary).has("goals"):
				out.append(item_v as Dictionary)
	return out


static func find(id: String, all: Array[Dictionary]) -> Dictionary:
	for s: Dictionary in all:
		if str(s["id"]) == id:
			return s
	return {}


static func compare(value: float, op: String, target: float) -> bool:
	match op:
		">=":
			return value >= target
		"<=":
			return value <= target
		">":
			return value > target
		"<":
			return value < target
		"==":
			return is_equal_approx(value, target)
	return false


## Sets up a freshly built world for a scenario: money, disaster frequency, unlocks.
func begin(world: SimWorld, def: Dictionary) -> void:
	active_id = str(def["id"])
	status = "playing"
	start_month = world.month_count
	world.funds = int(def.get("start_funds", world.funds))
	world.wide.disasters.frequency = int(def.get("disasters", 0))
	world.wide.disasters.enabled = world.wide.disasters.frequency > 0
	if bool(def.get("unlock_all", false)):
		world.milestones.unlock_all()
	progress.clear()
	for _g: Variant in (def["goals"] as Array):
		progress.append(false)
	world.wide.scenario_def = def.duplicate(true)


func months_left(world: SimWorld) -> int:
	var limit: int = int(world.wide.scenario_def.get("time_limit_months", 0))
	return maxi(0, limit - (world.month_count - start_month)) if limit > 0 else -1


func goal_progress(world: SimWorld) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if active_id.is_empty():
		return out
	var goals: Array = world.wide.scenario_def.get("goals", []) as Array
	for g_v: Variant in goals:
		var g: Dictionary = g_v as Dictionary
		var v: float = world.wide.stat(world, str(g["stat"]))
		out.append({"label": str(g["label"]), "value": v, "target": float(g["value"]), "done": compare(v, str(g["op"]), float(g["value"]))})
	return out


## Monthly check. Winning needs every goal at once; running out of time or going broke loses.
func step_month(world: SimWorld) -> void:
	if status != "playing":
		return
	var goals: Array[Dictionary] = goal_progress(world)
	var all_done: bool = not goals.is_empty()
	for g: Dictionary in goals:
		all_done = all_done and bool(g["done"])
	if all_done:
		status = "won"
		scenario_won.emit(active_id)
		return
	var left: int = months_left(world)
	if left == 0 or world.budget.bankruptcy_triggered:
		status = "lost"
		scenario_lost.emit(active_id)
