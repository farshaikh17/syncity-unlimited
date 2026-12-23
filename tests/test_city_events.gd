class_name TestCityEvents
extends RefCounted
## Festivals, concerts and big matches.


static func run(check: Callable) -> void:
	var w: SimWorld = TestMapGrowth._town()
	w.demand_model.pop_total = 5000
	w.milestones.enforce_unlocks = false
	var e: CityEvents = w.events
	check.call(not w.command_bus.hold_event("big_match") and e.problem(w, "big_match").contains("Stadium"), "Events: a match needs a ground")
	check.call(w.command_bus.place_service(Vector2i(10, 59), "park"), "Events: a park")
	var funds: int = w.funds
	check.call(w.command_bus.hold_event("street_festival") and w.funds == funds - 1500, "Events: a festival is paid for")
	check.call(not w.command_bus.hold_event("street_festival"), "Events: one at a time")
	var path: String = "user://test_events.city"
	SaveLoad.save_to_file(w, path)
	var back: SimWorld = SaveLoad.load_from_file(path)
	DirAccess.remove_absolute(path)
	check.call(back.events.planned == "street_festival", "Events: kept when saved")
	var after: int = w.funds
	e.step_month(w)
	check.call(e.news and w.funds == after + 500 and e.sights > 0.0 and e.cheer > 0.0, "Events: takings from a full park (%d)" % (w.funds - after))
	check.call(e.problem(w, "street_festival").contains("months"), "Events: it needs a rest")
	e.step_month(w)
	e.step_month(w)
	check.call(e.sights == 0.0 and e.cheer == 0.0, "Events: the glow wears off")
	check.call(w.command_bus.place_service(Vector2i(100, 61), "sports_field") or w.command_bus.place_service(Vector2i(100, 57), "sports_field"), "Events: a sports field")
	check.call(w.command_bus.hold_event("big_match"), "Events: a match is on")
	e.step_month(w)
	check.call(e.last_text.begins_with("The home team") and e.cheer > 0.0, "Events: %s" % e.last_text)
