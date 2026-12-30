class_name PolicySystem
extends RefCounted
## City rules the mayor can switch on. Each one costs (or earns) money every month and changes how the city behaves.

const DEFAULT_PATH: String = "res://data/policies.json"

var defs: Array[Dictionary] = []
var active: Array[String] = []
var _totals: Dictionary = {} # effect name -> summed value of all active rules


func _init(path: String = DEFAULT_PATH) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Failed to open policies data: %s" % path)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Array:
		for item_v: Variant in (ModLoader.changed("policies", parsed) as Array):
			defs.append(item_v as Dictionary)
	if path == DEFAULT_PATH:
		var taken: Dictionary = {}
		for d: Dictionary in defs:
			taken[str(d["id"])] = true
		defs.append_array(ModLoader.policies(taken))


func get_def(id: String) -> Dictionary:
	for d: Dictionary in defs:
		if str(d["id"]) == id:
			return d
	return {}


func is_active(id: String) -> bool:
	return active.has(id)


func set_active(id: String, on: bool) -> bool:
	if get_def(id).is_empty() or active.has(id) == on:
		return false
	if on:
		active.append(id)
		active.sort()
	else:
		active.erase(id)
	refresh_totals()
	return true


func refresh_totals() -> void:
	_totals.clear()
	for id: String in active:
		var fx: Dictionary = get_def(id).get("effects", {}) as Dictionary
		for key_v: Variant in fx.keys():
			_totals[str(key_v)] = float(_totals.get(str(key_v), 0.0)) + float(fx[key_v])


## Summed points, for effects such as "health" and "education".
func points(effect: String) -> float:
	return float(_totals.get(effect, 0.0))


## Multiplier, for effects given as a share: -0.12 for one rule and -0.10 for another give 0.78.
func factor(effect: String) -> float:
	return maxf(0.1, 1.0 + points(effect))


static func monthly_cost_of(def: Dictionary, population: int, world: SimWorld = null) -> int:
	var base_cost: int = roundi(float(def.get("cost_per_1000", 0)) * maxf(1.0, float(population) / 1000.0) * 4.0)
	if world != null:
		base_cost = roundi(float(base_cost) * StartingCities.get_policy_discount(world, def))
	return base_cost


## Negative when the active rules bring in more than they cost.
func monthly_cost(population: int, world: SimWorld = null) -> int:
	var total: int = 0
	for id: String in active:
		total += monthly_cost_of(get_def(id), population, world)
	return total
