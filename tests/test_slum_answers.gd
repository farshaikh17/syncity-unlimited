class_name TestSlumAnswers
extends RefCounted
## The answers to slums (V3-213): a test town with a slum gets rid of it in several ways, with numbers before and after.


## A town with 300 people who have no work and so are losing their homes, after a year.
static func _slum_town() -> SimWorld:
	var w: SimWorld = TestMapGrowth._town()
	w.demand_model.pop_total = 1000
	w.options.homelessness = true
	_months(w, 12)
	return w


static func _months(w: SimWorld, n: int) -> void:
	for i: int in range(n):
		for b: Dictionary in w.buildings.values():
			if int(b["zone_cat"]) == Zones.Category.RESIDENTIAL:
				w.aging.set_mix(b, w.aging.split_residents(40))
				b["unemployed_ratio"] = 1.0
		w.housing.step(w)
		w.slums.step(w)


## Builds it on the first free spot that will take it.
static func _build(w: SimWorld, id: String) -> bool:
	for y: int in range(2, w.height - 4):
		for x: int in range(2, w.width - 4):
			if w.get_placement_problem(id, Vector2i(x, y)).is_empty():
				return w.command_bus.place_service(Vector2i(x, y), id)
	return false


static func run(check: Callable) -> void:
	var w: SimWorld = _slum_town()
	var before: int = w.housing.homeless
	var huts: int = w.slums.homes.size()
	check.call(before >= 100 and huts > 0, "Slum answers: the test town has a slum (%d without a home, %d slum homes)" % [before, huts])

	# 1. Job Training.
	var trained: SimWorld = _slum_town()
	trained.policies.set_active("job_training", true)
	_months(trained, 36)
	check.call(trained.housing.homeless < before * 0.6 and trained.slums.homes.size() < huts, "Slum answers: Job Training (%d -> %d without a home, %d -> %d slum homes)" % [before, trained.housing.homeless, huts, trained.slums.homes.size()])

	# 2. Council Homes.
	var built: SimWorld = _slum_town()
	built.funds = 100000
	built.milestones.enforce_unlocks = false
	check.call(_build(built, "council_homes"), "Slum answers: Council Homes can be built")
	_months(built, 36)
	check.call(built.housing.rehoused > 0 and built.housing.homeless < before and built.slums.homes.size() < huts, "Slum answers: Council Homes (%d -> %d without a home, %d -> %d slum homes)" % [before, built.housing.homeless, huts, built.slums.homes.size()])
	var beds: SimWorld = _slum_town()
	beds.milestones.enforce_unlocks = false
	beds.funds = 100000
	_build(beds, "night_shelter")
	_months(beds, 36)
	check.call(beds.housing.sheltered == 80 and beds.housing.homeless <= before - 70, "Slum answers: Night Shelter gives beds (%d -> %d without a home, %d in beds)" % [before, beds.housing.homeless, beds.housing.sheltered])

	# 3. Improve in place: needs a clinic.
	var better: SimWorld = _slum_town()
	better.funds = 100000
	check.call(not better.command_bus.homes_action("improve"), "Slum answers: nothing improves without a clinic")
	for t: Vector2i in better.slums.homes.keys():
		better.coverage_health_layer.set_value(t.x, t.y, 100.0)
	var price: int = HousingSystem.improve_price(better)
	check.call(better.command_bus.homes_action("improve") and better.funds == 100000 - price and better.slums.homes.is_empty(), "Slum answers: slum homes are improved for %d" % price)
	_months(better, 1)
	check.call(better.slums.improved.size() == huts and better.housing.homeless < before, "Slum answers: improved homes hold their people (%d -> %d without a home)" % [before, better.housing.homeless])
	var again: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(better))
	check.call(again.slums.improved == better.slums.improved, "Slum answers: improved homes are saved")

	# 4. Homes next door: only with a road there.
	var away: SimWorld = _slum_town()
	away.neighbours.connected.clear()
	check.call(not away.command_bus.homes_action("next_door", 400), "Slum answers: homes next door need a road there")
	away.neighbours.connected.append("north")
	check.call(away.command_bus.homes_action("next_door", 400), "Slum answers: homes next door can be rented")
	_months(away, 36)
	check.call(away.housing.homeless < before * 0.4 and away.slums.homes.size() < huts and away.housing.next_door_bill(away) == away.housing.next_door_used * 6, "Slum answers: homes next door (%d -> %d without a home, %d a month)" % [before, away.housing.homeless, away.housing.next_door_bill(away)])

	# Clearing alone only moves people on.
	var cleared: SimWorld = _slum_town()
	cleared.funds = 100000
	check.call(cleared.command_bus.homes_action("clear") and cleared.slums.homes.is_empty(), "Slum answers: a slum can be cleared")
	_months(cleared, 12)
	check.call(not cleared.slums.homes.is_empty(), "Slum answers: it comes back without homes")
