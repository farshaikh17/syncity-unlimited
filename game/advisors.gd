class_name Advisors
extends RefCounted
## Seven advisors who each watch real numbers from the city and give specific advice.
## Every piece of advice carries a place on the map, so the player can click to see it. No generic tips.

enum Id { FINANCE, SAFETY, HEALTH, TRANSPORT, UTILITIES, ENVIRONMENT, PLANNING }
## 0 = all is well, 1 = worth knowing, 2 = needs attention soon, 3 = urgent
enum Severity { GOOD, INFO, WARN, URGENT }

const NAMES: Array[String] = ["Marta Okafor", "Chief Daniel Reyes", "Dr. Priya Raman", "Tomas Lindqvist", "Hana Watanabe", "Ibrahim Haddad", "Elena Rossi"]
const TITLES: Array[String] = ["Finance", "Safety", "Health and Education", "Transport", "Utilities", "Environment", "City Planning"]
## A coverage value above this counts as "served".
const COVERED: float = 12.0
const NO_PLACE: Vector2i = Vector2i(-1, -1)


## All advice for the city right now, most urgent first inside each advisor.
static func advise(w: SimWorld) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append_array(_finance(w))
	out.append_array(_safety(w))
	out.append_array(_health(w))
	out.append_array(_transport(w))
	out.append_array(_utilities(w))
	out.append_array(_environment(w))
	out.append_array(_planning(w))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["advisor"]) != int(b["advisor"]):
			return int(a["advisor"]) < int(b["advisor"])
		return int(a["severity"]) > int(b["severity"]))
	return out


## Worst severity of one advisor, which sets the mood of the portrait.
static func mood_of(advice: Array[Dictionary], advisor: int) -> int:
	var worst: int = Severity.GOOD
	for a: Dictionary in advice:
		if int(a["advisor"]) == advisor:
			worst = maxi(worst, int(a["severity"]))
	return worst


static func _item(advisor: int, severity: int, text: String, tile: Vector2i = NO_PLACE, tool: String = "") -> Dictionary:
	return {"advisor": advisor, "severity": severity, "text": text, "tile": tile, "tool": tool}


static func _money(v: int) -> String:
	return UiTheme.money(v)


static func _finance(w: SimWorld) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var b: BudgetSystem = w.budget
	var upkeep: int = b.last_road_upkeep + b.last_utility_upkeep + b.last_service_upkeep
	if w.funds < 0:
		out.append(_item(Id.FINANCE, Severity.URGENT, "We are %s in debt. Last month we earned %s and spent %s. Raise taxes a little, or close a service you do not need." % [_money(-w.funds), _money(b.last_tax_income), _money(upkeep)]))
	elif b.last_net < 0:
		var months: int = w.funds / maxi(1, -b.last_net)
		out.append(_item(Id.FINANCE, Severity.URGENT if months < 6 else Severity.WARN, "We lose %s a month, so the %s in the bank lasts about %d months. Roads cost %s, power and water %s, services %s." % [_money(-b.last_net), _money(w.funds), months, _money(b.last_road_upkeep), _money(b.last_utility_upkeep), _money(b.last_service_upkeep)], NO_PLACE, "budget"))
	elif w.demand_model.pop_total > 0:
		out.append(_item(Id.FINANCE, Severity.GOOD if b.last_net > 0 else Severity.INFO, "We gain %s a month: %s in taxes against %s running costs." % [_money(b.last_net), _money(b.last_tax_income), _money(upkeep)]))
	if upkeep > 0 and b.last_service_upkeep * 100 / maxi(1, upkeep) > 55 and w.demand_model.pop_total < 800:
		out.append(_item(Id.FINANCE, Severity.INFO, "Services take %d%% of our running costs for only %d people. Build them as the city grows, not before." % [b.last_service_upkeep * 100 / upkeep, w.demand_model.pop_total]))
	return out


static func _first_where(w: SimWorld, test: Callable) -> Dictionary:
	var found: Dictionary = {"count": 0, "tile": NO_PLACE}
	for b_v: Variant in w.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if test.call(b):
			found["count"] = int(found["count"]) + 1
			if (found["tile"] as Vector2i) == NO_PLACE:
				found["tile"] = b["origin"] as Vector2i
	return found


## How many buildings stand outside a service's reach, and where the first one is.
static func _uncovered(w: SimWorld, layer: GridLayer) -> Dictionary:
	var res: Dictionary = {"count": 0, "total": 0, "tile": NO_PLACE}
	var worst_first: Vector2i = NO_PLACE
	for b_v: Variant in w.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if bool(b.get("abandoned", false)):
			continue
		var o: Vector2i = b["origin"] as Vector2i
		res["total"] = int(res["total"]) + 1
		if layer.get_value(o.x, o.y) < COVERED:
			res["count"] = int(res["count"]) + 1
			if worst_first == NO_PLACE:
				worst_first = o
	res["tile"] = worst_first
	return res


static func _safety(w: SimWorld) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if w.buildings.is_empty():
		return out
	var police: Dictionary = _uncovered(w, w.coverage_police_layer)
	var fire: Dictionary = _uncovered(w, w.coverage_fire_layer)
	var total: int = int(police["total"])
	if int(police["count"]) * 100 > total * 20 and total >= 10:
		out.append(_item(Id.SAFETY, Severity.WARN, "%d of %d buildings are out of reach of a police station. Crime grows there. Build a station beside a road near the one I marked." % [int(police["count"]), total], police["tile"] as Vector2i, "police_station"))
	if int(fire["count"]) * 100 > total * 20 and total >= 10:
		out.append(_item(Id.SAFETY, Severity.WARN, "%d of %d buildings are out of reach of a fire station. A fire there would burn freely." % [int(fire["count"]), total], fire["tile"] as Vector2i, "fire_station"))
	var peak: float = 0.0
	var peak_tile: Vector2i = NO_PLACE
	for b_v: Variant in w.buildings.values():
		var o: Vector2i = (b_v as Dictionary)["origin"] as Vector2i
		var c: float = w.crime_layer.get_value(o.x, o.y)
		if c > peak:
			peak = c
			peak_tile = o
	if peak > 60.0:
		out.append(_item(Id.SAFETY, Severity.WARN if peak < 80.0 else Severity.URGENT, "Crime is highest near the spot I marked, at %d out of 100. Police stations and fewer run-down blocks bring it down." % roundi(peak), peak_tile, "police_station"))
	if out.is_empty():
		out.append(_item(Id.SAFETY, Severity.GOOD, "Police and fire stations cover %d%% of the city. The streets are quiet." % [100 - (int(police["count"]) * 100 / maxi(1, total))]))
	return out


static func _health(w: SimWorld) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var pop: int = w.demand_model.pop_total
	if pop < 150:
		return out
	var health: Dictionary = _uncovered_homes(w, w.coverage_health_layer)
	var school: Dictionary = _uncovered_homes(w, w.coverage_education_layer)
	var homes: int = int(health["total"])
	if homes > 0 and int(health["count"]) * 100 > homes * 25:
		out.append(_item(Id.HEALTH, Severity.WARN, "%d of %d homes are far from a clinic. Build one near the homes I marked." % [int(health["count"]), homes], health["tile"] as Vector2i, "health_clinic"))
	if homes > 0 and int(school["count"]) * 100 > homes * 25:
		out.append(_item(Id.HEALTH, Severity.WARN, "%d of %d homes have no school nearby, so the young leave school early. Build one near the homes I marked." % [int(school["count"]), homes], school["tile"] as Vector2i, "elementary_school"))
	if out.is_empty():
		out.append(_item(Id.HEALTH, Severity.GOOD, "Clinics and schools reach %d%% of the homes. People are healthy and learning." % [100 - int(health["count"]) * 100 / maxi(1, homes)]))
	return out


static func _uncovered_homes(w: SimWorld, layer: GridLayer) -> Dictionary:
	var res: Dictionary = {"count": 0, "total": 0, "tile": NO_PLACE}
	for b_v: Variant in w.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if int(b.get("zone_cat", 0)) != Zones.Category.RESIDENTIAL or bool(b.get("abandoned", false)):
			continue
		var o: Vector2i = b["origin"] as Vector2i
		res["total"] = int(res["total"]) + 1
		if layer.get_value(o.x, o.y) < COVERED:
			res["count"] = int(res["count"]) + 1
			if (res["tile"] as Vector2i) == NO_PLACE:
				res["tile"] = o
	return res


static func _transport(w: SimWorld) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if w.buildings.is_empty():
		return out
	# The slowest commute and the busiest road.
	var long_count: int = 0
	var slow_sum: float = 0.0
	var counted: int = 0
	var slow_tile: Vector2i = NO_PLACE
	var slow_val: float = 0.0
	for b_v: Variant in w.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if int(b.get("zone_cat", 0)) != Zones.Category.RESIDENTIAL:
			continue
		var m: float = float(b.get("last_commute_minutes", 0.0))
		# Homes without any reachable job have an endless journey; they are counted under jobs, not here.
		if m <= 0.0 or m == INF:
			continue
		counted += 1
		slow_sum += m
		if m > 25.0:
			long_count += 1
		if m > slow_val:
			slow_val = m
			slow_tile = b["origin"] as Vector2i
	if counted > 0 and slow_val > 25.0:
		out.append(_item(Id.TRANSPORT, Severity.WARN if slow_val < 45.0 else Severity.URGENT, "Commutes average %d minutes, and the home I marked takes %d. Add a road with more lanes between homes and jobs there." % [roundi(slow_sum / float(counted)), roundi(slow_val)], slow_tile, "road"))
	var rg: RoadGraph = w.road_graph
	var jam_edge: int = -1
	var jam_ratio: float = 0.0
	for eid_v: Variant in w.traffic.edge_volumes.keys():
		var eid: int = int(eid_v)
		if eid < 0 or eid >= rg.edges.size():
			continue
		var cap: float = maxf(1.0, float(rg.edges[eid].get("capacity", 400.0)))
		var r: float = float(w.traffic.edge_volumes[eid]) / cap
		if r > jam_ratio:
			jam_ratio = r
			jam_edge = eid
	if jam_ratio > 1.0 and jam_edge >= 0:
		var tiles: Array[Vector2i] = rg.edges[jam_edge]["tiles"] as Array[Vector2i]
		out.append(_item(Id.TRANSPORT, Severity.WARN, "One road carries %d%% of what it can hold. Widen it or build a second road beside it, at the spot I marked." % roundi(jam_ratio * 100.0), tiles[tiles.size() / 2], "road"))
	var tw: int = w.traffic.total_workers
	if tw > 40 and w.traffic.unemployed_workers * 100 > tw * 20:
		out.append(_item(Id.TRANSPORT, Severity.WARN, "%d of %d workers cannot reach a job. Zone shops or industry near the homes, or join the roads." % [w.traffic.unemployed_workers, tw]))
	if out.is_empty() and counted > 0:
		out.append(_item(Id.TRANSPORT, Severity.GOOD, "Commutes average %d minutes and no road is jammed." % roundi(slow_sum / float(counted))))
	return out


static func _utilities(w: SimWorld) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var no_power: Dictionary = _first_where(w, func(b: Dictionary) -> bool: return not bool(b.get("has_power", true)))
	var no_water: Dictionary = _first_where(w, func(b: Dictionary) -> bool: return int(b.get("density", 1)) >= 2 and not bool(b.get("has_water", true)))
	if int(no_power["count"]) > 0:
		out.append(_item(Id.UTILITIES, Severity.URGENT if int(no_power["count"]) > 5 else Severity.WARN, "%d buildings have no power, starting with the one I marked. Run a road to them from a power plant, or build a bigger plant." % int(no_power["count"]), no_power["tile"] as Vector2i, "gas_plant"))
	if int(no_water["count"]) > 0:
		out.append(_item(Id.UTILITIES, Severity.URGENT if int(no_water["count"]) > 5 else Severity.WARN, "%d tall buildings have no water, starting with the one I marked. Their pipes follow roads, so connect a water tower or pump." % int(no_water["count"]), no_water["tile"] as Vector2i, "water_tower"))
	var power: Dictionary = w.utilities.get_balance(w, "power_plant")
	var water: Dictionary = w.utilities.get_balance(w, "water_source")
	if int(power["supply"]) > 0 and int(power["use"]) > int(power["supply"]) * 85 / 100:
		out.append(_item(Id.UTILITIES, Severity.WARN, "We use %d of the %d power we make. One more big building could cause blackouts. Build another plant." % [int(power["use"]), int(power["supply"])], NO_PLACE, "gas_plant"))
	if int(water["supply"]) > 0 and int(water["use"]) > int(water["supply"]) * 85 / 100:
		out.append(_item(Id.UTILITIES, Severity.WARN, "We use %d of the %d water we pump. Build another tower or pump before the city grows." % [int(water["use"]), int(water["supply"])], NO_PLACE, "water_tower"))
	if out.is_empty() and not w.buildings.is_empty():
		out.append(_item(Id.UTILITIES, Severity.GOOD, "Power is %d of %d used and water %d of %d. Every building is connected." % [int(power["use"]), int(power["supply"]), int(water["use"]), int(water["supply"])]))
	return out


static func _environment(w: SimWorld) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var peak: float = 0.0
	var peak_tile: Vector2i = NO_PLACE
	var dirty_homes: int = 0
	for b_v: Variant in w.buildings.values():
		var b: Dictionary = b_v as Dictionary
		var o: Vector2i = b["origin"] as Vector2i
		var p: float = w.pollution_air_layer.get_value(o.x, o.y)
		if int(b.get("zone_cat", 0)) == Zones.Category.RESIDENTIAL and p > 30.0:
			dirty_homes += 1
		if p > peak:
			peak = p
			peak_tile = o
	if dirty_homes > 0:
		out.append(_item(Id.ENVIRONMENT, Severity.WARN if dirty_homes < 15 else Severity.URGENT, "The air is dirty around %d homes, worst at the spot I marked (%d out of 100). Plant parks, and keep factories and coal plants away from homes." % [dirty_homes, roundi(peak)], peak_tile, "park"))
	elif peak > 18.0:
		out.append(_item(Id.ENVIRONMENT, Severity.INFO, "Air pollution is building up near the spot I marked. Parks and trees will keep it from reaching the homes." , peak_tile, "park"))
	if w.park_tiles.is_empty() and w.demand_model.pop_total > 300:
		out.append(_item(Id.ENVIRONMENT, Severity.INFO, "There is not one park in a city of %d people. Parks lift land value and happiness around them." % w.demand_model.pop_total, NO_PLACE, "park"))
	if out.is_empty() and not w.buildings.is_empty():
		out.append(_item(Id.ENVIRONMENT, Severity.GOOD, "The air is clean. The dirtiest spot reads only %d out of 100." % roundi(peak)))
	return out


static func _planning(w: SimWorld) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var d: DemandModel = w.demand_model
	var abandoned: Dictionary = _first_where(w, func(b: Dictionary) -> bool: return bool(b.get("abandoned", false)))
	if int(abandoned["count"]) > 0:
		out.append(_item(Id.PLANNING, Severity.WARN if int(abandoned["count"]) > 3 else Severity.INFO, "%d buildings are abandoned, the first at the spot I marked. Click it to see why, then fix that or bulldoze it." % int(abandoned["count"]), abandoned["tile"] as Vector2i, "bulldoze"))
	var wants: PackedStringArray = PackedStringArray()
	if d.bar_r > 0.35:
		wants.append("homes")
	if d.bar_c > 0.35:
		wants.append("shops")
	if d.bar_i > 0.35:
		wants.append("industry")
	if not wants.is_empty():
		out.append(_item(Id.PLANNING, Severity.INFO, "Demand is strong for " + " and ".join(wants) + ". Zone more of it next to roads that already have power and water.", NO_PLACE, "zone"))
	var cold: PackedStringArray = PackedStringArray()
	if d.bar_r < -0.35:
		cold.append("homes")
	if d.bar_c < -0.35:
		cold.append("shops")
	if d.bar_i < -0.35:
		cold.append("industry")
	if not cold.is_empty():
		out.append(_item(Id.PLANNING, Severity.INFO, "Nobody wants more " + " or ".join(cold) + " right now. Wait, or fix what scares people away."))
	if w.buildings.is_empty():
		out.append(_item(Id.PLANNING, Severity.INFO, "The land is empty. Lay a road, zone beside it, and add power and water. The Guide shows how."))
	elif out.is_empty():
		out.append(_item(Id.PLANNING, Severity.GOOD, "Growth is steady and balanced. Keep adding zones beside roads that have power and water."))
	return out
