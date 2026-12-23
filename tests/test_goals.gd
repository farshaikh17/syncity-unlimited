class_name TestGoals
extends RefCounted
## Goals that never run out (V3-217).


static func run(check: Callable) -> void:
	var w: SimWorld = TestMapGrowth._town()
	var g: CityGoals = w.goals
	w.demand_model.pop_total = 1000
	check.call(g.open_goals(w).size() == 3 and g.open_goals(w)[0] == "people", "Goals: three are open")
	check.call(int(g.target["people"]) >= 1250, "Goals: always beyond where the city is (%d)" % int(g.target["people"]))
	var funds: int = w.funds
	w.demand_model.pop_total = int(g.target["people"])
	g.step_month(w)
	check.call(g.reached == 1 and w.funds == funds + g.last_prize and g.last_prize > 0, "Goals: reaching one pays (%d)" % g.last_prize)
	check.call(not g.open_goals(w).has("people") and g.queue.back() == "people", "Goals: another takes its place, and it comes back later")
	w.civics.rating = 90.0
	for i: int in range(11):
		g.step_month(w)
	check.call(int(g.level.get("popular", 0)) == 0, "Goals: a year-long goal needs the whole year")
	g.step_month(w)
	check.call(int(g.level.get("popular", 0)) == 1, "Goals: and is reached after it")
	var again: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(w))
	check.call(again.goals.queue == g.queue and again.goals.reached == g.reached, "Goals: saved")
	# Two hundred goals on, there is still a next one.
	for i: int in range(2400):
		var kind: String = g.open_goals(w)[0]
		var t: float = float(g.target[kind])
		match kind:
			"people": w.demand_model.pop_total = int(t)
			"jobs": w.demand_model.jobs_c = int(t)
			"visitors": w.specialisations.amounts["tourism"] = t
			"popular": w.civics.rating = 100.0
			"schooled": w.civics.education = 100.0
			"clean": w.civics.avg_air = 0.0
			"housed": w.housing.homeless = 0
		g.step_month(w)
		if g.reached >= 200:
			break
	check.call(g.reached >= 200 and g.open_goals(w).size() == 3, "Goals: never run out (%d reached)" % g.reached)
