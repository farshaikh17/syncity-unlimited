extends RefCounted


static func run(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(29, 48, 48)
	var spec: Specialisations = world.specialisations
	world.demand_model.pop_total = 1000
	world.civics.avg_air = 0.0
	world.civics.avg_crime = 0.0
	world.civics.garbage_stress = 0.0
	world.events.sights = 100.0
	world.neighbours.roads_out = 1
	var baseline: int = spec.step_month(world)
	var visitors: float = float(spec.amounts["tourism"])
	check.call(is_equal_approx(visitors, 805.0), "Clean air and one regional road draw 805 visitors to the event")
	check.call(spec.level("tourism") == 2 and is_equal_approx(float(spec.pull()["shops"]), 1.24), "Tourism level two raises the draw for shop jobs by 24 percent")
	check.call(not spec.promote("unknown") and spec.promoted.is_empty(), "An unknown campaign cannot replace the current choice")
	check.call(spec.promote("tourism"), "The city can promote its tourism")
	var promoted_income: int = spec.step_month(world)
	check.call(is_equal_approx(float(spec.amounts["tourism"]), visitors * 1.3), "Promotion increases the month's tourists by 30 percent")
	check.call(spec.last_promote_cost == 750 and promoted_income == spec.last_income - 750 and promoted_income < baseline,
		"Campaign upkeep is charged even when its extra visitors do not pay for it")
	world.wide.empty_sides.clear()
	world.wide.visitor_pool = 1000
	world.wide.regional_airport = false
	spec.promote("")
	spec.step_month(world)
	check.call(is_equal_approx(float(spec.amounts["tourism"]), 10.0) and spec.level("tourism") == 0,
		"With all sides settled and no airport, the visitor pool limits tourism to ten")
	check.call(spec.last_promote_cost == 0 and is_equal_approx(spec.tourist_commerce(), 8.0),
		"Ending promotion removes upkeep while visitors still generate commerce")
