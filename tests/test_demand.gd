class_name TestDemand
extends RefCounted
## Tests for sim/demand.gd with the built-in defaults (empty tuning). Expected numbers are worked out by hand:
## tax factor = 1.4 - tax / 10, kept between 0.2 and 1.4; an empty town wishes for 200 newcomers.

const R: int = Zones.Category.RESIDENTIAL


static func run(check: Callable) -> void:
	_newcomers_and_taxes(check)
	_counting(check)
	_homes_wish(check)
	_tax_settings(check)
	_cheat(check)


static func _near(a: float, b: float) -> bool:
	return absf(a - b) < 0.001


static func _model(buildings: Dictionary = {}) -> DemandModel:
	var d: DemandModel = DemandModel.new()
	d.recompute(buildings, {})
	return d


static func _home(residents: int) -> Dictionary:
	return {"zone_cat": R, "tier": 1, "residents": residents}


static func _newcomers_and_taxes(check: Callable) -> void:
	var d: DemandModel = _model()
	check.call(_near(d.raw_r, 100.0), "Demand: an empty town at 9%% tax wishes for 100 homes places (%.1f)" % d.raw_r)
	check.call(_near(d.get_tier_demand(R, 1), 60.0) and _near(d.get_tier_demand(R, 3), 10.0), "Demand: the wish splits 60/30/10 over wealth levels")
	for tier: int in [1, 2, 3]:
		d.set_tax_rate(R, tier, 0.0)
	d.recompute({}, {})
	check.call(_near(d.raw_r, 280.0), "Demand: no tax raises the wish to 280 (%.1f)" % d.raw_r)
	for tier: int in [1, 2, 3]:
		d.set_tax_rate(R, tier, 20.0)
	d.recompute({}, {})
	check.call(_near(d.raw_r, 40.0), "Demand: 20%% tax leaves the smallest factor, 40 (%.1f)" % d.raw_r)


static func _counting(check: Callable) -> void:
	var gone: Dictionary = _home(500)
	gone["abandoned"] = true
	var d: DemandModel = _model({
		1: _home(1000), 2: gone,
		3: {"zone_cat": Zones.Category.COMMERCIAL, "jobs": 30},
		4: {"zone_cat": Zones.Category.INDUSTRIAL, "jobs": 40},
	})
	check.call(d.pop_total == 1000 and d.pop_by_tier == [1000, 0, 0], "Demand: abandoned homes are not counted (%d)" % d.pop_total)
	check.call(d.jobs_c == 30 and int(d.jobs_by_kind["shops"]) == 30, "Demand: a shop without a kind counts as shops")
	check.call(d.jobs_i == 40 and int(d.jobs_by_kind["manufacturing"]) == 40, "Demand: a factory without a kind counts as manufacturing")
	d.apply_building_delta(R, 2, 100, 0, {})
	check.call(d.pop_total == 1100 and d.pop_by_tier == [1000, 100, 0], "Demand: a change to one building updates the totals")


static func _homes_wish(check: Callable) -> void:
	var crowded: DemandModel = _model({1: _home(1000)})
	check.call(_near(crowded.raw_r, -900.0) and _near(crowded.bar_r, -1.0), "Demand: 1000 people with no jobs is 900 too many (%.1f)" % crowded.raw_r)
	var d: DemandModel = DemandModel.new()
	d.landmark_jobs = 100
	d.recompute({}, {})
	check.call(_near(d.raw_r, 155.0), "Demand: 100 landmark jobs add 55 to the wish (%.1f)" % d.raw_r)
	d.stranded_workers = 50
	d.recompute({}, {})
	check.call(_near(d.raw_r, 127.5), "Demand: 50 people who cannot reach work take 27.5 off (%.1f)" % d.raw_r)
	d.limits = {"homes": 0.0}
	d.recompute({}, {})
	check.call(_near(d.raw_r, 0.0) and d.held_back.has("homes"), "Demand: a full limit stops the wish and names what holds it")


static func _tax_settings(check: Callable) -> void:
	var d: DemandModel = DemandModel.new()
	d.set_tax_rate(R, 1, 35.0)
	check.call(_near(d.get_tax_rate(R, 1), 20.0), "Demand: tax cannot go above 20%")
	check.call(not d.set_kind_tax("shops", 5.0), "Demand: shops have no tax of their own")
	check.call(d.set_kind_tax("offices", 4.0) and _near(d.tax_for({"kind": "offices"}), 4.0), "Demand: an office pays the office tax")
	check.call(_near(d.tax_for({"zone_cat": R, "tier": 1}), 20.0), "Demand: a home pays the tax of its wealth level")


static func _cheat(check: Callable) -> void:
	var d: DemandModel = DemandModel.new()
	d.force_high = true
	d.recompute({1: _home(1000)}, {})
	check.call(_near(d.raw_r, 300.0) and _near(d.bar_r, 1.0), "Demand: the cheat makes a crowded town want more homes")
