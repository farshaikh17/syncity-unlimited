extends RefCounted

static func run(assert_fn: Callable) -> void:
	var bounds: Rect2i = Rect2i(0, 0, 128, 128)
	var park: ParkArea = ParkArea.from_drag(Vector2i(10, 10), Vector2i(11, 11), bounds, 1, 2)
	var bigger: ParkArea = ParkArea.from_drag(Vector2i(10, 10), Vector2i(19, 19), bounds, 1, 2)
	var cfg: Dictionary = ParkRecreation.config()
	assert_fn.call(not cfg.is_empty(), "Park recreation tuning loads")
	park.features.clear()
	bigger.features.clear()
	var base: Dictionary = ParkRecreation.profile(park, cfg)
	var big: Dictionary = ParkRecreation.profile(bigger, cfg)
	assert_fn.call(big["reach"] > base["reach"] and big["capacity"]["children"] > base["capacity"]["children"], "Larger parks provide more reach and recreation")
	park.paths.clear()
	var id: int = park.add_feature("playground", Vector2.ZERO)
	var equipped: Dictionary = ParkRecreation.profile(park, cfg)
	assert_fn.call(id > 0 and equipped["capacity"]["children"] > base["capacity"]["children"], "Playground increases child recreation")
	assert_fn.call(equipped["capacity"]["elderly"] == base["capacity"]["elderly"], "Playground does not add quiet recreation")
	park.upgrade_feature(id)
	assert_fn.call(ParkRecreation.profile(park, cfg)["capacity"]["children"] > equipped["capacity"]["children"], "Upgrades improve recreation capacity")
	park.remove_feature(id)
	assert_fn.call(ParkRecreation.profile(park, cfg) == base, "Removing feature removes benefit")
	assert_fn.call(ParkRecreation.reaches(big, Vector2i(19 + int(big["reach"]), 15)), "Reach is measured from edge")
	assert_fn.call(not ParkRecreation.reaches(big, Vector2i(20 + int(big["reach"]), 15)), "Outside edge reach is excluded")
	var homes: Array[Dictionary] = [
		{"tile": Vector2i(10, 10), "district": "West", "mix": {"children": 80, "adults": 0, "elderly": 0}},
		{"tile": Vector2i(11, 10), "district": "East", "mix": {"children": 80, "adults": 0, "elderly": 0}},
		{"tile": Vector2i(70, 70), "district": "Far", "mix": {"children": 80, "adults": 0, "elderly": 0}},
	]
	var rates: Dictionary = {"children": 0.25, "adults": 0.1, "elderly": 0.25}
	var profiles: Array[Dictionary] = [base]
	var report: Dictionary = ParkRecreation.report(profiles, homes, rates)
	assert_fn.call(is_equal_approx(report["West"]["children"]["served"], 4.0) and is_equal_approx(report["East"]["children"]["served"], 4.0), "Shared capacity is not counted twice")
	assert_fn.call(report["Far"]["children"]["shortfall"] == 1.0, "Unserved district reports full recreation shortfall")
	assert_fn.call(report["Far"]["elderly"]["shortfall"] == 0.0, "No residents means no unmet need")
	profiles = [big, big]
	report = ParkRecreation.report(profiles, homes, rates)
	assert_fn.call(report["West"]["children"]["served"] == 20.0 and report["West"]["children"]["shortfall"] == 0.0, "Overlapping parks cannot over-serve demand")

	# West can use both parks, East can only reach the first. Reserving space for
	# East before sharing the remaining capacity avoids a false shortage.
	var flexible: Dictionary = {"tiles": Rect2i(10, 10, 1, 1), "reach": 3, "capacity": {"children": 20.0, "adults": 0.0, "elderly": 0.0}}
	var local: Dictionary = {"tiles": Rect2i(10, 10, 1, 1), "reach": 0, "capacity": {"children": 20.0, "adults": 0.0, "elderly": 0.0}}
	profiles = [flexible, local]
	report = ParkRecreation.report(profiles, homes, rates)
	assert_fn.call(report["East"]["children"]["served"] == 20.0, "Single-park households get available places instead of false shortage")
	assert_fn.call(report["West"]["children"]["served"] == 20.0, "Households with alternatives still get places")
	profiles.reverse()
	assert_fn.call(ParkRecreation.report(profiles, homes, rates) == report, "Park input order does not change district report")
