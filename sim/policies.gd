class_name PolicySystem
extends RefCounted
## City rules the mayor can switch on. Each one costs (or earns) money every month and changes how the city behaves.

const DEFAULT_PATH: String = "res://data/policies.json"

var defs: Array[Dictionary] = []
var active: Array[String] = []
## One-time charge per newly arriving rich resident, not a recurring property tax.
const MAX_STAMP_DUTY: int = 500
var stamp_duty_rate: int = 0
var stamp_duty_pending: int = 0

var custom_defs: Array[Dictionary] = []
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
		if str(d.get("id", "")) == id:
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


func add_custom_policy(policy_data: Dictionary) -> Dictionary:
	var name_str: String = str(policy_data.get("name", ""))
	var raw_effects: Variant = policy_data.get("effects", {})
	if typeof(raw_effects) != TYPE_DICTIONARY:
		return {"ok": false, "error": "Policy effects must be a dictionary."}
	var effects: Dictionary = raw_effects as Dictionary
	var text_str: String = str(policy_data.get("text", ""))
	var group_str: String = str(policy_data.get("group", "Custom"))

	var res: Dictionary = PolicyMaker.create(name_str, effects, text_str, group_str)
	if not bool(res.get("ok", false)):
		return res

	var def: Dictionary = res["def"] as Dictionary
	var base_id: String = str(policy_data.get("id", def["id"])).strip_edges()
	if base_id.is_empty():
		base_id = str(def["id"])
	var candidate_id: String = base_id
	var counter: int = 1
	while not get_def(candidate_id).is_empty():
		counter += 1
		candidate_id = "%s_%d" % [base_id, counter]
	def["id"] = candidate_id

	custom_defs.append(def)
	defs.append(def)
	return {"ok": true, "id": candidate_id, "def": def}


func remove_custom_policy(id: String) -> bool:
	var found_idx: int = -1
	for i: int in range(custom_defs.size()):
		if str(custom_defs[i].get("id", "")) == id:
			found_idx = i
			break
	if found_idx == -1:
		return false

	if is_active(id):
		set_active(id, false)

	custom_defs.remove_at(found_idx)
	for i: int in range(defs.size() - 1, -1, -1):
		if str(defs[i].get("id", "")) == id and bool(defs[i].get("is_custom", false)):
			defs.remove_at(i)
			break
	refresh_totals()
	return true


func get_custom_policies() -> Array[Dictionary]:
	return custom_defs.duplicate(true)


func is_custom(id: String) -> bool:
	var d: Dictionary = get_def(id)
	return bool(d.get("is_custom", false))


func after_load() -> void:
	for c_def: Dictionary in custom_defs:
		var c_id: String = str(c_def.get("id", ""))
		var exists: bool = false
		for d: Dictionary in defs:
			if str(d.get("id", "")) == c_id:
				exists = true
				break
		if not exists:
			defs.append(c_def)
	refresh_totals()


static func monthly_cost_of(def: Dictionary, population: int) -> int:
	if bool(def.get("is_custom", false)):
		var raw_fx: Variant = def.get("effects", {})
		var fx: Dictionary = raw_fx as Dictionary if raw_fx is Dictionary else {}
		return PolicyMaker.monthly_cost(fx, population)
	return roundi(float(def.get("cost_per_1000", 0)) * maxf(1.0, float(population) / 1000.0) * 4.0)


## Negative when the active rules bring in more than they cost.
func monthly_cost(population: int) -> int:
	var std_total: int = 0
	var active_custom: Array = []
	for id: String in active:
		var d: Dictionary = get_def(id)
		if bool(d.get("is_custom", false)):
			active_custom.append(d)
		else:
			std_total += monthly_cost_of(d, population)
	var custom_total: int = 0
	if not active_custom.is_empty():
		custom_total = PolicyMaker.city_monthly_cost(active_custom, population)
	return std_total + custom_total



## At the maximum duty, half as many prospective rich arrivals move in (rounded to whole people).
func stamp_arrivals(tier: int, proposed: int) -> int:
	if tier != 3 or proposed <= 0:
		return maxi(0, proposed)
	return ceili(float(proposed) * (1.0 - float(stamp_duty_rate) / (2.0 * MAX_STAMP_DUTY)))


func record_stamp_arrivals(tier: int, arrived: int) -> void:
	if tier == 3:
		stamp_duty_pending += maxi(0, arrived) * stamp_duty_rate


func settle_stamp_duty() -> int:
	var received: int = stamp_duty_pending
	stamp_duty_pending = 0
	return received
