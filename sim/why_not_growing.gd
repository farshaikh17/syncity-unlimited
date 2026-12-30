# Syncity Unlimited — Worker I, Job 5 (Improved): WhyNotGrowing
# GDScript not run in Godot.
# Pure deterministic logic (extends RefCounted, no scenes, nodes, or files).
# Tabs for indentation, static types on every variable, argument, and return value.

class_name WhyNotGrowing
extends RefCounted

# --- Designer-tunable constants ---
const DEMAND_MIN_GROWTH: float = 5.0
const HIGH_TAX_THRESHOLD: float = 12.0
const RICH_HIGH_TAX_THRESHOLD: float = 10.5

const JAM_BLOCK_THRESHOLD: float = 1.05
const JAM_BLOCK_HIGH_DENSITY: float = 0.95

const POLLUTION_RES_THRESHOLD: float = 40.0
const POLLUTION_RICH_THRESHOLD: float = 22.0
const POLLUTION_COM_THRESHOLD: float = 55.0

const CRIME_BLOCK_THRESHOLD: float = 45.0
const RICH_CRIME_THRESHOLD: float = 28.0

const SCHOOL_MIN_MIDDLE_RICH: float = 45.0
const SCHOOL_MIN_OFFICE: float = 55.0

const JOBS_MIN_RES: float = 40.0
const CUSTOMERS_MIN_COM: float = 40.0
const WORKERS_MIN_EMP: float = 40.0
const FREIGHT_MIN_IND: float = 35.0

const FIRE_MIN_HIGH_DENSITY: float = 40.0
const TRANSIT_MIN_HIGH_DENSITY: float = 30.0
const LAND_VALUE_MIN_RICH: float = 55.0
const PARK_MIN_RICH: float = 35.0
const MIN_TILES_HIGH_DENSITY: int = 4

const SCORE_NO_ROAD: float = 100.0
const SCORE_UTILITY_DISCONNECTED: float = 98.0
const SCORE_NO_POWER: float = 96.0
const SCORE_NO_WATER: float = 94.0
const SCORE_ABANDONED: float = 91.0
const SCORE_SOFT_BASE: float = 40.0
const SCORE_SOFT_MAX: float = 88.0
const SCORE_LOT_TOO_SMALL: float = 33.0
const SCORE_DENSITY_CAP: float = 30.0


static func _safe_float(value: Variant, default_val: float) -> float:
	if value is bool:
		return 1.0 if bool(value) else 0.0
	if value is int or value is float:
		var f: float = float(value)
		if is_nan(f) or is_inf(f):
			return default_val
		return f
	return default_val


static func _safe_int(value: Variant, default_val: int) -> int:
	return int(round(_safe_float(value, float(default_val))))


static func _round2(v: float) -> float:
	return round(v * 100.0) / 100.0


static func _round1(v: float) -> float:
	return round(v * 10.0) / 10.0


static func _norm_choice(value: Variant, valid: PackedStringArray, default_val: String) -> String:
	if value == null:
		return default_val
	var s: String = str(value).strip_edges().to_lower()
	for item: String in valid:
		if item == s:
			return s
	return default_val


static func _soft_score(deficit_ratio: float, weight: float) -> float:
	var r: float = clampf(deficit_ratio, 0.0, 2.0)
	return _round2(clampf(SCORE_SOFT_BASE + (r * 24.0 * weight), SCORE_SOFT_BASE, SCORE_SOFT_MAX))


static func _make_blocker(
	score: float,
	tie_order: int,
	code: String,
	sentence: String,
	action: String,
	metric_val: float,
	target_val: float,
	gap_val: float
) -> Dictionary:
	return {
		"score": score,
		"tie_order": tie_order,
		"code": code,
		"sentence": sentence,
		"action": action,
		"metric_val": metric_val,
		"target_val": target_val,
		"gap_val": gap_val,
	}


static func _sort_blockers(a: Dictionary, b: Dictionary) -> bool:
	var sa: float = float(a["score"])
	var sb: float = float(b["score"])
	if sa != sb:
		return sa > sb
	var ta: int = int(a["tie_order"])
	var tb: int = int(b["tie_order"])
	if ta != tb:
		return ta < tb
	return str(a["code"]) < str(b["code"])


static func diagnose_why_not_growing(lot: Dictionary) -> Dictionary:
	var valid_zones: PackedStringArray = PackedStringArray(["residential", "commercial", "office", "industrial"])
	var valid_wealths: PackedStringArray = PackedStringArray(["poor", "middle", "rich"])
	var valid_densities: PackedStringArray = PackedStringArray(["low", "medium", "high"])

	var lot_id: String = str(lot.get("lot_id", "unknown_lot"))
	var zone: String = _norm_choice(lot.get("zone", "residential"), valid_zones, "residential")
	var wealth: String = _norm_choice(lot.get("wealth", "middle"), valid_wealths, "middle")
	var density: String = _norm_choice(lot.get("density", "low"), valid_densities, "low")

	var is_under_construction: bool = bool(lot.get("is_under_construction", false))
	var is_abandoned: bool = bool(lot.get("is_abandoned", false))
	var has_road: bool = bool(lot.get("has_road", true))
	var road_connected_to_grid: bool = bool(lot.get("road_connected_to_grid", true))
	var has_power: bool = bool(lot.get("has_power", true))
	var has_water: bool = bool(lot.get("has_water", true))
	var at_zoned_density_cap: bool = bool(lot.get("at_zoned_density_cap", false))
	var lot_tiles: int = clampi(_safe_int(lot.get("lot_tiles", 4), 4), 1, 64)

	var demand: float = clampf(_safe_float(lot.get("demand", 25.0), 25.0), -100.0, 100.0)
	var tax_pct: float = clampf(_safe_float(lot.get("tax_pct", 9.0), 9.0), 0.0, 100.0)
	var traffic_ratio: float = clampf(_safe_float(lot.get("traffic_ratio", 0.5), 0.5), 0.0, 5.0)
	var pollution: float = clampf(_safe_float(lot.get("pollution", 10.0), 10.0), 0.0, 100.0)
	var crime: float = clampf(_safe_float(lot.get("crime", 10.0), 10.0), 0.0, 100.0)
	var education: float = clampf(_safe_float(lot.get("education", 60.0), 60.0), 0.0, 100.0)
	var jobs_access: float = clampf(_safe_float(lot.get("jobs_access", 65.0), 65.0), 0.0, 100.0)
	var customers_access: float = clampf(_safe_float(lot.get("customers_access", 65.0), 65.0), 0.0, 100.0)
	var workers_access: float = clampf(_safe_float(lot.get("workers_access", 65.0), 65.0), 0.0, 100.0)
	var freight_access: float = clampf(_safe_float(lot.get("freight_access", 65.0), 65.0), 0.0, 100.0)
	var fire_cover: float = clampf(_safe_float(lot.get("fire_cover", 65.0), 65.0), 0.0, 100.0)
	var transit_access: float = clampf(_safe_float(lot.get("transit_access", 50.0), 50.0), 0.0, 100.0)
	var land_value: float = clampf(_safe_float(lot.get("land_value", 60.0), 60.0), 0.0, 100.0)
	var park_appeal: float = clampf(_safe_float(lot.get("park_appeal", 50.0), 50.0), 0.0, 100.0)

	if is_under_construction:
		return {
			"lot_id": lot_id,
			"growing": true,
			"reason_code": "under_construction",
			"reason_sentence": "This lot is already under construction and does not need intervention.",
			"player_action": "Let construction finish before making changes nearby.",
			"severity_score": 0.0,
			"growth_readiness_pct": 100.0,
			"metric_value": 100.0,
			"target_threshold": 100.0,
			"gap_to_target": 0.0,
			"runner_up_code": "none",
			"secondary_hint": "",
		}

	var blockers: Array[Dictionary] = []

	if not has_road:
		blockers.append(_make_blocker(
			SCORE_NO_ROAD, 1, "no_road",
			"This lot cannot grow because it has no road next to it.",
			"Build a road touching this zone so power, water, and traffic can reach it.",
			0.0, 1.0, 1.0
		))
	else:
		if (not has_power or not has_water) and not road_connected_to_grid:
			blockers.append(_make_blocker(
				SCORE_UTILITY_DISCONNECTED, 2, "utility_disconnected",
				"This lot cannot grow because its street is cut off from the main powered and watered road network.",
				"Connect this isolated street to a main road that carries power and water.",
				0.0, 1.0, 1.0
			))
		else:
			if not has_power:
				blockers.append(_make_blocker(
					SCORE_NO_POWER, 3, "no_power",
					"This lot cannot grow because your city does not have enough power reaching this street.",
					"Add or upgrade a power plant so your road network has enough electricity.",
					0.0, 1.0, 1.0
				))
			if not has_water:
				blockers.append(_make_blocker(
					SCORE_NO_WATER, 4, "no_water",
					"This lot cannot grow because your city does not have enough water reaching this street.",
					"Add or upgrade a water pump or tower so your road network carries enough water.",
					0.0, 1.0, 1.0
				))

	if demand < DEMAND_MIN_GROWTH:
		var gap_d: float = _round2(DEMAND_MIN_GROWTH - demand)
		blockers.append(_make_blocker(
			_soft_score(gap_d / 40.0, 1.15), 10, "low_demand",
			"This zone is not growing because city demand for this zone type is too low.",
			"Lower taxes slightly or balance jobs and homes so more people and businesses want to move in.",
			_round2(demand), DEMAND_MIN_GROWTH, gap_d
		))

	var tax_limit: float = RICH_HIGH_TAX_THRESHOLD if wealth == "rich" else HIGH_TAX_THRESHOLD
	if tax_pct > tax_limit:
		var gap_t: float = _round2(tax_pct - tax_limit)
		blockers.append(_make_blocker(
			_soft_score(gap_t / 8.0, 1.10), 11, "high_taxes",
			"This lot is not growing because taxes are too high for this group.",
			"Cut the tax rate for this zone below %.1f%% in the budget panel." % tax_limit,
			_round2(tax_pct), tax_limit, gap_t
		))

	if zone == "residential" and jobs_access < JOBS_MIN_RES:
		var gap_j: float = _round2(JOBS_MIN_RES - jobs_access)
		blockers.append(_make_blocker(
			_soft_score(gap_j / JOBS_MIN_RES, 1.08), 12, "no_jobs",
			"Homes here are not growing because too few jobs are reachable from this street.",
			"Zone more shops, offices, or industry nearby, or place a bus or train stop.",
			_round2(jobs_access), JOBS_MIN_RES, gap_j
		))

	if zone == "commercial" and customers_access < CUSTOMERS_MIN_COM:
		var gap_c: float = _round2(CUSTOMERS_MIN_COM - customers_access)
		blockers.append(_make_blocker(
			_soft_score(gap_c / CUSTOMERS_MIN_COM, 1.08), 13, "few_customers",
			"Shops here are not growing because too few customers live or pass nearby.",
			"Zone more homes nearby or place a bus or tram stop on this street to bring shoppers in.",
			_round2(customers_access), CUSTOMERS_MIN_COM, gap_c
		))

	if (zone == "office" or zone == "industrial") and workers_access < WORKERS_MIN_EMP:
		var gap_w: float = _round2(WORKERS_MIN_EMP - workers_access)
		var label: String = "Offices" if zone == "office" else "Industry"
		blockers.append(_make_blocker(
			_soft_score(gap_w / WORKERS_MIN_EMP, 1.05), 14, "few_workers",
			"%s here are not growing because too few workers can reach this area." % label,
			"Zone more homes within commute range or add a bus or rail stop nearby.",
			_round2(workers_access), WORKERS_MIN_EMP, gap_w
		))

	if zone == "industrial" and freight_access < FREIGHT_MIN_IND:
		var gap_f: float = _round2(FREIGHT_MIN_IND - freight_access)
		blockers.append(_make_blocker(
			_soft_score(gap_f / FREIGHT_MIN_IND, 1.06), 15, "poor_freight",
			"Industry here is not growing because trucks and trains cannot move goods out easily.",
			"Connect this district to a border highway or place a freight rail station nearby.",
			_round2(freight_access), FREIGHT_MIN_IND, gap_f
		))

	var jam_limit: float = JAM_BLOCK_HIGH_DENSITY if density == "high" else JAM_BLOCK_THRESHOLD
	if traffic_ratio > jam_limit:
		var gap_jam: float = _round2(traffic_ratio - jam_limit)
		blockers.append(_make_blocker(
			_soft_score(gap_jam / 0.65, 1.04), 16, "heavy_traffic",
			"This lot is not growing because heavy traffic jams are choking its street.",
			"Widen the jammed road, add a parallel route, or place a bus or tram stop nearby.",
			_round2(traffic_ratio), jam_limit, gap_jam
		))

	if zone == "residential":
		var pol_limit: float = POLLUTION_RICH_THRESHOLD if wealth == "rich" else POLLUTION_RES_THRESHOLD
		if pollution > pol_limit:
			var gap_pr: float = _round2(pollution - pol_limit)
			blockers.append(_make_blocker(
				_soft_score(gap_pr / 35.0, 1.05), 17, "high_pollution",
				"Homes here are not growing because air or noise pollution is too high.",
				"Move heavy industry farther away, plant park buffers, or reduce truck traffic on this street.",
				_round2(pollution), pol_limit, gap_pr
			))
	elif (zone == "commercial" or zone == "office") and pollution > POLLUTION_COM_THRESHOLD:
		var gap_pc: float = _round2(pollution - POLLUTION_COM_THRESHOLD)
		blockers.append(_make_blocker(
			_soft_score(gap_pc / 35.0, 0.95), 18, "high_pollution",
			"Businesses here are not growing because pollution makes the area unattractive.",
			"Buffer this block with trees or parks and shift heavy industry downwind.",
			_round2(pollution), POLLUTION_COM_THRESHOLD, gap_pc
		))

	var crime_limit: float = RICH_CRIME_THRESHOLD if wealth == "rich" else CRIME_BLOCK_THRESHOLD
	if crime > crime_limit:
		var gap_cr: float = _round2(crime - crime_limit)
		blockers.append(_make_blocker(
			_soft_score(gap_cr / 35.0, 1.06), 19, "high_crime",
			"This lot is not growing because crime in the district is too high.",
			"Build or upgrade a police station nearby and improve jobs and schools over time.",
			_round2(crime), crime_limit, gap_cr
		))

	if zone == "office" and education < SCHOOL_MIN_OFFICE:
		var gap_eo: float = _round2(SCHOOL_MIN_OFFICE - education)
		blockers.append(_make_blocker(
			_soft_score(gap_eo / SCHOOL_MIN_OFFICE, 1.04), 20, "low_education",
			"Offices here are not growing because the city lacks enough educated workers.",
			"Build or upgrade schools and colleges to raise city education over time.",
			_round2(education), SCHOOL_MIN_OFFICE, gap_eo
		))
	elif zone == "residential" and (wealth == "middle" or wealth == "rich") and education < SCHOOL_MIN_MIDDLE_RICH:
		var gap_er: float = _round2(SCHOOL_MIN_MIDDLE_RICH - education)
		blockers.append(_make_blocker(
			_soft_score(gap_er / SCHOOL_MIN_MIDDLE_RICH, 0.98), 21, "low_education",
			"Homes here are not growing because nearby school quality is too low for these families.",
			"Build or upgrade a school within reach of this neighborhood.",
			_round2(education), SCHOOL_MIN_MIDDLE_RICH, gap_er
		))

	if zone == "residential" and wealth == "rich":
		if land_value < LAND_VALUE_MIN_RICH:
			var gap_lv: float = _round2(LAND_VALUE_MIN_RICH - land_value)
			blockers.append(_make_blocker(
				_soft_score(gap_lv / LAND_VALUE_MIN_RICH, 0.95), 22, "low_land_value",
				"Wealthy homes are not growing here because land value is too low.",
				"Add parks, waterfront views, and good schools to raise neighborhood land value.",
				_round2(land_value), LAND_VALUE_MIN_RICH, gap_lv
			))
		if park_appeal < PARK_MIN_RICH:
			var gap_pk: float = _round2(PARK_MIN_RICH - park_appeal)
			blockers.append(_make_blocker(
				_soft_score(gap_pk / PARK_MIN_RICH, 0.90), 23, "low_park_appeal",
				"Wealthy homes are not growing here because the area lacks parks and greenery.",
				"Place a park or tree-lined plaza within a few blocks of this lot.",
				_round2(park_appeal), PARK_MIN_RICH, gap_pk
			))

	if density == "high":
		if fire_cover < FIRE_MIN_HIGH_DENSITY:
			var gap_fi: float = _round2(FIRE_MIN_HIGH_DENSITY - fire_cover)
			blockers.append(_make_blocker(
				_soft_score(gap_fi / FIRE_MIN_HIGH_DENSITY, 0.96), 24, "low_fire_cover",
				"Tall buildings are not growing here because fire station coverage is too weak.",
				"Build or upgrade a fire station within quick driving distance of this block.",
				_round2(fire_cover), FIRE_MIN_HIGH_DENSITY, gap_fi
			))
		if (zone == "residential" or zone == "commercial" or zone == "office") and transit_access < TRANSIT_MIN_HIGH_DENSITY:
			var gap_tr: float = _round2(TRANSIT_MIN_HIGH_DENSITY - transit_access)
			blockers.append(_make_blocker(
				_soft_score(gap_tr / TRANSIT_MIN_HIGH_DENSITY, 0.92), 25, "low_transit_access",
				"High-density buildings are not growing here because public transport access is too weak.",
				"Place a bus stop, tram stop, or rail station near this high-density block.",
				_round2(transit_access), TRANSIT_MIN_HIGH_DENSITY, gap_tr
			))
		if lot_tiles < MIN_TILES_HIGH_DENSITY:
			var gap_sz: float = float(MIN_TILES_HIGH_DENSITY - lot_tiles)
			blockers.append(_make_blocker(
				SCORE_LOT_TOO_SMALL, 26, "lot_too_small",
				"A tall building cannot grow here because this zoned parcel is too small.",
				"Zone at least %d contiguous tiles together so larger buildings have room to form." % MIN_TILES_HIGH_DENSITY,
				float(lot_tiles), float(MIN_TILES_HIGH_DENSITY), gap_sz
			))

	if is_abandoned:
		var ab_sentence: String = "This building is abandoned and needs time or bulldozing before new growth starts."
		var ab_action: String = "Keep services funded and wait for recovery, or bulldoze the ruin to clear the lot."
		if blockers.size() > 0:
			ab_sentence = "This building is abandoned and will not recover until its worst local problem is fixed."
			ab_action = "Fix the main local problem shown in the district, or bulldoze the empty ruin."
		blockers.append(_make_blocker(SCORE_ABANDONED, 5, "abandoned_decay", ab_sentence, ab_action, 0.0, 1.0, 1.0))

	if at_zoned_density_cap and density != "high":
		blockers.append(_make_blocker(
			SCORE_DENSITY_CAP, 30, "zoned_density_cap",
			"This building is already as big as its current low or medium zone allows.",
			"Paint a higher-density zone over this lot if you want taller buildings to grow here.",
			1.0, 2.0, 1.0
		))

	if blockers.size() == 0:
		return {
			"lot_id": lot_id,
			"growing": true,
			"reason_code": "growing_normally",
			"reason_sentence": "This lot has everything it needs and is ready to grow on its own.",
			"player_action": "No action needed; let the simulation run.",
			"severity_score": 0.0,
			"growth_readiness_pct": 100.0,
			"metric_value": 100.0,
			"target_threshold": 100.0,
			"gap_to_target": 0.0,
			"runner_up_code": "none",
			"secondary_hint": "",
		}

	blockers.sort_custom(_sort_blockers)
	var top: Dictionary = blockers[0]
	var runner_up_code: String = str(blockers[1]["code"]) if blockers.size() > 1 else "none"
	var secondary_hint: String = str(blockers[1]["sentence"]) if blockers.size() > 1 else ""

	var top_score: float = float(top["score"])
	var readiness: float = 0.0 if top_score >= SCORE_NO_WATER else _round1(clampf(100.0 - top_score, 0.0, 95.0))

	return {
		"lot_id": lot_id,
		"growing": false,
		"reason_code": str(top["code"]),
		"reason_sentence": str(top["sentence"]),
		"player_action": str(top["action"]),
		"severity_score": top_score,
		"growth_readiness_pct": readiness,
		"metric_value": float(top["metric_val"]),
		"target_threshold": float(top["target_val"]),
		"gap_to_target": float(top["gap_val"]),
		"runner_up_code": runner_up_code,
		"secondary_hint": secondary_hint,
	}


static func summarize_district_blockers(lots: Array[Dictionary]) -> Dictionary:
	var counts: Dictionary = {}
	var growing_count: int = 0
	var stalled_count: int = 0
	var readiness_sum: float = 0.0

	for lot: Dictionary in lots:
		var res: Dictionary = diagnose_why_not_growing(lot)
		readiness_sum += float(res["growth_readiness_pct"])
		if bool(res["growing"]):
			growing_count += 1
		else:
			stalled_count += 1
			var code: String = str(res["reason_code"])
			counts[code] = int(counts.get(code, 0)) + 1

	var top_blocker: String = "none"
	var best_count: int = -1
	for code_key: String in counts.keys():
		var c: int = int(counts[code_key])
		if c > best_count or (c == best_count and code_key < top_blocker):
			best_count = c
			top_blocker = code_key

	var total: int = lots.size()
	var avg_readiness: float = _round1(readiness_sum / float(total)) if total > 0 else 100.0
	return {
		"total_lots": total,
		"growing_lots": growing_count,
		"stalled_lots": stalled_count,
		"avg_readiness_pct": avg_readiness,
		"top_blocker": top_blocker,
		"blocker_counts": counts,
	}


static func lot_workers_access(world: SimWorld, lot: Dictionary) -> float:
	var bid: int = int(lot.get("building_id", -1))
	if bid >= 0 and world.buildings.has(bid):
		var b: Dictionary = world.buildings[bid] as Dictionary
		if int(b.get("jobs", 0)) > 0:
			return float(b.get("worker_ratio", 1.0)) * 100.0
	var z_type: int = int(lot.get("zone_type", Zones.Type.NONE))
	var cat: int = Zones.category_of(z_type)
	if cat == Zones.Category.COMMERCIAL or cat == Zones.Category.INDUSTRIAL:
		var rt: Vector2i = world.road_graph.nearest_road_tile(lot.get("origin", Vector2i(-1, -1)) as Vector2i)
		if rt.x < 0 or world.traffic.total_jobs == 0:
			return 0.0
		return maxf(0.0, 100.0 - world.traffic.worker_shortage_pct)
	return 100.0

