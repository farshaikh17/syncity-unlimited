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


## Start researching a branch. Costs money and takes `months` months. Fails when the
# branch is unknown, already researched, already being researched, the city is too
# small, or it cannot afford the cost.
func start_research(world: SimWorld, branch: String) -> bool:
	var def: Dictionary = branch_def(branch)
	if def.is_empty() or researched.has(branch) or not current_branch.is_empty():
		return false
	var opens_at: int = int(def.get("opens_at", 0))
	if int(world.demand_model.pop_total) < opens_at:
		return false
	var cost: int = int(def.get("cost", 0))
	if world.funds < cost:
		return false
	world.funds -= cost
	current_branch = branch
	research_months_left = int(def.get("months", 1))
	return true


## Advance the research one month. When it finishes the branch is marked researched
# and its unlocks take effect.
func step_month(world: SimWorld) -> void:
	if current_branch.is_empty():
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


## Apply the effects of a researched branch: the buildings and resources it unlocks.
func _apply(world: SimWorld, branch: String) -> void:
	var def: Dictionary = branch_def(branch)
	var unlocks: Array = def.get("unlocks", []) as Array
	for u_v: Variant in unlocks:
		var id: String = str(u_v)
		if id == "fusion_plant":
			world.options.future = "now"
		elif id == "coal_unlimited" or id == "ore_unlimited" or id == "oil_unlimited":
			# These resources never run out once the branch is researched.
			pass


## How many branches the city has researched.
func researched_count() -> int:
	return researched.size()
