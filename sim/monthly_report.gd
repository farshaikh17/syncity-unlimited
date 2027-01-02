# Housing, Fires, Goals, and WideWorld field name was verified against branch claude/final.
class_name MonthlyReport
extends RefCounted
## Builds a structured monthly city report from SimWorld + CityHistory:
## 1) what changed in the city since the previous month,
## 2) why it changed, and
## 3) what the player can do about it, as screen-ready data.

const MAX_REASONS: int = 6
const MAX_ACTIONS: int = 4

## Ordered metrics shown in the monthly delta table:
## [stat_key, good_direction] where good_direction is "up", "down", or "neutral".
const REPORT_METRICS: Array = [
	["population", "up"],
	["funds", "up"],
	["net", "up"],
	["jobs", "up"],
	["rating", "up"],
	["happiness", "up"],
	["unemployment", "down"],
	["traffic", "down"],
	["crime", "down"],
	["air", "down"],
	["abandoned", "down"],
	["buildings", "up"],
]


static func _last_two(history: CityHistory, stat: String) -> Array[float]:
	var arr: PackedFloat32Array = history.get_last(stat, 2)
	if arr.is_empty():
		return [0.0, 0.0]
	if arr.size() == 1:
		return [float(arr[0]), float(arr[0])]
	return [float(arr[0]), float(arr[1])]


static func _round1(v: float) -> float:
	return roundf(v * 10.0) / 10.0


static func _sentiment(delta: float, good_dir: String) -> String:
	if absf(delta) < 0.05:
		return "neutral"
	if good_dir == "up":
		return "good" if delta > 0.0 else "bad"
	if good_dir == "down":
		return "good" if delta < 0.0 else "bad"
	return "neutral"


static func _direction(delta: float) -> String:
	if delta > 0.05:
		return "up"
	if delta < -0.05:
		return "down"
	return "flat"


static func _sort_by_priority(a: Dictionary, b: Dictionary) -> bool:
	var pa: int = int(a.get("priority", 0))
	var pb: int = int(b.get("priority", 0))
	if pa != pb:
		return pa > pb
	return str(a.get("id", "")) < str(b.get("id", ""))


## Build a complete monthly report dictionary right after CityHistory.record(world)
## has appended the current month's values to history.series.
static func build(world: SimWorld, history: CityHistory) -> Dictionary:
	var month: int = world.month_count
	var year: int = 1 + int(month / 12)
	var month_in_year: int = 1 + (month % 12)
	var has_prev: bool = history.size() >= 2

	# 1. What changed (metric deltas from real CityHistory series).
	var changes: Array[Dictionary] = []
	var delta_map: Dictionary = {}
	var curr_map: Dictionary = {}
	for entry_v: Variant in REPORT_METRICS:
		var entry: Array = entry_v as Array
		var key: String = str(entry[0])
		var good_dir: String = str(entry[1])
		var pair: Array[float] = _last_two(history, key)
		var prev_val: float = pair[0]
		var curr_val: float = pair[1]
		var delta: float = _round1(curr_val - prev_val) if has_prev else 0.0
		delta_map[key] = delta
		curr_map[key] = curr_val
		var meta: Array = CityHistory.STATS.get(key, [key, "City"]) as Array
		changes.append({
			"key": key,
			"label": str(meta[0]),
			"group": str(meta[1]),
			"previous": _round1(prev_val),
			"current": _round1(curr_val),
			"delta": delta,
			"direction": _direction(delta),
			"sentiment": _sentiment(delta, good_dir),
		})

	# 2. Budget breakdown from verified BudgetSystem fields.
	var b: BudgetSystem = world.budget
	var runway_months: float = 999.0
	if b.last_net < 0:
		runway_months = _round1(maxf(0.0, float(world.funds) / float(maxi(1, -b.last_net))))
	var budget_breakdown: Dictionary = {
		"funds": world.funds,
		"net": b.last_net,
		"tax_income": b.last_tax_income,
		"tax_by_cat": b.last_tax_by_cat.duplicate(),
		"road_upkeep": b.last_road_upkeep,
		"utility_upkeep": b.last_utility_upkeep,
		"service_upkeep": b.last_service_upkeep,
		"policy_cost": b.last_policy_cost,
		"heritage_cost": b.last_heritage_cost,
		"loan_cost": b.last_loan_cost,
		"staff_cost": b.last_staff_cost,
		"repair_cost": b.last_repair_cost,
		"deal_net": b.last_deal_net,
		"transit_income": b.last_transit_income,
		"toll_income": b.last_toll_income,
		"farm_income": b.last_farm_income,
		"freight_income": b.last_freight_income,
		"special_income": b.last_special_income,
		"resource_net": b.last_resource_net,
		"project_income": b.last_project_income,
		"lending_income": b.last_lending_income,
		"runway_months": runway_months,
		"months_in_bankruptcy": b.months_in_bankruptcy,
	}

	# 3. Why things changed + 4. What the player can do about it.
	var reasons: Array[Dictionary] = []
	var actions: Array[Dictionary] = []

	var pop_now: int = world.demand_model.pop_total
	var pop_delta: float = float(delta_map.get("population", 0.0))
	var net_delta: float = float(delta_map.get("net", 0.0))
	var unemp_now: float = float(curr_map.get("unemployment", 0.0))
	var traffic_now: float = float(curr_map.get("traffic", 0.0))
	var traffic_delta: float = float(delta_map.get("traffic", 0.0))
	var crime_now: float = float(curr_map.get("crime", 0.0))
	var crime_delta: float = float(delta_map.get("crime", 0.0))
	var air_now: float = float(curr_map.get("air", 0.0))
	var air_delta: float = float(delta_map.get("air", 0.0))
	var abandoned_now: int = int(roundf(float(curr_map.get("abandoned", 0.0))))
	var abandoned_delta: float = float(delta_map.get("abandoned", 0.0))
	var rating_now: float = world.civics.rating
	var rating_delta: float = float(delta_map.get("rating", 0.0))

	# Money / bankruptcy / deficit
	if world.funds <= 0 or b.months_in_bankruptcy > 0:
		reasons.append({
			"id": "cash_crisis",
			"priority": 100,
			"category": "money",
			"severity": "critical",
			"what_changed": "Treasury is critically low ($%d, net %+d/month)." % [world.funds, b.last_net],
			"why": _biggest_expense_reason(b),
			"metric_key": "funds",
		})
		actions.append({
			"id": "fix_cash_crisis",
			"priority": 100,
			"category": "money",
			"title": "Stop the cash drain",
			"detail": "Monthly costs exceed tax and trade income.",
			"action": "Trim non-essential department funding sliders or raise taxes slightly in City Hall.",
			"panel_hint": "budget",
		})
	elif b.last_net < 0:
		var sev: String = "warning" if runway_months <= 12.0 else "info"
		reasons.append({
			"id": "monthly_deficit",
			"priority": 88 if runway_months <= 6.0 else 72,
			"category": "money",
			"severity": sev,
			"what_changed": "Monthly balance was %+d (%.1f months of cash left)." % [b.last_net, runway_months],
			"why": _biggest_expense_reason(b),
			"metric_key": "net",
		})
		actions.append({
			"id": "close_deficit",
			"priority": 86 if runway_months <= 6.0 else 68,
			"category": "money",
			"title": "Balance the monthly budget",
			"detail": "Running costs are higher than monthly income.",
			"action": "Review your largest upkeep department in City Hall or grow tax-paying zones.",
			"panel_hint": "budget",
		})
	elif has_prev and net_delta <= -500.0:
		reasons.append({
			"id": "surplus_shrank",
			"priority": 55,
			"category": "money",
			"severity": "info",
			"what_changed": "Monthly balance fell by %.0f to %+d." % [absf(net_delta), b.last_net],
			"why": _biggest_expense_reason(b),
			"metric_key": "net",
		})

	# Population drop or stall
	if has_prev and pop_delta < -5.0:
		var pop_why: String = "Residents are leaving because local living conditions or jobs slipped."
		if abandoned_now > 0:
			pop_why = "%d buildings are empty; residents moved out where services, jobs, or upkeep fell behind." % abandoned_now
		elif unemp_now >= 15.0:
			pop_why = "Unemployment reached %.1f%%, pushing households to leave." % unemp_now
		elif crime_now >= 35.0:
			pop_why = "Elevated crime (%.0f/100) reduced neighbourhood appeal." % crime_now
		elif air_now >= 45.0:
			pop_why = "High air pollution (%.0f/100) drove residents away from affected blocks." % air_now
		reasons.append({
			"id": "population_drop",
			"priority": 84,
			"category": "people",
			"severity": "warning",
			"what_changed": "Population fell by %d to %d." % [int(roundf(absf(pop_delta))), pop_now],
			"why": pop_why,
			"metric_key": "population",
		})
		actions.append({
			"id": "restore_growth",
			"priority": 82,
			"category": "people",
			"title": "Reverse population decline",
			"detail": pop_why,
			"action": "Check empty buildings, add reachable jobs, and confirm power, water, and services cover every block.",
			"panel_hint": "zones",
		})
	elif has_prev and pop_delta >= 20.0:
		reasons.append({
			"id": "population_growth",
			"priority": 40,
			"category": "people",
			"severity": "good",
			"what_changed": "Population grew by +%d to %d." % [int(roundf(pop_delta)), pop_now],
			"why": "Available homes, reachable jobs, and steady services attracted new residents.",
			"metric_key": "population",
		})

	# Unemployment / jobs mismatch
	if pop_now >= 100 and unemp_now >= 15.0:
		reasons.append({
			"id": "high_unemployment",
			"priority": 76,
			"category": "work",
			"severity": "warning",
			"what_changed": "Unemployment is %.1f%% (%d workers without a reachable job)." % [unemp_now, world.traffic.unemployed_workers],
			"why": "There are more workers than reachable shop, office, or industrial jobs.",
			"metric_key": "unemployment",
		})
		actions.append({
			"id": "add_jobs",
			"priority": 75,
			"category": "work",
			"title": "Create reachable jobs",
			"detail": "%.1f%% of workers are unemployed." % unemp_now,
			"action": "Zone more shops, offices, or industry near homes, or add a bus or rail line to work districts.",
			"panel_hint": "zones",
		})

	# Road load / traffic congestion
	if traffic_now >= 80.0 or (has_prev and traffic_delta >= 15.0 and traffic_now >= 60.0):
		reasons.append({
			"id": "heavy_traffic",
			"priority": 70,
			"category": "traffic",
			"severity": "warning",
			"what_changed": "Road load is %.1f%% (commute %.1f min)." % [traffic_now, world.civics.avg_commute],
			"why": "Commuters and freight are crowding main roads faster than current road capacity.",
			"metric_key": "traffic",
		})
		actions.append({
			"id": "ease_traffic",
			"priority": 70,
			"category": "traffic",
			"title": "Relieve road congestion",
			"detail": "Network road load reached %.1f%%." % traffic_now,
			"action": "Upgrade busy streets to wider roads, add parallel routes, or place bus and rail stops.",
			"panel_hint": "roads",
		})

	# Crime
	if crime_now >= 30.0 or (has_prev and crime_delta >= 8.0):
		reasons.append({
			"id": "rising_crime",
			"priority": 66,
			"category": "safety",
			"severity": "warning",
			"what_changed": "City crime is %.1f/100." % crime_now,
			"why": "Police coverage, jobs, or schools are lagging behind city growth.",
			"metric_key": "crime",
		})
		actions.append({
			"id": "lower_crime",
			"priority": 66,
			"category": "safety",
			"title": "Improve street safety",
			"detail": "Average crime reached %.1f/100." % crime_now,
			"action": "Add police coverage in red areas and keep jobs and schools funded.",
			"panel_hint": "services",
		})

	# Air pollution
	if air_now >= 40.0 or (has_prev and air_delta >= 8.0):
		reasons.append({
			"id": "high_pollution",
			"priority": 62,
			"category": "environment",
			"severity": "warning",
			"what_changed": "Air pollution is %.1f/100." % air_now,
			"why": "Dirty industry, coal power, or heavy road traffic is raising pollution near homes.",
			"metric_key": "air",
		})
		actions.append({
			"id": "clean_air",
			"priority": 62,
			"category": "environment",
			"title": "Reduce air pollution",
			"detail": "Average air pollution is %.1f/100." % air_now,
			"action": "Plant tree buffers and parks, separate heavy industry from homes, or shift to cleaner power.",
			"panel_hint": "services",
		})

	# Abandonment
	if abandoned_now > 0 and (abandoned_delta > 0.0 or abandoned_now >= 3):
		reasons.append({
			"id": "abandoned_buildings",
			"priority": 68,
			"category": "city",
			"severity": "warning",
			"what_changed": "%d buildings are currently empty." % abandoned_now,
			"why": "Buildings empty out when utilities, demand, or local desirability stay too low.",
			"metric_key": "abandoned",
		})
		actions.append({
			"id": "recover_abandoned",
			"priority": 65,
			"category": "city",
			"title": "Revive empty blocks",
			"detail": "%d buildings are abandoned." % abandoned_now,
			"action": "Fix local power, water, crime, or commute problems and clear ruins if needed.",
			"panel_hint": "map_views",
		})

	# Homelessness
	if world.housing.homeless > 0:
		reasons.append({
			"id": "homelessness",
			"priority": 64,
			"category": "people",
			"severity": "warning",
			"what_changed": "%d people are without a home." % world.housing.homeless,
			"why": "Affordable residential capacity is trailing behind the city's population.",
			"metric_key": "population",
		})
		actions.append({
			"id": "add_housing",
			"priority": 64,
			"category": "people",
			"title": "Expand housing",
			"detail": "%d residents need homes." % world.housing.homeless,
			"action": "Zone more residential land with road, power, and water access.",
			"panel_hint": "zones",
		})

	# Rating drop
	if has_prev and rating_delta <= -5.0:
		reasons.append({
			"id": "rating_drop",
			"priority": 60,
			"category": "people",
			"severity": "warning",
			"what_changed": "Mayor popularity fell by %.1f to %.1f." % [absf(rating_delta), rating_now],
			"why": "Citizens react to service gaps, high taxes, pollution, or long commutes.",
			"metric_key": "rating",
		})

	reasons.sort_custom(_sort_by_priority)
	if reasons.size() > MAX_REASONS:
		reasons = reasons.slice(0, MAX_REASONS)

	actions.sort_custom(_sort_by_priority)
	if actions.size() > MAX_ACTIONS:
		actions = actions.slice(0, MAX_ACTIONS)

	# 5. Highlights (positive achievements, goals, milestones, surplus).
	var highlights: Array[Dictionary] = []
	for ach_v: Variant in world.wide.achievements.recent_unlocks:
		var ach: Dictionary = ach_v as Dictionary
		highlights.append({
			"kind": "achievement",
			"title": str(ach.get("name", "")),
			"detail": str(ach.get("text", "")),
			"reward": ach.get("reward", {}),
		})
	if world.goals.last_title != "":
		highlights.append({
			"kind": "goal",
			"title": world.goals.last_title,
			"detail": "City goal reached (+$%d prize)." % world.goals.last_prize,
		})
	for ev: Dictionary in history.events:
		if int(ev.get("month", -1)) == month:
			highlights.append({
				"kind": "milestone",
				"title": str(ev.get("text", "")),
				"detail": "Recorded in the city timeline.",
			})
	if b.last_net >= 1000 and world.funds > 0:
		highlights.append({
			"kind": "budget",
			"title": "Healthy monthly surplus",
			"detail": "City treasury gained +$%d this month." % b.last_net,
		})

	# 6. Mood & headline.
	var mood: String = "steady"
	var headline: String = "A steady month in Year %d, Month %d." % [year, month_in_year]
	if world.funds <= 0 or b.months_in_bankruptcy > 0:
		mood = "critical"
		headline = "Cash crisis: treasury is at $%d (%+d/month)." % [world.funds, b.last_net]
	elif not reasons.is_empty() and str(reasons[0].get("severity", "")) == "warning":
		mood = "warning"
		headline = str(reasons[0].get("what_changed", headline))
	elif has_prev and pop_delta >= 20.0 and b.last_net >= 0:
		mood = "good"
		headline = "Strong month: population grew by +%d with a %+d balance." % [int(roundf(pop_delta)), b.last_net]
	elif not highlights.is_empty():
		mood = "good"
		headline = str(highlights[0].get("title", headline))

	return {
		"month": month,
		"year": year,
		"month_in_year": month_in_year,
		"has_previous_month": has_prev,
		"mood": mood,
		"headline": headline,
		"changes": changes,
		"budget_breakdown": budget_breakdown,
		"reasons": reasons,
		"actions": actions,
		"highlights": highlights,
	}


static func _biggest_expense_reason(b: BudgetSystem) -> String:
	var items: Array = [
		["service upkeep", b.last_service_upkeep],
		["utility upkeep", b.last_utility_upkeep],
		["road upkeep", b.last_road_upkeep],
		["loan payments", b.last_loan_cost],
		["city policies", b.last_policy_cost],
		["adviser staff", b.last_staff_cost],
		["road repairs", b.last_repair_cost],
	]
	var top_name: String = "running costs"
	var top_val: int = 0
	for pair_v: Variant in items:
		var pair: Array = pair_v as Array
		var v: int = int(pair[1])
		if v > top_val:
			top_val = v
			top_name = str(pair[0])
	if top_val > 0:
		return "Largest expense was %s ($%d) against $%d in tax income." % [top_name, top_val, b.last_tax_income]
	return "Tax income was $%d against monthly city running costs." % b.last_tax_income
