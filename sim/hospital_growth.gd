class_name HospitalGrowth
extends RefCounted
## One hospital that is upgraded in five steps, against several small clinics.
## Not used by the game yet.

const LEVEL_SPECS: Array[Dictionary] = [
	{"level": 1, "name": "Community Hospital",      "capacity": 1000,  "land": 4,  "cost": 12000, "build_months": 3, "upkeep": 420,  "radius": 18.0},
	{"level": 2, "name": "District Hospital",       "capacity": 2500,  "land": 6,  "cost": 18000, "build_months": 4, "upkeep": 920,  "radius": 30.0},
	{"level": 3, "name": "General Hospital",        "capacity": 5000,  "land": 9,  "cost": 30000, "build_months": 5, "upkeep": 1680, "radius": 46.0},
	{"level": 4, "name": "Regional Medical Center", "capacity": 7500,  "land": 12, "cost": 42000, "build_months": 6, "upkeep": 2380, "radius": 68.0},
	{"level": 5, "name": "Grand City Hospital",     "capacity": 10000, "land": 16, "cost": 55000, "build_months": 7, "upkeep": 3000, "radius": 120.0},
]

const CLINIC_CAPACITY: int = 1000
const CLINIC_LAND: int = 2
const CLINIC_COST: int = 9000
const CLINIC_BUILD_MONTHS: int = 1
const CLINIC_UPKEEP: int = 480
const CLINIC_RADIUS: float = 14.0

const EDGE_EFFECTIVENESS: float = 0.25
const FALLOFF_POWER: float = 1.10
const CANCEL_REFUND_RATIO: float = 0.50
const MIN_CITY_RADIUS: float = 68.0
const MAX_CITY_RADIUS: float = 10000.0
const MAX_PATIENTS_INPUT: int = 100000000

var _x: float = 0.0
var _y: float = 0.0
var _city_max_radius: float = 120.0
var _level: int = 1
var _operational: bool = true
var _upgrading: bool = false
var _target_level: int = 1
var _months_remaining: int = 0
var _pending_upgrade_cost: int = 0
var _pending_upgrade_land: int = 0
var _total_invested: int = 12000
var _months_active: int = 0


func _init(pos_x: float = 0.0, pos_y: float = 0.0, start_built: bool = true, city_max_radius: float = 120.0) -> void:
	_x = 0.0 if (is_nan(pos_x) or is_inf(pos_x)) else pos_x
	_y = 0.0 if (is_nan(pos_y) or is_inf(pos_y)) else pos_y
	var raw_r: float = 120.0 if (is_nan(city_max_radius) or is_inf(city_max_radius)) else city_max_radius
	_city_max_radius = clampf(raw_r, MIN_CITY_RADIUS, MAX_CITY_RADIUS)
	_level = 1
	_operational = start_built
	_upgrading = not _operational
	_target_level = 1
	_months_remaining = 0 if _operational else int(LEVEL_SPECS[0]["build_months"])
	_pending_upgrade_cost = 0 if _operational else int(LEVEL_SPECS[0]["cost"])
	_pending_upgrade_land = 0 if _operational else int(LEVEL_SPECS[0]["land"])
	_total_invested = int(LEVEL_SPECS[0]["cost"])
	_months_active = 0


func _spec(lvl: int) -> Dictionary:
	var idx: int = clampi(lvl, 1, LEVEL_SPECS.size()) - 1
	return LEVEL_SPECS[idx]


func level() -> int:
	return _level


func is_operational() -> bool:
	return _operational


func is_upgrading() -> bool:
	return _upgrading


func months_remaining() -> int:
	return _months_remaining


func capacity() -> int:
	if not _operational:
		return 0
	return int(_spec(_level)["capacity"])


func land_tiles() -> int:
	return int(_spec(_level)["land"])


func monthly_upkeep() -> int:
	if not _operational:
		return 0
	return int(_spec(_level)["upkeep"])


func coverage_radius() -> float:
	if not _operational:
		return 0.0
	var base_r: float = float(_spec(_level)["radius"])
	if _level >= LEVEL_SPECS.size():
		return maxf(base_r, _city_max_radius)
	return base_r


func total_invested() -> int:
	return _total_invested


func next_upgrade_requirements() -> Dictionary:
	if _level >= LEVEL_SPECS.size():
		return {}
	var cur: Dictionary = _spec(_level)
	var nxt: Dictionary = _spec(_level + 1)
	return {
		"target_level": int(nxt["level"]),
		"name": str(nxt["name"]),
		"capacity": int(nxt["capacity"]),
		"money_needed": int(nxt["cost"]),
		"extra_land_needed": int(nxt["land"]) - int(cur["land"]),
		"total_land": int(nxt["land"]),
		"build_months": int(nxt["build_months"]),
	}


func start_upgrade(available_money: int, available_extra_land: int) -> Dictionary:
	if not _operational:
		return {"ok": false, "reason": "Initial hospital construction is still in progress.", "money_spent": 0, "land_used": 0, "build_months": 0}
	if _upgrading:
		return {"ok": false, "reason": "Upgrade already in progress.", "money_spent": 0, "land_used": 0, "build_months": 0}
	if _level >= LEVEL_SPECS.size():
		return {"ok": false, "reason": "Hospital is already at maximum level.", "money_spent": 0, "land_used": 0, "build_months": 0}
	var req: Dictionary = next_upgrade_requirements()
	var money_needed: int = int(req["money_needed"])
	var land_needed: int = int(req["extra_land_needed"])
	var build_months: int = int(req["build_months"])
	if available_money < money_needed:
		return {"ok": false, "reason": "Not enough money for upgrade.", "money_spent": 0, "land_used": 0, "build_months": 0}
	if available_extra_land < land_needed:
		return {"ok": false, "reason": "Not enough adjacent land for upgrade.", "money_spent": 0, "land_used": 0, "build_months": 0}

	_upgrading = true
	_target_level = int(req["target_level"])
	_months_remaining = build_months
	_pending_upgrade_cost = money_needed
	_pending_upgrade_land = land_needed
	_total_invested += money_needed
	return {
		"ok": true,
		"reason": "",
		"money_spent": money_needed,
		"land_used": land_needed,
		"build_months": build_months,
	}


func cancel_upgrade() -> Dictionary:
	if not _upgrading or not _operational:
		return {"ok": false, "reason": "No active upgrade to cancel.", "money_refunded": 0, "land_released": 0}
	var refund: int = int(round(float(_pending_upgrade_cost) * CANCEL_REFUND_RATIO))
	var land_released: int = _pending_upgrade_land
	_total_invested = maxi(0, _total_invested - refund)
	_upgrading = false
	_target_level = _level
	_months_remaining = 0
	_pending_upgrade_cost = 0
	_pending_upgrade_land = 0
	return {
		"ok": true,
		"reason": "",
		"money_refunded": refund,
		"land_released": land_released,
	}


func step_month() -> Dictionary:
	_months_active += 1
	var completed: bool = false
	if _upgrading:
		_months_remaining -= 1
		if _months_remaining <= 0:
			_operational = true
			_level = _target_level
			_upgrading = false
			_months_remaining = 0
			_pending_upgrade_cost = 0
			_pending_upgrade_land = 0
			completed = true
	return {
		"level": _level,
		"operational": _operational,
		"capacity": capacity(),
		"upkeep": monthly_upkeep(),
		"upgrading": _upgrading,
		"months_remaining": _months_remaining,
		"upgrade_completed": completed,
	}


func serve_patients(patient_demand: int) -> Dictionary:
	var demand: int = clampi(patient_demand, 0, MAX_PATIENTS_INPUT)
	var cap: int = capacity()
	var served: int = mini(demand, cap)
	var unserved: int = maxi(0, demand - cap)
	var load_ratio: float = (float(demand) / float(cap)) if cap > 0 else (1.0 if demand > 0 else 0.0)
	return {
		"demand": demand,
		"served": served,
		"unserved": unserved,
		"load_ratio": load_ratio,
	}


static func effectiveness_for_radius(distance: float, radius: float) -> float:
	if is_nan(distance) or is_inf(distance) or is_nan(radius) or is_inf(radius) or radius <= 0.0:
		return 0.0
	var d: float = maxf(0.0, distance)
	if d > radius:
		return 0.0
	var ratio: float = d / radius
	return 1.0 - (1.0 - EDGE_EFFECTIVENESS) * pow(ratio, FALLOFF_POWER)


func effectiveness_at_distance(distance: float) -> float:
	return effectiveness_for_radius(distance, coverage_radius())


func effectiveness_at_point(px: float, py: float) -> float:
	if is_nan(px) or is_inf(px) or is_nan(py) or is_inf(py):
		return 0.0
	var dx: float = px - _x
	var dy: float = py - _y
	var dist: float = sqrt(dx * dx + dy * dy)
	return effectiveness_at_distance(dist)


func to_dict() -> Dictionary:
	return {
		"x": _x,
		"y": _y,
		"city_max_radius": _city_max_radius,
		"level": _level,
		"operational": _operational,
		"upgrading": _upgrading,
		"target_level": _target_level,
		"months_remaining": _months_remaining,
		"pending_upgrade_cost": _pending_upgrade_cost,
		"pending_upgrade_land": _pending_upgrade_land,
		"total_invested": _total_invested,
		"months_active": _months_active,
	}


static func from_dict(data: Dictionary) -> HospitalGrowth:
	var h: HospitalGrowth = HospitalGrowth.new(
		float(data.get("x", 0.0)),
		float(data.get("y", 0.0)),
		bool(data.get("operational", true)),
		float(data.get("city_max_radius", 120.0))
	)
	h._level = clampi(int(data.get("level", 1)), 1, LEVEL_SPECS.size())
	h._operational = bool(data.get("operational", true))
	h._upgrading = bool(data.get("upgrading", false))
	h._target_level = clampi(int(data.get("target_level", h._level)), h._level, LEVEL_SPECS.size())
	h._months_remaining = maxi(0, int(data.get("months_remaining", 0)))
	h._pending_upgrade_cost = maxi(0, int(data.get("pending_upgrade_cost", 0)))
	h._pending_upgrade_land = maxi(0, int(data.get("pending_upgrade_land", 0)))

	if not h._operational:
		h._level = 1
		h._target_level = 1
		if h._months_remaining <= 0:
			h._operational = true
			h._upgrading = false
			h._pending_upgrade_cost = 0
			h._pending_upgrade_land = 0
		else:
			h._upgrading = true
	else:
		if h._months_remaining <= 0 or h._level >= LEVEL_SPECS.size() or h._target_level <= h._level:
			h._upgrading = false
			h._target_level = h._level
			h._months_remaining = 0
			h._pending_upgrade_cost = 0
			h._pending_upgrade_land = 0

	h._total_invested = maxi(0, int(data.get("total_invested", int(LEVEL_SPECS[0]["cost"]))))
	h._months_active = maxi(0, int(data.get("months_active", 0)))
	return h


static func compare_city_strategy(districts: Array[Dictionary], horizon_months: int, city_max_radius: float = 120.0) -> Dictionary:
	var total_patients: int = 0
	for d: Dictionary in districts:
		total_patients += maxi(0, int(d.get("patients", 0)))

	var chosen_spec: Dictionary = LEVEL_SPECS[LEVEL_SPECS.size() - 1]
	var cum_cost: int = 0
	var cum_months: int = 0
	for sp: Dictionary in LEVEL_SPECS:
		cum_cost += int(sp["cost"])
		cum_months += int(sp["build_months"])
		chosen_spec = sp
		if int(sp["capacity"]) >= total_patients:
			break

	var chosen_radius: float = float(chosen_spec["radius"])
	if int(chosen_spec["level"]) >= LEVEL_SPECS.size():
		chosen_radius = maxf(chosen_radius, clampf(city_max_radius, MIN_CITY_RADIUS, MAX_CITY_RADIUS))

	var hosp_eff_sum: float = 0.0
	var clinic_eff_sum: float = 0.0
	for d: Dictionary in districts:
		var pts: int = maxi(0, int(d.get("patients", 0)))
		hosp_eff_sum += float(pts) * effectiveness_for_radius(float(d.get("dist_from_center", 0.0)), chosen_radius)
		clinic_eff_sum += float(pts) * effectiveness_for_radius(float(d.get("local_clinic_dist", 0.0)), CLINIC_RADIUS)

	var hosp_avg_eff: float = hosp_eff_sum / float(total_patients) if total_patients > 0 else 0.0
	var clinic_avg_eff: float = clinic_eff_sum / float(total_patients) if total_patients > 0 else 0.0
	var months: int = maxi(0, horizon_months)
	var hosp_total_cost: int = cum_cost + int(chosen_spec["upkeep"]) * months

	var clinics_needed: int = 0
	if total_patients > 0:
		clinics_needed = maxi(1, int(ceil(float(total_patients) / float(CLINIC_CAPACITY))))
	var clinics_upfront: int = clinics_needed * CLINIC_COST
	var clinics_upkeep: int = clinics_needed * CLINIC_UPKEEP
	var clinics_total_cost: int = clinics_upfront + clinics_upkeep * months
	var clinics_land: int = clinics_needed * CLINIC_LAND

	return {
		"total_patients": total_patients,
		"hospital_level": int(chosen_spec["level"]),
		"hospital_upfront": cum_cost,
		"hospital_upkeep": int(chosen_spec["upkeep"]),
		"hospital_total_cost": hosp_total_cost,
		"hospital_land": int(chosen_spec["land"]),
		"hospital_build_months": cum_months,
		"hospital_avg_eff": hosp_avg_eff,
		"clinics_needed": clinics_needed,
		"clinics_upfront": clinics_upfront,
		"clinics_upkeep": clinics_upkeep,
		"clinics_total_cost": clinics_total_cost,
		"clinics_land": clinics_land,
		"clinics_build_months": CLINIC_BUILD_MONTHS,
		"clinics_avg_eff": clinic_avg_eff,
	}
