class_name AchievementSystem
extends RefCounted
## Achievements and city rewards (data/achievements.json).
## Unlocked achievements and their rewards (one-time grants, civic titles, and
## trophies) are recorded and saved with the city, and unlocked IDs also carry
## over in one player file across cities.
## Achievements and rewards NEVER lock or unlock any building.

signal achievement_unlocked(id: String, name: String)
signal reward_granted(id: String, reward: Dictionary)

const DEFAULT_PATH: String = "res://data/achievements.json"
const STORE_PATH: String = "user://achievements.json"
const LOCKS_BUILDINGS: bool = false
const MAX_RECENT_UNLOCKS: int = 16

var defs: Array[Dictionary] = []
var unlocked: Array[String] = []
## id -> month_count when earned in this city (-1 for older saves without dates).
var unlock_months: Dictionary = {}
## Achievement IDs whose reward has already been recorded/paid in this city.
var claimed_rewards: Array[String] = []
## Civic honor titles and trophies recorded for this city (never unlock buildings).
var earned_titles: Array[String] = []
## Cumulative one-time cash grants awarded by achievements in this city.
var total_grants_earned: int = 0
## Achievements earned during the most recent evaluate() call (for notices & monthly report).
var recent_unlocks: Array[Dictionary] = []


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
	recent_unlocks.clear()
	# A city that has used a cheat earns nothing more.
	if world.cheats.has_used():
		return
	for d: Dictionary in defs:
		var id: String = str(d["id"])
		if unlocked.has(id):
			continue
		if _met(world, d):
			unlocked.append(id)
			unlock_months[id] = world.month_count
			var reward: Dictionary = _grant_reward(world, d)
			var entry: Dictionary = {
				"id": id,
				"name": str(d.get("name", id)),
				"text": str(d.get("text", "")),
				"category": str(d.get("category", "general")),
				"month": world.month_count,
				"secret": bool(d.get("secret", false)),
				"reward": reward.duplicate(true),
			}
			recent_unlocks.append(entry)
			if recent_unlocks.size() > MAX_RECENT_UNLOCKS:
				recent_unlocks.pop_front()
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


## Achievements and rewards never lock or unlock any building.
static func reward_locks_building(_reward: Dictionary) -> bool:
	return false


## Apply and record a non-building-locking reward (one-time grant, title, or trophy).
func _grant_reward(world: SimWorld, d: Dictionary) -> Dictionary:
	var id: String = str(d.get("id", ""))
	if id.is_empty() or claimed_rewards.has(id):
		return {}
	var raw_reward: Variant = d.get("reward", {})
	if typeof(raw_reward) != TYPE_DICTIONARY:
		return {}
	var reward: Dictionary = (raw_reward as Dictionary).duplicate(true)
	if reward.is_empty():
		return {}
	var r_type: String = str(reward.get("type", "trophy"))
	# Guard: never allow any reward definition to lock or unlock buildings.
	if r_type == "unlock_building" or r_type == "lock_building":
		return {}
	claimed_rewards.append(id)
	var amount: int = maxi(0, int(reward.get("amount", 0)))
	if amount > 0:
		world.funds += amount
		total_grants_earned += amount
	var label: String = str(reward.get("label", reward.get("title", "")))
	if not label.is_empty() and not earned_titles.has(label):
		earned_titles.append(label)
	reward_granted.emit(id, reward)
	return reward


## Scenario completion is still valid practice, but cannot award a trophy in a cheat city.
func award_scenario(world: SimWorld, id: String) -> bool:
	var trophy: String = "scenario:" + id
	if world.cheats.has_used() or unlocked.has(trophy):
		return false
	unlocked.append(trophy)
	unlock_months[trophy] = world.month_count
	if not claimed_rewards.has(trophy):
		claimed_rewards.append(trophy)
	return true


func is_unlocked(id: String) -> bool:
	return unlocked.has(id)


func has_claimed_reward(id: String) -> bool:
	return claimed_rewards.has(id)


func get_def(id: String) -> Dictionary:
	for d: Dictionary in defs:
		if str(d.get("id", "")) == id:
			return d
	return {}


## Progress snapshot for one achievement (safe for UI cards; hides secret details until earned).
func progress_for(world: SimWorld, id: String) -> Dictionary:
	var d: Dictionary = get_def(id)
	if d.is_empty():
		return {}
	var earned: bool = is_unlocked(id)
	var is_secret: bool = bool(d.get("secret", false))
	var conds: Array = d.get("all", [[d.get("stat", ""), d.get("op", ">="), d.get("value", 0)]]) as Array
	var current_val: float = 0.0
	var target_val: float = 0.0
	var fraction: float = 1.0 if earned else 0.0
	if not conds.is_empty():
		var first: Array = conds[0] as Array
		var stat_name: String = str(first[0])
		var op: String = str(first[1])
		current_val = world.wide.stat(world, stat_name)
		target_val = world.wide.stat(world, str(first[2]).trim_prefix("@")) if str(first[2]).begins_with("@") else float(first[2])
		if not earned:
			if op == ">=" or op == ">":
				fraction = clampf(current_val / maxf(1.0, target_val), 0.0, 0.99)
			elif op == "<=" or op == "<":
				fraction = 1.0 if ScenarioSystem.compare(current_val, op, target_val) else 0.0
			else:
				fraction = 1.0 if ScenarioSystem.compare(current_val, op, target_val) else 0.0
	var reward: Dictionary = d.get("reward", {}) as Dictionary if typeof(d.get("reward", {})) == TYPE_DICTIONARY else {}
	return {
		"id": id,
		"name": "Secret Achievement" if (is_secret and not earned) else str(d.get("name", id)),
		"text": "Keep playing to discover this city honour." if (is_secret and not earned) else str(d.get("text", "")),
		"category": str(d.get("category", "general")),
		"secret": is_secret,
		"unlocked": earned,
		"unlock_month": int(unlock_months.get(id, -1)),
		"current": current_val,
		"target": target_val,
		"progress": fraction,
		"reward": {} if (is_secret and not earned) else reward.duplicate(true),
		"reward_claimed": claimed_rewards.has(id),
	}


## Complete screen-ready summary of all achievements and city rewards.
func summary(world: SimWorld) -> Dictionary:
	var items: Array[Dictionary] = []
	var by_category: Dictionary = {}
	var unlocked_count: int = 0
	var visible_total: int = 0
	for d: Dictionary in defs:
		var id: String = str(d.get("id", ""))
		var item: Dictionary = progress_for(world, id)
		if item.is_empty():
			continue
		var cat: String = str(item["category"])
		if not by_category.has(cat):
			by_category[cat] = {"unlocked": 0, "total": 0}
		var bucket: Dictionary = by_category[cat] as Dictionary
		bucket["total"] = int(bucket["total"]) + 1
		if bool(item["unlocked"]):
			unlocked_count += 1
			bucket["unlocked"] = int(bucket["unlocked"]) + 1
		if not bool(item["secret"]) or bool(item["unlocked"]):
			visible_total += 1
		by_category[cat] = bucket
		items.append(item)
	return {
		"unlocked_count": unlocked_count,
		"total_count": defs.size(),
		"visible_total": visible_total,
		"earned_titles": earned_titles.duplicate(),
		"total_grants_earned": total_grants_earned,
		"recent_unlocks": recent_unlocks.duplicate(true),
		"by_category": by_category,
		"items": items,
		"cheats_locked": world.cheats.has_used(),
		"locks_buildings": LOCKS_BUILDINGS,
	}


## Save all city achievement & reward records in a backwards-compatible dictionary.
func to_dict() -> Dictionary:
	return {
		"unlocked": unlocked.duplicate(),
		"unlock_months": unlock_months.duplicate(),
		"claimed_rewards": claimed_rewards.duplicate(),
		"earned_titles": earned_titles.duplicate(),
		"total_grants_earned": total_grants_earned,
	}


## Restore records from a save; handles legacy saves that only stored unlocked IDs.
func from_dict(d: Dictionary, legacy_unlocked: Array = []) -> void:
	unlocked.clear()
	unlock_months.clear()
	claimed_rewards.clear()
	earned_titles.clear()
	recent_unlocks.clear()
	total_grants_earned = int(d.get("total_grants_earned", 0))

	var src_unlocked: Array = d.get("unlocked", []) as Array
	if src_unlocked.is_empty() and not legacy_unlocked.is_empty():
		src_unlocked = legacy_unlocked
	for v: Variant in src_unlocked:
		var id: String = str(v)
		if not id.is_empty() and not unlocked.has(id):
			unlocked.append(id)

	var months_raw: Variant = d.get("unlock_months", {})
	if typeof(months_raw) == TYPE_DICTIONARY:
		for k: Variant in (months_raw as Dictionary).keys():
			unlock_months[str(k)] = int((months_raw as Dictionary)[k])

	var claimed_raw: Variant = d.get("claimed_rewards", [])
	if typeof(claimed_raw) == TYPE_ARRAY:
		for v: Variant in (claimed_raw as Array):
			var id: String = str(v)
			if not id.is_empty() and not claimed_rewards.has(id):
				claimed_rewards.append(id)

	var titles_raw: Variant = d.get("earned_titles", [])
	if typeof(titles_raw) == TYPE_ARRAY:
		for v: Variant in (titles_raw as Array):
			var title_str: String = str(v)
			if not title_str.is_empty() and not earned_titles.has(title_str):
				earned_titles.append(title_str)

	# Legacy save migration: previously unlocked IDs keep their unlocked state,
	# get month -1 (unknown date), and are marked claimed so reloading never
	# retroactively dumps cash grants.
	for id: String in unlocked:
		if not unlock_months.has(id):
			unlock_months[id] = -1
		if not claimed_rewards.has(id):
			claimed_rewards.append(id)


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
