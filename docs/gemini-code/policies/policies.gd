# NOT RUN — Worker 5 (Syncity Unlimited, branch claude/final).
# Project path: sim/policies.gd
# Checked against real files on branch claude/final; not executed in Godot.
class_name PolicySystem
extends RefCounted
## City rules (ordinances) the mayor can switch on before starting or during play.
## Each rule costs (or earns) money every month, produces clear city effects, and may
## conflict (mutually exclusive) or clash (work against each other with friction) with other rules.

const DEFAULT_PATH: String = "res://data/policies.json"

## Human-readable labels matching ui/budget_panel.gd POLICY_LABELS.
const EFFECT_LABELS: Dictionary = {
	"crime": "crime",
	"fire": "fire risk",
	"pollution": "air pollution",
	"water_pollution": "water pollution",
	"traffic_pollution": "traffic fumes",
	"garbage": "rubbish",
	"water": "water use",
	"power": "power use",
	"traffic": "car trips",
	"traffic_capacity": "road capacity",
	"junction_capacity": "junction capacity",
	"health": "health",
	"education": "education",
	"rating": "city rating",
	"demand_r": "home demand",
	"demand_c": "shop demand",
	"demand_i": "industry demand",
	"high_tech": "high-tech share",
	"rent_help": "rent help",
	"pay": "wages",
	"jobless_homes": "job-related homelessness",
}

const POINT_EFFECTS: Array[String] = ["health", "education", "rating"]
const PERCENTAGE_POINT_EFFECTS: Array[String] = ["high_tech", "rent_help"]

var defs: Array[Dictionary] = []
var active: Array[String] = []
## One-time charge per newly arriving rich resident, not a recurring property tax.
const MAX_STAMP_DUTY: int = 500
var stamp_duty_rate: int = 0
var stamp_duty_pending: int = 0

var custom_defs: Array[Dictionary] = []
var _totals: Dictionary = {} # effect name -> summed value of all active rules and active clashes
var _active_clashes: Array[Dictionary] = [] # deduplicated active opposing pairs
var _last_conflict_error: String = ""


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


func is_starter(id: String) -> bool:
	var d: Dictionary = get_def(id)
	return bool(d.get("starter", false))


## Founding ordinances available to set before starting the game (first ten minutes).
func starter_defs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d: Dictionary in defs:
		if bool(d.get("starter", false)):
			out.append(d)
	return out


## Whether a rule can be switched on at the given population. Starter rules are always available before start.
func is_available(id: String, population: int, enforce_unlocks: bool = true) -> bool:
	var d: Dictionary = get_def(id)
	if d.is_empty():
		return false
	if not enforce_unlocks or bool(d.get("starter", false)):
		return true
	return population >= int(d.get("population", 0))


## All rule IDs that are mutually exclusive with `id` (symmetric across defs).
func conflicts_for(id: String) -> Array[String]:
	var out: Array[String] = []
	var d: Dictionary = get_def(id)
	if not d.is_empty():
		var raw: Variant = d.get("conflicts_with", [])
		if raw is Array:
			for other_v: Variant in (raw as Array):
				var oid: String = str(other_v)
				if not oid.is_empty() and oid != id and not out.has(oid):
					out.append(oid)
	for other: Dictionary in defs:
		var oid: String = str(other.get("id", ""))
		if oid.is_empty() or oid == id or out.has(oid):
			continue
		var raw_other: Variant = other.get("conflicts_with", [])
		if raw_other is Array and (raw_other as Array).has(id):
			out.append(oid)
	out.sort()
	return out


## Currently active rule IDs that are mutually exclusive with `id`.
func active_conflicts_for(id: String) -> Array[String]:
	var out: Array[String] = []
	for oid: String in conflicts_for(id):
		if active.has(oid):
			out.append(oid)
	return out


func get_last_conflict_error() -> String:
	return _last_conflict_error


## All soft-clash definitions involving `id` (rules that can both be on, but work against each other).
func clashes_for(id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen: Dictionary = {}
	var d: Dictionary = get_def(id)
	if not d.is_empty():
		var raw: Variant = d.get("clashes_with", [])
		if raw is Array:
			for entry_v: Variant in (raw as Array):
				if typeof(entry_v) != TYPE_DICTIONARY:
					continue
				var entry: Dictionary = entry_v as Dictionary
				var oid: String = str(entry.get("id", ""))
				if oid.is_empty() or oid == id or seen.has(oid):
					continue
				seen[oid] = true
				out.append({
					"id": oid,
					"cost_per_1000": int(entry.get("cost_per_1000", 0)),
					"effects": (entry.get("effects", {}) as Dictionary).duplicate(true),
					"reason": str(entry.get("reason", "")),
				})
	for other: Dictionary in defs:
		var oid: String = str(other.get("id", ""))
		if oid.is_empty() or oid == id or seen.has(oid):
			continue
		var raw_other: Variant = other.get("clashes_with", [])
		if not (raw_other is Array):
			continue
		for entry_v: Variant in (raw_other as Array):
			if typeof(entry_v) != TYPE_DICTIONARY:
				continue
			var entry: Dictionary = entry_v as Dictionary
			if str(entry.get("id", "")) == id:
				seen[oid] = true
				out.append({
					"id": oid,
					"cost_per_1000": int(entry.get("cost_per_1000", 0)),
					"effects": (entry.get("effects", {}) as Dictionary).duplicate(true),
					"reason": str(entry.get("reason", "")),
				})
				break
	return out


func set_active(id: String, on: bool, replace_conflicts: bool = false) -> bool:
	_last_conflict_error = ""
	if get_def(id).is_empty() or active.has(id) == on:
		return false
	if on:
		var conflicts: Array[String] = active_conflicts_for(id)
		if not conflicts.is_empty():
			if not replace_conflicts:
				var names: PackedStringArray = PackedStringArray()
				for cid: String in conflicts:
					var cdef: Dictionary = get_def(cid)
					names.append(str(cdef.get("name", cid)))
				_last_conflict_error = "Conflicts with %s. Switch it off first." % ", ".join(names)
				return false
			for cid: String in conflicts:
				active.erase(cid)
		active.append(id)
		active.sort()
	else:
		active.erase(id)
	refresh_totals()
	return true


## Switches `id` on, automatically turning off any mutually exclusive active rules.
## Returns the list of conflicting rule IDs that were turned off.
func set_active_replacing_conflicts(id: String) -> Array[String]:
	var conflicts: Array[String] = active_conflicts_for(id)
	if set_active(id, true, true):
		return conflicts
	return []


## Applies a list of pre-start founding ordinances cleanly before unpausing a new city.
func apply_starting_policies(ids: Array) -> Dictionary:
	var applied: Array[String] = []
	var skipped_unknown: Array[String] = []
	var skipped_conflicts: Array[Dictionary] = []
	for raw_id: Variant in ids:
		var id: String = str(raw_id)
		if get_def(id).is_empty():
			skipped_unknown.append(id)
			continue
		if active.has(id):
			continue
		var conflicts: Array[String] = active_conflicts_for(id)
		if not conflicts.is_empty():
			skipped_conflicts.append({"id": id, "conflicts_with": conflicts})
			continue
		if set_active(id, true):
			applied.append(id)
	return {
		"applied": applied,
		"skipped_unknown": skipped_unknown,
		"skipped_conflicts": skipped_conflicts,
		"clashes": active_clashes(0),
	}


func _collect_active_clashes(rule_ids: Array[String]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen_pairs: Dictionary = {}
	for id: String in rule_ids:
		for clash: Dictionary in clashes_for(id):
			var other_id: String = str(clash.get("id", ""))
			if not rule_ids.has(other_id):
				continue
			var a: String = id if id < other_id else other_id
			var b: String = other_id if id < other_id else id
			var pair_key: String = "%s|%s" % [a, b]
			if seen_pairs.has(pair_key):
				continue
			seen_pairs[pair_key] = true
			var def_a: Dictionary = get_def(a)
			var def_b: Dictionary = get_def(b)
			out.append({
				"a": a,
				"b": b,
				"name_a": str(def_a.get("name", a)),
				"name_b": str(def_b.get("name", b)),
				"cost_per_1000": int(clash.get("cost_per_1000", 0)),
				"effects": (clash.get("effects", {}) as Dictionary).duplicate(true),
				"reason": str(clash.get("reason", "")),
			})
	return out


func refresh_totals() -> void:
	_totals.clear()
	for id: String in active:
		var fx: Dictionary = get_def(id).get("effects", {}) as Dictionary
		for key_v: Variant in fx.keys():
			_totals[str(key_v)] = float(_totals.get(str(key_v), 0.0)) + float(fx[key_v])
	_active_clashes = _collect_active_clashes(active)
	for clash: Dictionary in _active_clashes:
		var cfx: Dictionary = clash.get("effects", {}) as Dictionary
		for key_v: Variant in cfx.keys():
			_totals[str(key_v)] = float(_totals.get(str(key_v), 0.0)) + float(cfx[key_v])


## Active pairs of rules that work against each other, including their monthly friction cost.
func active_clashes(population: int = 0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for clash: Dictionary in _active_clashes:
		var copy: Dictionary = clash.duplicate(true)
		copy["monthly_cost"] = _rate_monthly_cost(int(clash.get("cost_per_1000", 0)), population)
		out.append(copy)
	return out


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
	_last_conflict_error = ""
	refresh_totals()


static func _rate_monthly_cost(cost_per_1000: int, population: int) -> int:
	return roundi(float(cost_per_1000) * maxf(1.0, float(population) / 1000.0) * 4.0)


static func monthly_cost_of(def: Dictionary, population: int) -> int:
	if bool(def.get("is_custom", false)):
		var raw_fx: Variant = def.get("effects", {})
		var fx: Dictionary = raw_fx as Dictionary if raw_fx is Dictionary else {}
		return PolicyMaker.monthly_cost(fx, population)
	return _rate_monthly_cost(int(def.get("cost_per_1000", 0)), population)


## Extra monthly enforcement/friction cost from active rules that work against each other.
func clash_monthly_cost(population: int) -> int:
	var total: int = 0
	for clash: Dictionary in _active_clashes:
		total += _rate_monthly_cost(int(clash.get("cost_per_1000", 0)), population)
	return total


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
	return std_total + custom_total + clash_monthly_cost(population)


## Non-mutating preview of what changes when switching `id` on or off.
func preview_toggle(id: String, on: bool, population: int) -> Dictionary:
	var def: Dictionary = get_def(id)
	if def.is_empty():
		return {"ok": false, "cost_delta": 0, "effect_deltas": {}, "conflicts": [], "new_clashes": [], "resolved_clashes": []}
	if active.has(id) == on:
		return {"ok": true, "cost_delta": 0, "effect_deltas": {}, "conflicts": [], "new_clashes": [], "resolved_clashes": []}

	var conflicts: Array[String] = active_conflicts_for(id) if on else []
	var next_active: Array[String] = active.duplicate()
	if on:
		next_active.append(id)
		next_active.sort()
	else:
		next_active.erase(id)

	var next_clashes: Array[Dictionary] = _collect_active_clashes(next_active)
	var cur_keys: Dictionary = {}
	for c: Dictionary in _active_clashes:
		cur_keys["%s|%s" % [str(c["a"]), str(c["b"])]] = c
	var next_keys: Dictionary = {}
	for c: Dictionary in next_clashes:
		next_keys["%s|%s" % [str(c["a"]), str(c["b"])]] = c

	var new_clashes: Array[Dictionary] = []
	for k: String in next_keys.keys():
		if not cur_keys.has(k):
			var c: Dictionary = (next_keys[k] as Dictionary).duplicate(true)
			c["monthly_cost"] = _rate_monthly_cost(int(c.get("cost_per_1000", 0)), population)
			new_clashes.append(c)

	var resolved_clashes: Array[Dictionary] = []
	for k: String in cur_keys.keys():
		if not next_keys.has(k):
			var c: Dictionary = (cur_keys[k] as Dictionary).duplicate(true)
			c["monthly_cost"] = _rate_monthly_cost(int(c.get("cost_per_1000", 0)), population)
			resolved_clashes.append(c)

	var next_totals: Dictionary = {}
	for rid: String in next_active:
		var fx: Dictionary = get_def(rid).get("effects", {}) as Dictionary
		for key_v: Variant in fx.keys():
			next_totals[str(key_v)] = float(next_totals.get(str(key_v), 0.0)) + float(fx[key_v])
	for c: Dictionary in next_clashes:
		var cfx: Dictionary = c.get("effects", {}) as Dictionary
		for key_v: Variant in cfx.keys():
			next_totals[str(key_v)] = float(next_totals.get(str(key_v), 0.0)) + float(cfx[key_v])

	var effect_deltas: Dictionary = {}
	var all_keys: Dictionary = {}
	for k_v: Variant in _totals.keys():
		all_keys[str(k_v)] = true
	for k_v: Variant in next_totals.keys():
		all_keys[str(k_v)] = true
	for k: String in all_keys.keys():
		var delta: float = float(next_totals.get(k, 0.0)) - float(_totals.get(k, 0.0))
		if not is_zero_approx(delta):
			effect_deltas[k] = delta

	var cur_cost: int = monthly_cost(population)
	var std_next: int = 0
	var custom_next: Array = []
	for rid: String in next_active:
		var rdef: Dictionary = get_def(rid)
		if bool(rdef.get("is_custom", false)):
			custom_next.append(rdef)
		else:
			std_next += monthly_cost_of(rdef, population)
	var custom_next_cost: int = PolicyMaker.city_monthly_cost(custom_next, population) if not custom_next.is_empty() else 0
	var clash_next_cost: int = 0
	for c: Dictionary in next_clashes:
		clash_next_cost += _rate_monthly_cost(int(c.get("cost_per_1000", 0)), population)
	var next_cost: int = std_next + custom_next_cost + clash_next_cost

	return {
		"ok": conflicts.is_empty(),
		"cost_delta": next_cost - cur_cost,
		"effect_deltas": effect_deltas,
		"conflicts": conflicts,
		"new_clashes": new_clashes,
		"resolved_clashes": resolved_clashes,
	}


static func format_effect_line(key: String, value: float) -> String:
	var label: String = str(EFFECT_LABELS.get(key, key.replace("_", " ")))
	if POINT_EFFECTS.has(key):
		return "%+.1f %s" % [value, label]
	if PERCENTAGE_POINT_EFFECTS.has(key):
		return "%+.0f pp %s" % [value * 100.0, label]
	return "%+.0f%% %s" % [value * 100.0, label]


## Plain-English summary of all active ordinance costs, net effects, and active clashes.
func effect_summary(population: int = 0) -> Dictionary:
	var noticeable: Array[String] = []
	var keys: Array[String] = []
	for k_v: Variant in _totals.keys():
		keys.append(str(k_v))
	keys.sort()
	for k: String in keys:
		var v: float = float(_totals[k])
		if not is_zero_approx(v):
			noticeable.append(format_effect_line(k, v))
	var clashes: Array[Dictionary] = active_clashes(population)
	for c: Dictionary in clashes:
		noticeable.append("Clash: %s & %s — %s" % [str(c["name_a"]), str(c["name_b"]), str(c["reason"])])
	return {
		"active_count": active.size(),
		"monthly_cost": monthly_cost(population),
		"clash_cost": clash_monthly_cost(population),
		"effects": _totals.duplicate(true),
		"clashes": clashes,
		"noticeable": noticeable,
	}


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
