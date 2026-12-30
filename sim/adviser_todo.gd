# I14. AdviserTodo — Syncity Unlimited (Worker I)
# GDScript not run in Godot.
# Plain deterministic logic: extends RefCounted, no scenes, nodes, or files.

class_name AdviserTodo
extends RefCounted

const MAX_MESSAGES: int = 3

const PRIO_BANKRUPT: int = 100
const PRIO_CASH_3M: int = 95
const PRIO_FIRE_ACTIVE: int = 92
const PRIO_CASH_6M: int = 85
const PRIO_UNCOLLECTED_WASTE: int = 78
const PRIO_POWER_WATER_GAP: int = 75
const PRIO_CASH_12M: int = 70
const PRIO_CRIME_HIGH: int = 66
const PRIO_TRAFFIC_JAM: int = 60
const PRIO_SCHOOL_LOW: int = 54
const PRIO_TRADE_LOSS: int = 50
const PRIO_POLLUTION_HIGH: int = 46
const PRIO_NO_JOBS: int = 44

const PRAISE_HAPPINESS_MIN: float = 80.0
const PRAISE_CRIME_MAX: float = 15.0
const PRAISE_SURPLUS_MIN: float = 10000.0
const PRAISE_SCHOOL_MIN: float = 80.0
const PRAISE_TRAFFIC_HEALTHY_MAX: float = 0.65


static func _clamp_f(val: float, lo: float, hi: float) -> float:
	if val < lo:
		return lo
	if val > hi:
		return hi
	return val


static func _fmt_int(val: float) -> String:
	var n: int = int(round(absf(val)))
	var s: String = str(n)
	var out: String = ""
	var count: int = 0
	for i: int in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "," + out
		out = s[i] + out
		count += 1
	if val < -0.5:
		return "-" + out
	return out


static func pick_monthly_messages(city_state: Dictionary, closed_ids: Array = []) -> Dictionary:
	var closed_set: Dictionary = {}
	for cid: Variant in closed_ids:
		closed_set[str(cid)] = true
	var candidates: Array = []

	var cash: float = float(city_state.get("cash", 0.0))
	var net_monthly: float = float(city_state.get("net_monthly", 0.0))
	var runway_months: float = maxf(0.0, float(city_state.get("runway_months", 999.0)))

	var active_fires: int = maxi(0, int(city_state.get("active_fires", 0)))
	var uncollected_waste_tpd: float = maxf(0.0, float(city_state.get("uncollected_waste_tpd", 0.0)))
	var power_water_shortage_pct: float = _clamp_f(float(city_state.get("power_water_shortage_pct", 0.0)), 0.0, 100.0)
	var crime_rate: float = _clamp_f(float(city_state.get("crime_rate", 0.0)), 0.0, 100.0)
	var police_cover: float = _clamp_f(float(city_state.get("police_cover", 0.0)), 0.0, 100.0)
	var max_congestion: float = maxf(0.0, float(city_state.get("max_congestion", 0.0)))
	var worst_road: String = str(city_state.get("worst_road", "main arterial"))
	var school_coverage: float = _clamp_f(float(city_state.get("school_coverage", 100.0)), 0.0, 100.0)
	var population: int = maxi(0, int(city_state.get("population", 0)))
	var trade_loss_monthly: float = maxf(0.0, float(city_state.get("trade_loss_monthly", 0.0)))
	var pollution: float = _clamp_f(float(city_state.get("pollution", 0.0)), 0.0, 100.0)
	var unemployment_pct: float = _clamp_f(float(city_state.get("unemployment_pct", 0.0)), 0.0, 100.0)
	var happiness: float = _clamp_f(float(city_state.get("happiness", 50.0)), 0.0, 100.0)
	var child_happiness: float = _clamp_f(float(city_state.get("child_happiness", 100.0)), 0.0, 100.0)
	var elder_happiness: float = _clamp_f(float(city_state.get("elderly_happiness", 100.0)), 0.0, 100.0)

	var add_msg: Callable = func(msg_id: String, priority: int, category: String, text: String, action: String) -> void:
		if closed_set.has(msg_id):
			return
		candidates.append({
			"id": msg_id,
			"priority": priority,
			"category": category,
			"message": text,
			"suggested_action": action,
		})

	if cash <= 0.0:
		add_msg.call("budget_bankrupt", PRIO_BANKRUPT, "money", "The city is out of money.", "Cut non-essential service budgets or raise taxes slightly right away.")
	elif net_monthly < 0.0 and runway_months <= 3.0:
		add_msg.call("budget_3m", PRIO_CASH_3M, "money", "Cash will run out in about " + str(snappedf(runway_months, 0.1)) + " months.", "Trim service costs or boost trade/tax income immediately.")
	elif net_monthly < 0.0 and runway_months <= 6.0:
		add_msg.call("budget_6m", PRIO_CASH_6M, "money", "City spending exceeds income; " + str(snappedf(runway_months, 0.1)) + " months of cash left.", "Review your biggest monthly expense and adjust budget sliders.")
	elif net_monthly < 0.0 and runway_months <= 12.0:
		add_msg.call("budget_12m", PRIO_CASH_12M, "money", "Monthly deficit leaves " + str(snappedf(runway_months, 0.1)) + " months of cash reserves.", "Plan a modest spending trim or grow new commercial/industrial zones.")

	if active_fires > 0:
		add_msg.call("fire_active", PRIO_FIRE_ACTIVE, "safety", str(active_fires) + " active fire(s) threaten nearby buildings.", "Check fire station coverage and keep fire roads clear of jams.")

	if uncollected_waste_tpd >= 1.0:
		add_msg.call("waste_overflow", PRIO_UNCOLLECTED_WASTE, "services", str(snappedf(uncollected_waste_tpd, 0.1)) + " tons/day of rubbish are piling up uncollected.", "Add rubbish trucks or shorten haul routes to recycling/compost/landfill.")

	if power_water_shortage_pct >= 5.0:
		add_msg.call("utility_shortage", PRIO_POWER_WATER_GAP, "utilities", str(int(round(power_water_shortage_pct))) + "% of buildings are short on road-carried power or water.", "Connect isolated blocks by road and add generation/water capacity.")

	if crime_rate >= 35.0:
		if police_cover >= 70.0:
			add_msg.call("crime_structural", PRIO_CRIME_HIGH, "safety", "Crime remains high (" + str(int(round(crime_rate))) + "/100) despite strong police cover.", "Add jobs, strengthen schools, and refill empty buildings instead of spamming police.")
		else:
			add_msg.call("crime_high", PRIO_CRIME_HIGH, "safety", "Crime is elevated at " + str(int(round(crime_rate))) + "/100.", "Add police patrols alongside job growth and schools.")

	if max_congestion >= 0.90:
		add_msg.call("traffic_jam", PRIO_TRAFFIC_JAM, "traffic", "Heavy traffic jam detected on " + worst_road + " (" + str(snappedf(max_congestion, 0.01)) + " load).", "Add lanes, tune signals, or place a nearby bus/rail stop.")

	if population >= 500 and school_coverage < 50.0:
		add_msg.call("school_low", PRIO_SCHOOL_LOW, "education", "School coverage is low (" + str(int(round(school_coverage))) + "%) for " + _fmt_int(float(population)) + " residents.", "Place or upgrade an elementary school to lift long-term jobs and wealth.")

	if trade_loss_monthly >= 1000.0:
		add_msg.call("trade_loss", PRIO_TRADE_LOSS, "trade", "Trade delays are costing about " + _fmt_int(trade_loss_monthly) + "/month.", "Clear the bottleneck along " + worst_road + " or restore missing rail tracks.")

	if pollution >= 55.0:
		add_msg.call("pollution_high", PRIO_POLLUTION_HIGH, "environment", "Pollution is high (" + str(int(round(pollution))) + "/100) and depressing nearby land values.", "Shift toward recycling/compost, add parks, or upgrade education for cleaner jobs.")

	if population >= 100 and unemployment_pct >= 15.0:
		add_msg.call("jobs_shortage", PRIO_NO_JOBS, "economy", "Unemployment is high (" + str(int(round(unemployment_pct))) + "%).", "Zone more shops, offices, or industry near connected residential districts.")

	if population >= 500 and child_happiness < 40.0:
		add_msg.call("unhappy_children", PRIO_SCHOOL_LOW - 5, "education", "Children report low happiness (" + str(int(round(child_happiness))) + "/100).", "Add elementary schools and playgrounds to attract and keep young families.")

	if population >= 500 and elder_happiness < 40.0:
		add_msg.call("unhappy_elderly", PRIO_SCHOOL_LOW - 6, "health", "Senior citizens report low happiness (" + str(int(round(elder_happiness))) + "/100).", "Add health clinics, quiet parks, and care homes to support older residents.")

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa: int = int(a["priority"])
		var pb: int = int(b["priority"])
		if pa != pb:
			return pa > pb
		return str(a["id"]) < str(b["id"])
	)

	var picked: Array = []
	for i: int in range(mini(MAX_MESSAGES, candidates.size())):
		picked.append(candidates[i])

	var praise: String = ""
	if population >= 500 and child_happiness >= 80.0 and elder_happiness >= 80.0 and happiness >= PRAISE_HAPPINESS_MIN:
		praise = "Well done: children, working adults, and senior citizens are all thriving."
	elif population >= 500 and happiness >= PRAISE_HAPPINESS_MIN:
		praise = "Well done: citizen happiness is strong at " + str(int(round(happiness))) + "/100."
	elif net_monthly >= PRAISE_SURPLUS_MIN and cash > 0.0:
		praise = "Well done: your budget earned a healthy +" + _fmt_int(net_monthly) + " surplus this month."
	elif population >= 1000 and school_coverage >= PRAISE_SCHOOL_MIN:
		praise = "Great work keeping schools at " + str(int(round(school_coverage))) + "% coverage for your growing city."
	elif population >= 1000 and crime_rate <= PRAISE_CRIME_MAX:
		praise = "Great work keeping crime low at " + str(int(round(crime_rate))) + "/100."
	elif population >= 1000 and max_congestion <= PRAISE_TRAFFIC_HEALTHY_MAX:
		praise = "Roads are flowing smoothly across the city."

	return {
		"messages": picked,
		"message_count": picked.size(),
		"open_candidates_total": candidates.size(),
		"praise": praise,
		"closed_ids_skipped": closed_set.size(),
	}
