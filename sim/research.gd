class_name ResearchSystem
extends RefCounted
## Technology research (V3-700, V3-701). A goal opens a branch (a city large enough
# can start it), a research centre researches it over months, costing money and power.
# Branches and their costs come from data/research.json. Cheats can unlock a branch
# on its own, or all of them at once. Old saves keep whatever they have researched.

const DEFAULT_PATH: String = "res://data/research.json"

var branches: Dictionary = {} # branch_id -> def
var researched: Dictionary = {} # branch_id -> true
## The branch being researched right now, or "" when none.
var current_branch: String = ""
## Months left on the current research.
var research_months_left: int = 0


func _init(path: String = DEFAULT_PATH) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Failed to open research data: %s" % path)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		var data: Dictionary = parsed as Dictionary
		if data.has("branches"):
			branches = (data.get("branches") as Dictionary).duplicate(true)


## The definition of a branch, or {} when it does not exist.
func branch_def(branch: String) -> Dictionary:
	return branches.get(branch, {}) as Dictionary


## Whether this branch has been researched already.
func is_researched(branch: String) -> bool:
	return researched.has(branch)


## Whether this branch exists and can be researched (the caller checks population/cost).
func is_unlocked(branch: String) -> bool:
	return branches.has(branch) and not researched.has(branch)


func start_problem(world: SimWorld, branch: String) -> String:
	var definition: Dictionary = branch_def(branch)
	if definition.is_empty():
		return "Unknown research branch"
	if is_researched(branch):
		return "Research complete"
	if not current_branch.is_empty():
		return "Another branch is being researched"
	var population: int = int(definition["opens_at"])
	if world.demand_model.pop_total < population:
		return "Requires %d residents" % population
	if world.funds < int(definition["cost"]):
		return "The city cannot afford this project"
	return facility_problem(world, branch)


func facility_problem(world: SimWorld, branch: String) -> String:
	for institute: Dictionary in world.services.service_buildings.values():
		if str(institute["def_id"]) != "research_institute" or institute.has("broken") or institute.has("unfinished"):
			continue
		var road: Vector2i = world.traffic.road_beside(world, institute["origin"], institute["size"])
		if road.x < 0 or world.utilities.power_layer.get_value(road.x, road.y) <= 0.0:
			continue
		var power: Dictionary = world.utilities.get_balance(world, "power_plant")
		var required: int = power_needed(branch) if current_branch.is_empty() else 0
		if int(power["supply"]) < int(power["use"]) + required:
			return "Provide more power for research"
		return ""
	return "Build a Research Institute beside a powered road"


func power_needed(branch: String) -> int:
	return int(branch_def(branch).get("power", 0))


func start_research(world: SimWorld, branch: String) -> bool:
	var problem: String = start_problem(world, branch)
	if not problem.is_empty():
		return world._fail_action(problem)
	var definition: Dictionary = branch_def(branch)
	world.funds -= int(definition["cost"])
	current_branch = branch
	research_months_left = int(definition["months"])
	return true


## Advance the research one month. When it finishes the branch is marked researched
# and its unlocks take effect.
func step_month(world: SimWorld) -> void:
	if current_branch.is_empty() or not facility_problem(world, current_branch).is_empty():
		return
	research_months_left -= 1
	if research_months_left <= 0:
		var finished: String = current_branch
		current_branch = ""
		research_months_left = 0
		researched[finished] = true
		_apply(world, finished)


## Cheat: unlock one branch on its own, as if it had been researched.
func unlock_branch(world: SimWorld, branch: String) -> bool:
	var def: Dictionary = branch_def(branch)
	if def.is_empty() or researched.has(branch):
		return false
	researched[branch] = true
	_apply(world, branch)
	return true


## Cheat: unlock every branch at once.
func unlock_all(world: SimWorld) -> void:
	var changed: bool = false
	for b_v: Variant in branches.keys():
		var b: String = str(b_v)
		if not researched.has(b):
			researched[b] = true
			changed = true
	if changed:
		for b_v in branches.keys():
			_apply(world, str(b_v))


func _apply(world: SimWorld, branch: String) -> void:
	if branch == current_branch:
		current_branch = ""
		research_months_left = 0
	world.utilities.dirty = true
	world.rules_changed.emit()


func capacity_factor(branch: String) -> float:
	return float(branch_def(branch).get("capacity_factor", 1.0)) if is_researched(branch) else 1.0


## How many branches the city has researched.
func researched_count() -> int:
	return researched.size()
