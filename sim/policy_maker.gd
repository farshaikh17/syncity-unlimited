class_name PolicyMaker
extends RefCounted
## Checks and prices a city rule the player makes.
## Not used by the game yet.

const MAX_EFFECTS: int = 4
const MIN_NAME_LEN: int = 3
const MAX_NAME_LEN: int = 48
const GOOD_EXPONENT: float = 1.70
const BAD_EXPONENT: float = 1.25
const BAD_REBATE_FACTOR: float = 0.55
const MAX_BAD_DISCOUNT_RATIO: float = 0.65
const MULTI_GOOD_SURCHARGE: float = 0.10
const MIN_GOOD_PRICE: int = 1
const MAX_POPULATION: int = 100000000
const EPSILON: float = 1e-9

const NEGATIVE_IS_GOOD: Dictionary = {
	"crime": {"min": -0.40, "max": 0.40, "scale": 0.40, "weight": 110.0, "min_step": 0.04},
	"fire": {"min": -0.40, "max": 0.40, "scale": 0.40, "weight": 100.0, "min_step": 0.04},
	"pollution": {"min": -0.40, "max": 0.40, "scale": 0.40, "weight": 115.0, "min_step": 0.04},
	"garbage": {"min": -0.40, "max": 0.40, "scale": 0.40, "weight": 90.0, "min_step": 0.04},
	"water": {"min": -0.40, "max": 0.40, "scale": 0.40, "weight": 85.0, "min_step": 0.04},
	"power": {"min": -0.40, "max": 0.40, "scale": 0.40, "weight": 85.0, "min_step": 0.04},
	"traffic": {"min": -0.40, "max": 0.40, "scale": 0.40, "weight": 105.0, "min_step": 0.04},
}

const POSITIVE_IS_GOOD: Dictionary = {
	"demand_r": {"min": -0.15, "max": 0.15, "scale": 0.15, "weight": 95.0, "min_step": 0.015},
	"demand_c": {"min": -0.15, "max": 0.15, "scale": 0.15, "weight": 95.0, "min_step": 0.015},
	"demand_i": {"min": -0.15, "max": 0.15, "scale": 0.15, "weight": 95.0, "min_step": 0.015},
	"health": {"min": -5.0, "max": 5.0, "scale": 5.0, "weight": 120.0, "min_step": 0.5},
	"education": {"min": -5.0, "max": 5.0, "scale": 5.0, "weight": 120.0, "min_step": 0.5},
	"rating": {"min": -5.0, "max": 5.0, "scale": 5.0, "weight": 130.0, "min_step": 0.5},
}


static func _get_spec(key: String) -> Dictionary:
	if NEGATIVE_IS_GOOD.has(key):
		return NEGATIVE_IS_GOOD[key] as Dictionary
	if POSITIVE_IS_GOOD.has(key):
		return POSITIVE_IS_GOOD[key] as Dictionary
	return {}


static func _is_known_effect(key: String) -> bool:
	return NEGATIVE_IS_GOOD.has(key) or POSITIVE_IS_GOOD.has(key)


static func _is_finite_number(val: Variant) -> bool:
	if typeof(val) != TYPE_INT and typeof(val) != TYPE_FLOAT:
		return false
	var f: float = float(val)
	return not (is_nan(f) or is_inf(f))


static func _is_good_direction(key: String, value: float) -> bool:
	if NEGATIVE_IS_GOOD.has(key):
		return value < 0.0
	return value > 0.0


static func _sorted_keys(dict_in: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for raw_key: Variant in dict_in.keys():
		if typeof(raw_key) == TYPE_STRING:
			out.append(raw_key as String)
	out.sort()
	return out


static func check(policy: Dictionary) -> String:
	if policy == null:
		return "Policy must be a dictionary."

	var raw_name: Variant = policy.get("name", "")
	if typeof(raw_name) != TYPE_STRING:
		return "Policy name must be text."
	var name_str: String = raw_name as String
	if name_str.contains("\n") or name_str.contains("\r") or name_str.contains("\t"):
		return "Policy name cannot contain line breaks or tabs."
	var clean_name: String = name_str.strip_edges()
	if clean_name.length() < MIN_NAME_LEN:
		return "Policy name must be at least %d characters." % MIN_NAME_LEN
	if clean_name.length() > MAX_NAME_LEN:
		return "Policy name must be at most %d characters." % MAX_NAME_LEN

	var raw_effects: Variant = policy.get("effects", null)
	if typeof(raw_effects) != TYPE_DICTIONARY:
		return "Policy effects must be a dictionary."
	var effects: Dictionary = raw_effects as Dictionary
	if effects.is_empty():
		return "Policy must have at least 1 effect."
	if effects.size() > MAX_EFFECTS:
		return "Policy can have at most %d effects." % MAX_EFFECTS

	for raw_key: Variant in effects.keys():
		if typeof(raw_key) != TYPE_STRING or not _is_known_effect(raw_key as String):
			return "Unknown effect: %s." % str(raw_key)

	var good_count: int = 0
	var keys: Array[String] = _sorted_keys(effects)
	for key: String in keys:
		var raw_val: Variant = effects[key]
		if not _is_finite_number(raw_val):
			return "Effect %s must be a finite number." % key
		var val: float = float(raw_val)
		var spec: Dictionary = _get_spec(key)
		var min_val: float = float(spec["min"])
		var max_val: float = float(spec["max"])
		var min_step: float = float(spec["min_step"])
		if absf(val) <= EPSILON:
			return "Effect %s cannot be zero." % key
		if val < min_val - EPSILON or val > max_val + EPSILON:
			return "Effect %s must be between %s and %s." % [key, str(min_val), str(max_val)]
		if absf(val) < min_step - EPSILON:
			return "Effect %s magnitude must be at least %s." % [key, str(min_step)]
		if _is_good_direction(key, val):
			good_count += 1

	if good_count == 0:
		return "Policy must include at least one beneficial effect."
	return ""


static func price_per_1000(effects: Dictionary) -> int:
	if effects == null or effects.is_empty():
		return 0

	var gross_good: float = 0.0
	var bad_rebate: float = 0.0
	var good_count: int = 0

	var keys: Array[String] = _sorted_keys(effects)
	for key: String in keys:
		if not _is_known_effect(key):
			continue
		var raw_val: Variant = effects[key]
		if not _is_finite_number(raw_val):
			continue
		var spec: Dictionary = _get_spec(key)
		var min_val: float = float(spec["min"])
		var max_val: float = float(spec["max"])
		var scale_val: float = float(spec["scale"])
		var weight_val: float = float(spec["weight"])
		var val: float = clampf(float(raw_val), min_val, max_val)
		if absf(val) <= EPSILON:
			continue
		var norm: float = absf(val) / scale_val
		if _is_good_direction(key, val):
			gross_good += weight_val * pow(norm, GOOD_EXPONENT)
			good_count += 1
		else:
			bad_rebate += weight_val * BAD_REBATE_FACTOR * pow(norm, BAD_EXPONENT)

	if good_count == 0 or gross_good <= EPSILON:
		return 0

	var synergy_mult: float = 1.0 + MULTI_GOOD_SURCHARGE * float(good_count - 1)
	var gross_with_synergy: float = gross_good * synergy_mult
	var max_discount: float = gross_with_synergy * MAX_BAD_DISCOUNT_RATIO
	var applied_discount: float = minf(bad_rebate, max_discount)
	var net_cost: float = gross_with_synergy - applied_discount
	return maxi(MIN_GOOD_PRICE, int(ceil(net_cost - EPSILON)))


static func monthly_cost(effects: Dictionary, population: int) -> int:
	var pop: int = clampi(population, 0, MAX_POPULATION)
	if pop <= 0:
		return 0
	var rate: int = price_per_1000(effects)
	if rate <= 0:
		return 0
	return maxi(MIN_GOOD_PRICE, int(ceil(float(rate) * (float(pop) / 1000.0) - EPSILON)))


static func city_monthly_cost(active_policies: Array, population: int) -> int:
	var pop: int = clampi(population, 0, MAX_POPULATION)
	if pop <= 0 or active_policies == null or active_policies.is_empty():
		return 0

	var base_rate_sum: float = 0.0
	var good_norm_sums: Dictionary = {}
	var good_individual_cost: Dictionary = {}

	for raw_pol: Variant in active_policies:
		if typeof(raw_pol) != TYPE_DICTIONARY:
			continue
		var pol: Dictionary = raw_pol as Dictionary
		var effs_variant: Variant = pol.get("effects", pol)
		if typeof(effs_variant) != TYPE_DICTIONARY:
			continue
		var effs: Dictionary = effs_variant as Dictionary
		base_rate_sum += float(price_per_1000(effs))
		var keys: Array[String] = _sorted_keys(effs)
		for key: String in keys:
			if not _is_known_effect(key):
				continue
			var raw_val: Variant = effs[key]
			if not _is_finite_number(raw_val):
				continue
			var spec: Dictionary = _get_spec(key)
			var val: float = clampf(float(raw_val), float(spec["min"]), float(spec["max"]))
			if absf(val) > EPSILON and _is_good_direction(key, val):
				var norm: float = absf(val) / float(spec["scale"])
				var weight_val: float = float(spec["weight"])
				var prev_norm: float = float(good_norm_sums.get(key, 0.0))
				var prev_cost: float = float(good_individual_cost.get(key, 0.0))
				good_norm_sums[key] = prev_norm + norm
				good_individual_cost[key] = prev_cost + weight_val * pow(norm, GOOD_EXPONENT)

	var split_surcharge: float = 0.0
	var sum_keys: Array[String] = _sorted_keys(good_norm_sums)
	for key: String in sum_keys:
		var spec: Dictionary = _get_spec(key)
		var total_norm: float = float(good_norm_sums[key])
		var combined_cost: float = float(spec["weight"]) * pow(total_norm, GOOD_EXPONENT)
		var extra: float = combined_cost - float(good_individual_cost[key])
		if extra > 0.0:
			split_surcharge += extra

	var total_rate: float = base_rate_sum + split_surcharge
	if total_rate <= EPSILON:
		return 0
	return maxi(MIN_GOOD_PRICE, int(ceil(total_rate * (float(pop) / 1000.0) - EPSILON)))
