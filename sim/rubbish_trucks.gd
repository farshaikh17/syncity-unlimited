# I11. RubbishTrucks — Syncity Unlimited (Worker I)
# GDScript not run in Godot.
# Plain deterministic logic: extends RefCounted, no scenes, nodes, or files.

class_name RubbishTrucks
extends RefCounted

const DAYS_PER_MONTH: int = 30
const MAX_TONS_CAP: float = 1000000.0
const MAX_TRUCKS_CAP: int = 50000

const RES_KG_PER_DAY: float = 0.85
const SHOP_KG_PER_JOB_DAY: float = 0.65
const IND_KG_PER_JOB_DAY: float = 1.40

const TRUCK_CAPACITY_TONS: float = 8.0
const TRUCK_TRIPS_PER_DAY: int = 3
const TRUCK_COST_PER_MONTH: float = 850.0
const TRUCK_FUEL_PER_KM: float = 0.45
const BIN_OVERFLOW_WARN_PCT: float = 85.0
const BIN_OVERFLOW_PENALTY_PCT: float = 100.0

const MAX_RECYCLING_SHARE: float = 0.42
const MAX_COMPOST_SHARE: float = 0.30
const MAX_WTE_SHARE: float = 0.70

const FACILITY_SPECS: Dictionary = {
	"landfill": {
		"capex_per_tpd": 180.0,
		"opex_per_ton": 18.0,
		"revenue_per_ton": 0.0,
		"power_mwh_per_ton": 0.0,
		"pollution_per_ton": 1.00,
		"land_tiles_per_100tpd": 6.0,
	},
	"recycling": {
		"capex_per_tpd": 420.0,
		"opex_per_ton": 38.0,
		"revenue_per_ton": 44.0,
		"power_mwh_per_ton": 0.0,
		"pollution_per_ton": 0.18,
		"land_tiles_per_100tpd": 3.0,
	},
	"wte_burn": {
		"capex_per_tpd": 680.0,
		"opex_per_ton": 52.0,
		"revenue_per_ton": 62.0,
		"power_mwh_per_ton": 0.65,
		"pollution_per_ton": 0.55,
		"land_tiles_per_100tpd": 2.5,
	},
	"compost": {
		"capex_per_tpd": 290.0,
		"opex_per_ton": 24.0,
		"revenue_per_ton": 26.0,
		"power_mwh_per_ton": 0.0,
		"pollution_per_ton": 0.12,
		"land_tiles_per_100tpd": 3.5,
	},
}


static func _clamp_f(val: float, lo: float, hi: float) -> float:
	if val < lo:
		return lo
	if val > hi:
		return hi
	return val


static func _clamp_i(val: int, lo: int, hi: int) -> int:
	if val < lo:
		return lo
	if val > hi:
		return hi
	return val


static func daily_waste_tons(
	residents: int,
	shop_jobs: int = 0,
	industry_jobs: int = 0
) -> float:
	var res: int = maxi(0, residents)
	var sh: int = maxi(0, shop_jobs)
	var ind: int = maxi(0, industry_jobs)
	var kg: float = float(res) * RES_KG_PER_DAY + float(sh) * SHOP_KG_PER_JOB_DAY + float(ind) * IND_KG_PER_JOB_DAY
	return snappedf(_clamp_f(kg / 1000.0, 0.0, MAX_TONS_CAP), 0.001)


static func compare_choices(daily_tons: float) -> Dictionary:
	var tons_day: float = _clamp_f(daily_tons, 0.0, MAX_TONS_CAP)
	var tons_month: float = tons_day * float(DAYS_PER_MONTH)
	var results: Dictionary = {}

	var modes: Array[String] = ["landfill", "recycling", "wte_burn", "compost"]
	for mode: String in modes:
		var spec: Dictionary = FACILITY_SPECS[mode]
		var fixed_cost: float = tons_day * float(spec["capex_per_tpd"])
		var opex: float = tons_month * float(spec["opex_per_ton"])
		var revenue: float = tons_month * float(spec["revenue_per_ton"])
		var net_cost: float = fixed_cost + opex - revenue
		var power_mwh: float = tons_month * float(spec["power_mwh_per_ton"])
		var pollution: float = tons_month * float(spec["pollution_per_ton"])
		var tiles: float = (tons_day / 100.0) * float(spec["land_tiles_per_100tpd"])

		results[mode] = {
			"daily_tons": snappedf(tons_day, 0.01),
			"monthly_tons": snappedf(tons_month, 0.01),
			"monthly_fixed_cost": snappedf(fixed_cost, 0.01),
			"monthly_opex": snappedf(opex, 0.01),
			"monthly_revenue": snappedf(revenue, 0.01),
			"net_monthly_cost": snappedf(net_cost, 0.01),
			"cost_per_ton_net": snappedf(net_cost / tons_month, 0.01) if tons_month > 0.0 else 0.0,
			"power_mwh_month": snappedf(power_mwh, 0.01),
			"pollution_units": snappedf(pollution, 0.01),
			"land_tiles_needed": snappedf(tiles, 0.01),
		}

	return {
		"daily_tons": snappedf(tons_day, 0.01),
		"monthly_tons": snappedf(tons_month, 0.01),
		"choices": results,
	}


static func simulate_city(
	districts: Array,
	truck_count: int,
	recycling_tpd: float = 0.0,
	compost_tpd: float = 0.0,
	wte_tpd: float = 0.0,
	landfill_tpd: float = 0.0
) -> Dictionary:
	var trucks_avail: int = _clamp_i(truck_count, 0, MAX_TRUCKS_CAP)
	var cap_rec: float = _clamp_f(recycling_tpd, 0.0, MAX_TONS_CAP)
	var cap_cmp: float = _clamp_f(compost_tpd, 0.0, MAX_TONS_CAP)
	var cap_wte: float = _clamp_f(wte_tpd, 0.0, MAX_TONS_CAP)
	var cap_lf: float = _clamp_f(landfill_tpd, 0.0, MAX_TONS_CAP)

	if districts.is_empty():
		return {
			"districts": [],
			"total_generated_tpd": 0.0,
			"total_collected_tpd": 0.0,
			"total_uncollected_tpd": 0.0,
			"trucks_assigned": 0,
			"trucks_needed": 0,
			"total_truck_trips_day": 0,
			"total_truck_km_day": 0.0,
			"disposal_split_tpd": {"recycling": 0.0, "compost": 0.0, "wte_burn": 0.0, "landfill": 0.0, "dumped": 0.0},
			"power_mwh_month": 0.0,
			"pollution_units_month": 0.0,
			"monthly_cost_breakdown": {
				"trucks_fixed": 0.0,
				"truck_fuel": 0.0,
				"facilities_fixed": 0.0,
				"facilities_opex": 0.0,
				"facilities_revenue": 0.0,
				"net_total": 0.0,
			},
		}

	var total_truck_cap_tpd: float = float(trucks_avail * TRUCK_TRIPS_PER_DAY) * TRUCK_CAPACITY_TONS
	var total_gen: float = 0.0
	var district_rows: Array = []

	for idx: int in range(districts.size()):
		var raw: Dictionary = districts[idx]
		var d_id: String = str(raw.get("id", "d_" + str(idx)))
		var name_str: String = str(raw.get("name", d_id))
		var res: int = maxi(0, int(raw.get("residents", 0)))
		var sh: int = maxi(0, int(raw.get("shop_jobs", 0)))
		var ind: int = maxi(0, int(raw.get("industry_jobs", 0)))
		var dist_km: float = _clamp_f(float(raw.get("haul_distance_km", 4.0)), 0.1, 100.0)
		var gen_tpd: float = daily_waste_tons(res, sh, ind)
		var default_bin: float = maxf(1.0, gen_tpd * 1.2)
		var bin_cap_tons: float = maxf(0.1, float(raw.get("bin_capacity_tons", default_bin)))
		var road_id: String = str(raw.get("road_id", "road_" + str(idx)))

		total_gen += gen_tpd
		district_rows.append({
			"id": d_id,
			"name": name_str,
			"road_id": road_id,
			"haul_distance_km": dist_km,
			"bin_capacity_tons": snappedf(bin_cap_tons, 0.01),
			"generated_tpd": gen_tpd,
		})

	var collect_ratio: float = minf(1.0, total_truck_cap_tpd / total_gen) if total_gen > 0.0 else 1.0
	var total_collected: float = 0.0
	var total_uncollected: float = 0.0
	var total_trips_day: int = 0
	var total_km_day: float = 0.0
	var out_districts: Array = []

	for row: Dictionary in district_rows:
		var gen: float = float(row["generated_tpd"])
		var collected: float = gen * collect_ratio
		var uncollected: float = maxf(0.0, gen - collected)
		var trips: int = int(ceil(collected / TRUCK_CAPACITY_TONS)) if collected > 0.0 else 0
		var km_day: float = float(trips) * float(row["haul_distance_km"]) * 2.0
		var bin_cap: float = float(row["bin_capacity_tons"])
		var bin_fill_pct: float = (gen / bin_cap) * 100.0
		if uncollected > 0.01:
			bin_fill_pct = minf(200.0, bin_fill_pct + (uncollected / bin_cap) * 100.0)
		var overflowing: bool = bin_fill_pct >= BIN_OVERFLOW_PENALTY_PCT or uncollected > 0.05
		var bin_status: String = "ok"
		if overflowing:
			bin_status = "overflowing"
		elif bin_fill_pct >= BIN_OVERFLOW_WARN_PCT:
			bin_status = "nearly_full"

		total_collected += collected
		total_uncollected += uncollected
		total_trips_day += trips
		total_km_day += km_day

		out_districts.append({
			"id": row["id"],
			"name": row["name"],
			"road_id": row["road_id"],
			"generated_tpd": snappedf(gen, 0.01),
			"collected_tpd": snappedf(collected, 0.01),
			"uncollected_tpd": snappedf(uncollected, 0.01),
			"truck_trips_day": trips,
			"truck_km_day": snappedf(km_day, 0.01),
			"bin_fill_pct": snappedf(bin_fill_pct, 0.1),
			"bin_status": bin_status,
		})

	var rem: float = total_collected
	var use_rec: float = minf(rem, minf(cap_rec, total_collected * MAX_RECYCLING_SHARE))
	rem -= use_rec

	var use_cmp: float = minf(rem, minf(cap_cmp, total_collected * MAX_COMPOST_SHARE))
	rem -= use_cmp

	var use_wte: float = minf(rem, minf(cap_wte, total_collected * MAX_WTE_SHARE))
	rem -= use_wte

	var use_lf: float = minf(rem, cap_lf)
	rem -= use_lf

	var dumped: float = maxf(0.0, rem)

	var trucks_needed: int = int(ceil(total_gen / (float(TRUCK_TRIPS_PER_DAY) * TRUCK_CAPACITY_TONS))) if total_gen > 0.0 else 0
	var truck_fixed_cost: float = float(trucks_avail) * TRUCK_COST_PER_MONTH
	var truck_fuel_cost: float = total_km_day * float(DAYS_PER_MONTH) * TRUCK_FUEL_PER_KM

	var fac_fixed: float = (
		cap_rec * float(FACILITY_SPECS["recycling"]["capex_per_tpd"])
		+ cap_cmp * float(FACILITY_SPECS["compost"]["capex_per_tpd"])
		+ cap_wte * float(FACILITY_SPECS["wte_burn"]["capex_per_tpd"])
		+ cap_lf * float(FACILITY_SPECS["landfill"]["capex_per_tpd"])
	)
	var fac_opex: float = float(DAYS_PER_MONTH) * (
		use_rec * float(FACILITY_SPECS["recycling"]["opex_per_ton"])
		+ use_cmp * float(FACILITY_SPECS["compost"]["opex_per_ton"])
		+ use_wte * float(FACILITY_SPECS["wte_burn"]["opex_per_ton"])
		+ use_lf * float(FACILITY_SPECS["landfill"]["opex_per_ton"])
	)
	var fac_rev: float = float(DAYS_PER_MONTH) * (
		use_rec * float(FACILITY_SPECS["recycling"]["revenue_per_ton"])
		+ use_cmp * float(FACILITY_SPECS["compost"]["revenue_per_ton"])
		+ use_wte * float(FACILITY_SPECS["wte_burn"]["revenue_per_ton"])
		+ use_lf * float(FACILITY_SPECS["landfill"]["revenue_per_ton"])
	)
	var power_mwh: float = float(DAYS_PER_MONTH) * use_wte * float(FACILITY_SPECS["wte_burn"]["power_mwh_per_ton"])
	var pollution: float = float(DAYS_PER_MONTH) * (
		use_rec * float(FACILITY_SPECS["recycling"]["pollution_per_ton"])
		+ use_cmp * float(FACILITY_SPECS["compost"]["pollution_per_ton"])
		+ use_wte * float(FACILITY_SPECS["wte_burn"]["pollution_per_ton"])
		+ use_lf * float(FACILITY_SPECS["landfill"]["pollution_per_ton"])
		+ dumped * 1.80
		+ total_uncollected * 2.10
	)
	var net_total: float = truck_fixed_cost + truck_fuel_cost + fac_fixed + fac_opex - fac_rev

	return {
		"districts": out_districts,
		"total_generated_tpd": snappedf(total_gen, 0.01),
		"total_collected_tpd": snappedf(total_collected, 0.01),
		"total_uncollected_tpd": snappedf(total_uncollected, 0.01),
		"trucks_assigned": trucks_avail,
		"trucks_needed": trucks_needed,
		"total_truck_trips_day": total_trips_day,
		"total_truck_km_day": snappedf(total_km_day, 0.01),
		"disposal_split_tpd": {
			"recycling": snappedf(use_rec, 0.01),
			"compost": snappedf(use_cmp, 0.01),
			"wte_burn": snappedf(use_wte, 0.01),
			"landfill": snappedf(use_lf, 0.01),
			"dumped": snappedf(dumped, 0.01),
		},
		"power_mwh_month": snappedf(power_mwh, 0.01),
		"pollution_units_month": snappedf(pollution, 0.01),
		"monthly_cost_breakdown": {
			"trucks_fixed": snappedf(truck_fixed_cost, 0.01),
			"truck_fuel": snappedf(truck_fuel_cost, 0.01),
			"facilities_fixed": snappedf(fac_fixed, 0.01),
			"facilities_opex": snappedf(fac_opex, 0.01),
			"facilities_revenue": snappedf(fac_rev, 0.01),
			"net_total": snappedf(net_total, 0.01),
		},
	}
