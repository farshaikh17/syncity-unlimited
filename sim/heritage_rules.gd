class_name HeritageRules
extends RefCounted
## Old buildings the mayor may choose to protect.
## The game calls step_month from the budget, and the adviser list shows the offer.

# Designer-tunable constants
const MIN_AGE_MONTHS: int = 360
const MAX_HERITAGE_PER_CITY: int = 5
const MIN_SPACING_TILES: float = 12.0
const OFFER_COOLDOWN_MONTHS: int = 24
const OFFER_EXPIRY_MONTHS: int = 6
const BASE_NOMINATION_CHANCE: float = 0.025
const AGE_BONUS_PER_YEAR: float = 0.001
const MAX_NOMINATION_CHANCE: float = 0.06
const SPREAD_WEIGHT: float = 0.15
const SPREAD_CAP_TILES: float = 50.0

# Plain whole-number money and tourist rewards
const BASE_MONTHLY_COST: int = 120
const COST_PER_TIER: int = 60
const BASE_MONTHLY_TOURISTS: int = 45
const TOURISTS_PER_TIER: int = 25
const TOURISTS_PER_DECADE_OVER_MIN: int = 10
const MAX_AGE_DECADES_BONUS: int = 10
const MIN_TIER: int = 1
const MAX_TIER: int = 4

const ELIGIBLE_STAGES: Array[String] = ["finished", "worn"]

var protected_buildings: Dictionary = {}
var offered_ids: Dictionary = {}
var pending_offer: Dictionary = {}
var last_offer_month: int = -1000000
var expired_offers_count: int = 0

## The game's monthly step. Offers the best old building, if the time has come. Returns the new offer or {}.
func step_month(world: SimWorld) -> Dictionary:
	var month: int = world.month_count
	expire_stale_offer(month)
	if not pending_offer.is_empty() or protected_buildings.size() >= MAX_HERITAGE_PER_CITY or month - last_offer_month < OFFER_COOLDOWN_MONTHS or month < MIN_AGE_MONTHS:
		return {}
	var best: Dictionary = {}
	var best_score: float = -1.0
	for id_v: Variant in world.buildings:
		var b: Dictionary = world.buildings[id_v] as Dictionary
		var age: int = month - int(b.get("built_month", month))
		if age < MIN_AGE_MONTHS or bool(b.get("abandoned", false)):
			continue
		var at: Vector2i = b["origin"] as Vector2i
		var cand: Dictionary = {"building_id": int(id_v), "age_months": age, "x": at.x, "y": at.y, "tier": int(b.get("tier", 1))}
		# Cheap test first: only a building older than the best so far (plus the most that spread can add) can win.
		if float(age) / 120.0 + SPREAD_CAP_TILES * SPREAD_WEIGHT <= best_score or not is_eligible_candidate(cand):
			continue
		var score: float = _candidate_score(cand)
		if score > best_score:
			best_score = score
			best = cand
	if best.is_empty():
		return {}
	return evaluate_month([best], month)


static func _det_roll(month: int, building_id: int) -> float:
	var x: int = ((month & 0x7FFFFFFF) ^ ((building_id * 2654435761) & 0x7FFFFFFF)) & 0x7FFFFFFF
	x = ((x * 1103515245) + 12345) & 0x7FFFFFFF
	x = (x ^ (x >> 16)) & 0x7FFFFFFF
	return float(x % 100000) / 100000.0

static func _distance(x1: float, y1: float, x2: float, y2: float) -> float:
	var dx: float = x1 - x2
	var dy: float = y1 - y2
	return sqrt(dx * dx + dy * dy)

static func compute_monthly_cost(tier: int) -> int:
	var t: int = clampi(tier, MIN_TIER, MAX_TIER)
	return BASE_MONTHLY_COST + t * COST_PER_TIER

static func compute_monthly_tourists(tier: int, age_months: int) -> int:
	var t: int = clampi(tier, MIN_TIER, MAX_TIER)
	var extra_months: int = maxi(0, age_months - MIN_AGE_MONTHS)
	var extra_decades: int = mini(MAX_AGE_DECADES_BONUS, extra_months / 120)
	return BASE_MONTHLY_TOURISTS + t * TOURISTS_PER_TIER + extra_decades * TOURISTS_PER_DECADE_OVER_MIN

## The building is gone, so its protection and any open offer for it go too.
func forget(building_id: int) -> void:
	protected_buildings.erase(building_id)
	if int(pending_offer.get("building_id", -1)) == building_id:
		pending_offer = {}

func is_protected(building_id: int) -> bool:
	return protected_buildings.has(building_id)

func can_rebuild(building_id: int) -> bool:
	return not is_protected(building_id)

func has_been_offered(building_id: int) -> bool:
	return offered_ids.has(building_id)

func get_protected_ids() -> Array[int]:
	var ids: Array[int] = []
	for key: Variant in protected_buildings.keys():
		ids.append(int(key))
	ids.sort()
	return ids

func nearest_heritage_distance(x: float, y: float) -> float:
	if protected_buildings.is_empty():
		return -1.0
	var best: float = INF
	for key: Variant in protected_buildings.keys():
		var rec: Dictionary = protected_buildings[key]
		var d: float = _distance(x, y, float(rec["x"]), float(rec["y"]))
		if d < best:
			best = d
	return snappedf(best, 0.001)

func is_far_enough(x: float, y: float) -> bool:
	var nearest: float = nearest_heritage_distance(x, y)
	return nearest < 0.0 or nearest >= MIN_SPACING_TILES

func is_eligible_candidate(candidate: Dictionary) -> bool:
	if not candidate.has("building_id"):
		return false
	var b_id: int = int(candidate.get("building_id", 0))
	var age: int = int(candidate.get("age_months", 0))
	var x: float = float(candidate.get("x", 0.0))
	var y: float = float(candidate.get("y", 0.0))
	var stage: String = str(candidate.get("stage", "finished"))

	if age < MIN_AGE_MONTHS:
		return false
	if not ELIGIBLE_STAGES.has(stage):
		return false
	if has_been_offered(b_id):
		return false
	if is_protected(b_id):
		return false
	if not is_far_enough(x, y):
		return false
	return true

func expire_stale_offer(current_month: int) -> bool:
	if pending_offer.is_empty():
		return false
	var offered_m: int = int(pending_offer.get("offered_month", current_month))
	if (current_month - offered_m) >= OFFER_EXPIRY_MONTHS:
		pending_offer = {}
		expired_offers_count += 1
		return true
	return false

func _candidate_score(cand: Dictionary) -> float:
	var age_score: float = float(int(cand.get("age_months", 0))) / 120.0
	var dist: float = nearest_heritage_distance(float(cand.get("x", 0.0)), float(cand.get("y", 0.0)))
	var spread_score: float = 0.0 if dist < 0.0 else minf(SPREAD_CAP_TILES, dist) * SPREAD_WEIGHT
	return age_score + spread_score

func _compare_candidates(a: Dictionary, b: Dictionary) -> bool:
	var sa: float = _candidate_score(a)
	var sb: float = _candidate_score(b)
	if not is_equal_approx(sa, sb):
		return sa > sb
	return int(a.get("building_id", 0)) < int(b.get("building_id", 0))

func evaluate_month(candidates: Array, current_month: int, rng: RandomNumberGenerator = null) -> Dictionary:
	expire_stale_offer(current_month)
	if not pending_offer.is_empty():
		return {}
	if protected_buildings.size() >= MAX_HERITAGE_PER_CITY:
		return {}
	if (current_month - last_offer_month) < OFFER_COOLDOWN_MONTHS:
		return {}

	var eligible: Array[Dictionary] = []
	for item: Variant in candidates:
		if item is Dictionary:
			var cand: Dictionary = item
			if is_eligible_candidate(cand):
				eligible.append(cand)

	if eligible.is_empty():
		return {}

	eligible.sort_custom(_compare_candidates)
	var best: Dictionary = eligible[0]
	var b_id: int = int(best["building_id"])
	var age: int = int(best["age_months"])
	var tier: int = clampi(int(best.get("tier", MIN_TIER)), MIN_TIER, MAX_TIER)
	var x: float = float(best.get("x", 0.0))
	var y: float = float(best.get("y", 0.0))

	var extra_years: float = maxf(0.0, float(age - MIN_AGE_MONTHS) / 12.0)
	var chance: float = minf(MAX_NOMINATION_CHANCE, BASE_NOMINATION_CHANCE + extra_years * AGE_BONUS_PER_YEAR)
	var roll: float = rng.randf() if rng != null else _det_roll(current_month, b_id)

	if roll >= chance:
		return {}

	var offer: Dictionary = {
		"building_id": b_id,
		"x": x,
		"y": y,
		"tier": tier,
		"age_months": age,
		"offered_month": current_month,
		"monthly_cost": compute_monthly_cost(tier),
		"monthly_tourists": compute_monthly_tourists(tier, age),
	}
	pending_offer = offer.duplicate()
	offered_ids[b_id] = true
	last_offer_month = current_month
	return offer.duplicate()

func decide_offer(building_id: int, protect: bool) -> Dictionary:
	if pending_offer.is_empty() or int(pending_offer.get("building_id", -1)) != building_id:
		return {"ok": false, "protected": false, "reason": "no_matching_offer"}

	var offer: Dictionary = pending_offer.duplicate()
	pending_offer = {}

	if protect:
		if protected_buildings.size() >= MAX_HERITAGE_PER_CITY:
			return {"ok": false, "protected": false, "reason": "city_cap_reached"}
		if not is_far_enough(float(offer["x"]), float(offer["y"])):
			return {"ok": false, "protected": false, "reason": "too_close"}
		protected_buildings[building_id] = offer
		return {"ok": true, "protected": true, "reason": "protected", "record": offer.duplicate()}

	return {"ok": true, "protected": false, "reason": "declined"}

func remove_protected(building_id: int) -> bool:
	if protected_buildings.has(building_id):
		protected_buildings.erase(building_id)
		return true
	return false

func get_city_totals(current_month: int = -1) -> Dictionary:
	var total_cost: int = 0
	var total_tourists: int = 0
	for key: Variant in protected_buildings.keys():
		var rec: Dictionary = protected_buildings[key]
		total_cost += int(rec["monthly_cost"])
		if current_month >= 0:
			var elapsed: int = maxi(0, current_month - int(rec["offered_month"]))
			var age_now: int = int(rec["age_months"]) + elapsed
			total_tourists += compute_monthly_tourists(int(rec["tier"]), age_now)
		else:
			total_tourists += int(rec["monthly_tourists"])
	var count: int = protected_buildings.size()
	return {
		"protected_count": count,
		"remaining_slots": maxi(0, MAX_HERITAGE_PER_CITY - count),
		"total_monthly_cost": total_cost,
		"total_monthly_tourists": total_tourists,
		"has_pending_offer": not pending_offer.is_empty(),
		"expired_offers_count": expired_offers_count,
	}

func to_dict() -> Dictionary:
	var prot_out: Dictionary = {}
	for key: Variant in protected_buildings.keys():
		var rec: Dictionary = protected_buildings[key]
		prot_out[str(key)] = rec.duplicate()
	var offered_list: Array[int] = []
	for key: Variant in offered_ids.keys():
		offered_list.append(int(key))
	offered_list.sort()
	return {
		"protected_buildings": prot_out,
		"offered_ids": offered_list,
		"pending_offer": pending_offer.duplicate(),
		"last_offer_month": last_offer_month,
		"expired_offers_count": expired_offers_count,
	}

static func _sanitize_record(rec: Dictionary, fallback_id: int = 0) -> Dictionary:
	var b_id: int = int(rec.get("building_id", fallback_id))
	var tier: int = clampi(int(rec.get("tier", MIN_TIER)), MIN_TIER, MAX_TIER)
	var age: int = maxi(0, int(rec.get("age_months", MIN_AGE_MONTHS)))
	return {
		"building_id": b_id,
		"x": float(rec.get("x", 0.0)),
		"y": float(rec.get("y", 0.0)),
		"tier": tier,
		"age_months": age,
		"offered_month": int(rec.get("offered_month", 0)),
		"monthly_cost": maxi(0, int(rec.get("monthly_cost", compute_monthly_cost(tier)))),
		"monthly_tourists": maxi(0, int(rec.get("monthly_tourists", compute_monthly_tourists(tier, age)))),
	}

static func from_dict(data: Dictionary) -> HeritageRules:
	var obj: HeritageRules = HeritageRules.new()
	var raw_prot: Variant = data.get("protected_buildings", {})
	if raw_prot is Dictionary:
		var prot_dict: Dictionary = raw_prot
		var keys: Array[String] = []
		for k: Variant in prot_dict.keys():
			keys.append(str(k))
		keys.sort()
		for k: String in keys:
			if obj.protected_buildings.size() >= MAX_HERITAGE_PER_CITY:
				break
			var val: Variant = prot_dict[k]
			if val is Dictionary:
				var rec: Dictionary = _sanitize_record(val, int(k))
				obj.protected_buildings[int(rec["building_id"])] = rec
	var raw_offered: Variant = data.get("offered_ids", [])
	if raw_offered is Array:
		var offered_arr: Array = raw_offered
		for oid: Variant in offered_arr:
			obj.offered_ids[int(oid)] = true
	var raw_pending: Variant = data.get("pending_offer", {})
	if raw_pending is Dictionary:
		var pend_dict: Dictionary = raw_pending
		if pend_dict.has("building_id"):
			obj.pending_offer = _sanitize_record(pend_dict, int(pend_dict["building_id"]))
	obj.last_offer_month = int(data.get("last_offer_month", -1000000))
	obj.expired_offers_count = maxi(0, int(data.get("expired_offers_count", 0)))
	return obj
