class_name GrowthDiagnosis
extends RefCounted
## Read-only explanation of the live growth gates. Never roll the city's RNG, mutate
## growth_waits, or promise a building will appear: lots are sampled each month.

static func _answer(code: String, reason: String, action: String, ok: bool = false) -> Dictionary:
	return {"code": code, "reason": reason, "action": action, "ok": ok}


static func at(w: SimWorld, tile: Vector2i) -> Dictionary:
	if not w.terrain.in_tile_bounds(tile.x, tile.y) or w.terrain.is_water_tile(tile.x, tile.y):
		return {}
	var b: Dictionary = w.get_building_at(tile.x, tile.y)
	var lot: Dictionary = w.lot_subdivider.get_lot_at(tile.x, tile.y)
	if not b.is_empty():
		lot = w.lot_subdivider.lots.get(int(b.get("lot_id", -1)), {})
		var issue: Dictionary = _building_issue(w, b)
		if not issue.is_empty():
			return issue
	elif lot.is_empty():
		if not w.lot_subdivider.yard_owner(tile.x, tile.y).is_empty():
			return _answer("yard", "This land is the yard of the plot in front, not a separate building plot.", "To create more plots, zone along a street that reaches them.", true)
		if int(w.zone_layer.get_value(tile.x, tile.y)) == Zones.Type.NONE:
			return _answer("unzoned", "Nothing grows on land that is not zoned.", "Paint a homes, shops or industry zone beside a road.")
	# A building can occupy a smaller footprint than its reserved plot.
	# Its unbuilt tiles belong to it, not to another monthly growth candidate.
	if b.is_empty() and w.buildings.has(int(lot.get("building_id", -1))):
		return _answer("occupied_plot", "This tile belongs to an existing building's plot; it is not a second building site.",
			"Select the building on this plot, or zone more frontage along a street.", true)
	if lot.is_empty():
		return _answer("road", "No road reaches a buildable plot here.", "Build a street next to the zone.")
	return _lot(w, lot, b)


static func _building_issue(w: SimWorld, b: Dictionary) -> Dictionary:
	var cat: int = int(b["zone_cat"])
	var origin: Vector2i = b["origin"]
	if not bool(b.get("has_power", true)):
		return _site_answer("power")
	if int(b["density"]) >= 2 and not bool(b.get("has_water", true)):
		return _site_answer("water")
	if w.goods.cut_off.has(int(b["id"])):
		return _answer("deliveries", "Deliveries cannot reach this building.", "Connect its road to shops, factories or a road out of the city.")
	if cat == Zones.Category.RESIDENTIAL and not bool(b.get("abandoned", false)) and float(b.get("unemployed_ratio", 0.0)) > 0.5:
		return _answer("jobs", "More than half the workers here cannot reach a job.", "Zone jobs nearby or improve the route to existing jobs.")
	var cfg: Dictionary = w.tuning.get("desirability", {})
	var keep: float = GrowthSystem._required_desirability(1, 1, cfg) - float(cfg.get("keep_margin", 25.0))
	if GrowthSystem._sample_desirability(w, origin, cat) < keep:
		return _poor_area(w, origin, cat, "The surroundings are too poor for this building to stay occupied.")
	if MovingOut.has_had_enough(w, cat, origin, MovingOut.tax_at(w, origin, w.demand_model.tax_for(b))):
		return _tax_answer(cat)
	if bool(b.get("declining", false)):
		var reason: String = str(b.get("decline_reason", ""))
		match reason:
			"traffic_jammed":
				return _answer("traffic_jammed", "Traffic congestion is choking access to this tower.", "Widen roads, upgrade to avenues, or add mass transit.", false)
			"needs_transit":
				return _answer("needs_transit", "This tower needs an avenue or public transit stop nearby.", "Build an avenue or place a transit stop within reach.", false)
			"low_land_value":
				return _answer("land_value", "Surrounding land value has plunged too low to sustain a tower.", "Add parks, schools, and city services to raise land value.", false)
			"no_demand":
				return _answer("demand", "Demand for high-density space has dropped.", "Stimulate citywide or district demand.", false)
			_:
				return _answer("decline", "This building is experiencing decline.", "Improve local conditions and connections.", false)
	if bool(b.get("abandoned", false)):
		var ab_reason: String = str(b.get("abandon_reason", ""))
		if ab_reason == "traffic_jammed" or ab_reason == "needs_transit":
			var carried: int = TransportCarry.max_density(w, b)
			if carried < int(b.get("density", 1)):
				var why: String = "Traffic is jammed, so people cannot return to this tower." if carried == 1 else "This abandoned tower needs an avenue or transit stop nearby to recover."
				return _answer("transit_carry", why, "Build an avenue or transit stop nearby.", false)
		elif ab_reason == "low_land_value":
			var tower_req: float = GrowthSystem._required_desirability(int(b.get("density", 1)), 1, cfg, GrowthSystem.crowding(w)) - float(cfg.get("tower_keep_margin", 35.0))
			if GrowthSystem._sample_desirability(w, origin, cat) < tower_req:
				return _poor_area(w, origin, cat, "Land value is still too low for this tower to recover.")
		var growth: Dictionary = w.tuning.get("growth", {})
		var d: DemandModel = w.demand_model
		var free_jobs: int = d.jobs_c + d.jobs_i + d.landmark_jobs - d.worker_total
		var jobless_share: float = float(w.traffic.unemployed_workers) / float(maxi(1, w.traffic.total_workers))
		var jobs_enforced: bool = jobless_share > float(growth.get("normal_unemployment", 0.08)) and (w.month_count >= int(growth.get("unemployment_grace_months", 6)) or GrowthSystem.has_powered_job_zone(w))
		var returning: Dictionary = w.aging.newcomers(w.policies.stamp_arrivals(int(b["tier"]), int(b.get("resident_capacity", b["residents"]))))
		if cat == Zones.Category.RESIDENTIAL and jobs_enforced and free_jobs < w.aging.workers(int(returning["adults"])) * 0.5:
			return _answer("jobs", "There are too few free jobs for families to return here.", "Zone jobs nearby and connect them to homes.")
		var remaining: int = maxi(1, int(growth.get("recovery_months", 2)) - int(b.get("recovery_months", 0)))
		return _answer("recovering", "This abandoned building needs %d more good month%s to recover." % [remaining, "" if remaining == 1 else "s"], "Keep the area supplied and let the city run.", true)
	if cat == Zones.Category.RESIDENTIAL and int(b.get("resident_capacity", b["residents"])) > int(b["residents"]):
		var d: DemandModel = w.demand_model
		if d.jobs_c + d.jobs_i + d.landmark_jobs <= d.worker_total:
			return _answer("jobs", "This home has spare rooms but there are no spare jobs.", "Create jobs or improve connections to work.")
		if d.raw_r <= 0.0:
			return _answer("demand", "This home has spare rooms but there is no current demand for homes.", "Improve services, create jobs or lower home taxes.")
		if int(b["tier"]) == 3 and w.policies.stamp_duty_rate > 0:
			return _answer("stamp_duty", "Stamp duty is discouraging some new residents from moving into this rich home.", "Lower stamp duty in City Hall Policies to attract more newcomers.")
	return {}


static func _site_answer(code: String) -> Dictionary:
	match code:
		"zoning_mismatch":
			return _answer(code, "The existing building does not match the new zoning.", "Rezone to match it, or clear the old building for the new zone.")
		"zoning":
			return _answer(code, "Zoning or the district's density rule prevents development here.", "Check the zone and the district's allowed density.")
		"road":
			return _answer(code, "No road touches this plot.", "Build a street along its edge.")
		"power":
			return _answer(code, "There is no power here.", "Connect to a power plant by road or power line.")
		"water":
			return _answer(code, "The medium or large zone needs water.", "Connect a water tower or pump by road or pipe.")
	return {}


static func _tax_answer(cat: int) -> Dictionary:
	return _answer("tax", "Taxes or the mayor's low rating are putting people off this place." if cat == Zones.Category.RESIDENTIAL else "Taxes are putting businesses off this place.",
		"Lower the relevant tax in City Hall and improve city services." if cat == Zones.Category.RESIDENTIAL else "Lower the relevant business tax in City Hall and check district taxes.")


static func _poor_area(w: SimWorld, at_tile: Vector2i, cat: int, reason: String) -> Dictionary:
	var factors: Array[Dictionary] = Query.desirability_factors(w, at_tile, cat)
	var worst: Dictionary = {}
	for factor: Dictionary in factors:
		if float(factor["points"]) < 0.0 and (worst.is_empty() or float(factor["points"]) < float(worst["points"])):
			worst = factor
	var text: String = str(worst.get("text", ""))
	var action: String = "Build parks and improve nearby services."
	if text.begins_with("Dirty air"):
		action = "Move polluting industry farther away or choose clean-air policies."
	elif text.begins_with("Crime"):
		action = "Improve police coverage."
	elif text.begins_with("Traffic"):
		action = "Improve road connections or provide public transport to reduce traffic."
	elif text.begins_with("Garbage"):
		action = "Add garbage collection or recycling capacity."
	return _answer("desirability", reason, action)


static func _lot(w: SimWorld, lot: Dictionary, b: Dictionary) -> Dictionary:
	var blocker: String = GrowthSystem.site_blocker(w, lot)
	if not blocker.is_empty():
		return _site_answer(blocker)
	var origin: Vector2i = lot["origin"]
	var zone: int = int(lot["zone_type"])
	var cat: int = Zones.category_of(zone)
	var target: int = w.wide.districts.cap_density(origin, Zones.density_of(zone))
	if b.is_empty() and MovingOut.has_had_enough(w, cat, origin, MovingOut.tax_at(w, origin, MovingOut.average_tax(w, cat))):
		return _tax_answer(cat)
	var d: DemandModel = w.demand_model
	var kinds: Array[String] = []
	if cat == Zones.Category.RESIDENTIAL:
		kinds.append("")
	else:
		kinds.assign(DemandModel.KINDS_C if cat == Zones.Category.COMMERCIAL else DemandModel.KINDS_I)
	var demand_now: bool = false
	if cat == Zones.Category.RESIDENTIAL:
		for tier: int in range(1, 4):
			demand_now = demand_now or d.get_tier_demand(cat, tier) > 0.0
	else:
		for kind: String in kinds:
			demand_now = demand_now or d.get_kind_demand(kind) > 0.0
	if not demand_now:
		for key: String in Query.held_keys_for(cat):
			if d.held_back.has(key):
				return _answer("limit", "The city has reached its current %s growth limit." % key, str(DemandModel.LIMIT_HELP[key]))
		var actions: Dictionary = {Zones.Category.RESIDENTIAL: "Create more jobs, improve services or lower home taxes.",
			Zones.Category.COMMERCIAL: "Grow the population, attract visitors or lower business taxes.",
			Zones.Category.INDUSTRIAL: "Connect to neighbouring markets or lower industry taxes."}
		return _answer("demand", "There is no current demand for more %s." % Query.CAT_WORD[cat], str(actions[cat]))
	var cfg: Dictionary = w.tuning.get("desirability", {})
	var desir: float = GrowthSystem._sample_desirability(w, origin, cat)
	if bool(lot.get("settled", false)) and b.is_empty():
		desir += float(cfg.get("rebuild_bonus", 15.0))
	var low: int = int(b.get("density", 1))
	var max_stage: int = GrowthSystem.max_stage_now(w)
	var room: Vector2i = lot["size"]
	var people: int = int(b.get("residents", 0)) + int(b.get("jobs", 0))
	var viable: bool = false
	var fit_later: bool = false
	var area_ok: bool = false
	var supply_wait: String = ""
	for density: int in range(target, low - 1, -1):
		if density >= 3 and cat != Zones.Category.INDUSTRIAL and TransportCarry.max_density(w, lot) < density:
			continue
		for tier: int in range(3, 0, -1):
			var ease: float = float(cfg.get("commerce_ease", 0.75)) if cat == Zones.Category.COMMERCIAL else 1.0
			if cat != Zones.Category.INDUSTRIAL and (d.get_tier_demand(cat, tier) <= 0.0 or desir < GrowthSystem._required_desirability(density, tier, cfg, GrowthSystem.crowding(w)) * ease):
				continue
			for kind: String in kinds:
				if not kind.is_empty() and d.get_kind_demand(kind) <= 0.0:
					continue
				if cat == Zones.Category.INDUSTRIAL and not GrowthSystem._industry_fits(w, kind, origin, density, false):
					continue
				area_ok = true
				var wish_tier: int = maxi(2, tier) if kind == "offices" else (3 if kind == "high_tech" else mini(2, tier) if cat == Zones.Category.INDUSTRIAL else tier)
				var def: Dictionary = w.building_registry.find_best_match(cat, density, wish_tier, room, null, kind, max_stage)
				if def.is_empty() or not GrowthSystem._is_step_up(def, b, people):
					var later: Dictionary = w.building_registry.find_best_match(cat, density, wish_tier, room, null, kind, 8)
					fit_later = fit_later or (not later.is_empty() and GrowthSystem._is_step_up(later, b, people) and int(later.get("stage",1)) > max_stage)
					continue
				var shortage: String = GrowthSystem.supply_blocker(w, def, b)
				if shortage.is_empty():
					viable = true
				else:
					supply_wait = shortage
			if viable:
				break
		if viable:
			break
	if not viable and not supply_wait.is_empty():
		return _answer("capacity", "The city does not have enough spare %s for a larger building here." % supply_wait, "Increase %s supply before adding more buildings." % supply_wait)
	if not viable and not area_ok:
		if cat == Zones.Category.INDUSTRIAL:
			return _answer("industry_site", "The types of industry in demand do not suit this site.", "Farms need clean cheap land, high-tech needs educated workers and clean air, and heavy industry needs medium or dense zoning.")
		return _poor_area(w, origin, cat, "The area is not attractive enough for the homes or shops currently in demand.")
	if not viable and fit_later:
		return _answer("city_size", "The city's size does not yet unlock the next building stage.", "Grow the population before expecting larger buildings here.")
	if not viable:
		return _answer("room", "No suitable larger building fits this plot and its current zoning yet." if not b.is_empty() else "No building in current demand fits this plot yet.",
			"Let adjacent plots merge as the city grows, or check the zone density and room for development.", not b.is_empty())
	return _answer("waiting", "No current hard blocker was found for this plot.", "Keep services connected and let time run; only some plots grow each month.", true)
