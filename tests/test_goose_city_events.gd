class_name TestGooseCityEvents extends RefCounted
## Tests for sim/city_events.gd: all(), find(), seats(), crowd(), takings(), problem(), hold(), step_month().

static func run(assert_fn: Callable) -> void:
	load("res://sim/sim_world.gd")
	var world: SimWorld = SimWorld.new(42, 32, 32)
	var ce: CityEvents = world.events

	# 1. all() returns 6 events from events.json (3 first ones and 3 seasonal ones, Job 22)
	assert_fn.call(CityEvents.all().size() == 6, "City Events: all() returns 6 events")

	# 2. find("street_festival") returns the street festival
	var sf: Dictionary = CityEvents.find("street_festival")
	assert_fn.call(str(sf.get("name")) == "Street Festival", "City Events: find() returns street festival")

	# 3. find("concert") returns the concert
	var concert: Dictionary = CityEvents.find("concert")
	assert_fn.call(str(concert.get("name")) == "Concert", "City Events: find() returns concert")

	# 4. find("big_match") returns the big match
	var match: Dictionary = CityEvents.find("big_match")
	assert_fn.call(str(match.get("name")) == "Big Match", "City Events: find() returns big match")

	# 5. find("nonexistent") returns empty dictionary
	assert_fn.call(CityEvents.find("no_such_event").is_empty(), "City Events: find() returns empty for unknown id")

	# 6. seats() returns 0 when no venues are built
	assert_fn.call(CityEvents.seats(world, "street_festival") == 0, "City Events: seats() is 0 with no venues")

	# 7. crowd() returns 0 when no population
	assert_fn.call(ce.crowd(world, "street_festival") == 0, "City Events: crowd() is 0 with no people")

	# 8. takings() returns 0 when no crowd
	assert_fn.call(ce.takings(world, "street_festival") == 0, "City Events: takings() is 0 with no crowd")

	# 9. problem() reports need for people when city is empty
	var why: String = ce.problem(world, "street_festival")
	assert_fn.call(why == "Needs 200 people in the city", "City Events: problem() reports need for 200 people")

	# 10. Add park and plaza venues, seats() returns the best capacity
	world.services.service_buildings[1] = {"def_id": "park", "id": 1}
	world.services.service_buildings[2] = {"def_id": "plaza", "id": 2}
	assert_fn.call(CityEvents.seats(world, "street_festival") == 1500, "City Events: seats() returns best venue capacity")

	# 11. problem() is empty when population, venue, and funds are sufficient
	world.demand_model.pop_total = 1000
	world.funds = 10000
	assert_fn.call(ce.problem(world, "street_festival") == "", "City Events: problem() is empty when event can be held")

	# 12. hold() deducts cost and sets planned
	assert_fn.call(ce.hold(world, "street_festival") == "", "City Events: hold() succeeds")
	assert_fn.call(world.funds == 8500, "City Events: hold() deducts cost of 1500")
	assert_fn.call(ce.planned == "street_festival", "City Events: hold() sets planned event")

	# 13. problem() reports event already being got ready
	assert_fn.call(ce.problem(world, "concert") == "An event is already being got ready", "City Events: problem() reports event in progress")

	# 14. step_month() processes the held event and pays out
	ce.step_month(world)
	assert_fn.call(ce.news, "City Events: step_month() sets news flag")
	assert_fn.call(ce.planned == "", "City Events: step_month() clears planned after event")
