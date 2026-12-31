class_name TestGooseCityHistory extends RefCounted
## Tests for sim/city_history.gd: _init, size, record, get_last, _watch, _note, STATS, MAX_MONTHS, MAX_EVENTS.

static func run(assert_fn: Callable) -> void:
	var history: CityHistory = CityHistory.new()
	var world: SimWorld = SimWorld.new(42, 32, 32)

	# _init creates a series for every STATS key.
	assert_fn.call(history.series.has("population"), "CityHistory: series has population key")
	assert_fn.call(history.series.has("funds"), "CityHistory: series has funds key")
	assert_fn.call(history.series.has("rating"), "CityHistory: series has rating key")
	assert_fn.call(history.series.size() == CityHistory.STATS.size(), "CityHistory: one series per STATS key")

	# size() is 0 before any record.
	assert_fn.call(history.size() == 0, "CityHistory: size is 0 before recording")

	# record appends one month of stats.
	history.record(world)
	assert_fn.call(history.size() == 1, "CityHistory: size is 1 after one record")
	assert_fn.call(history.first_month == world.month_count, "CityHistory: first_month set on first record")

	# record appends to every STATS series.
	for key: String in CityHistory.STATS.keys():
		var arr: PackedFloat32Array = history.series.get(key, PackedFloat32Array()) as PackedFloat32Array
		assert_fn.call(arr.size() == 1, "CityHistory: record appends to " + key + " series")

	# get_last returns the recorded values.
	var pop: PackedFloat32Array = history.get_last("population")
	assert_fn.call(pop.size() == 1, "CityHistory: get_last('population') returns 1 value")
	assert_fn.call(pop[0] == world.demand_model.pop_total, "CityHistory: population value matches demand_model")

	# get_last with months limit returns at most that many.
	var few: PackedFloat32Array = history.get_last("population", 1)
	assert_fn.call(few.size() <= 1, "CityHistory: get_last with months limit respects the cap")

	# get_last for an unknown stat returns an empty array.
	var missing: PackedFloat32Array = history.get_last("no_such_stat")
	assert_fn.call(missing.is_empty(), "CityHistory: get_last for unknown stat returns empty array")

	# Record a second month and verify growth.
	history.record(world)
	assert_fn.call(history.size() == 2, "CityHistory: size is 2 after two records")
	var pop2: PackedFloat32Array = history.get_last("population")
	assert_fn.call(pop2.size() == 2, "CityHistory: get_last('population') returns 2 values")

	# _note adds an event for a new key.
	history._note("test_key", "A test event", world.month_count)
	assert_fn.call(history.events.size() == 1, "CityHistory: _note adds one event")
	assert_fn.call(history.events[0]["text"] == "A test event", "CityHistory: event text is stored")

	# _note with the same key does not duplicate.
	history._note("test_key", "Duplicate should be ignored", world.month_count)
	assert_fn.call(history.events.size() == 1, "CityHistory: _note does not duplicate same key")

	# _note with month < 0 is remembered but not added to events.
	history._note("old_news", "Old event without a date", -1)
	assert_fn.call(history.events.size() == 1, "CityHistory: _note with month < 0 adds no event")
	assert_fn.call(history.seen.has("old_news"), "CityHistory: _note with month < 0 still marks key as seen")

	# STATS has expected keys.
	assert_fn.call(CityHistory.STATS.has("population"), "CityHistory: STATS has population")
	assert_fn.call(CityHistory.STATS.has("funds"), "CityHistory: STATS has funds")
	assert_fn.call(CityHistory.STATS.has("crime"), "CityHistory: STATS has crime")

	# MAX_MONTHS and MAX_EVENTS are positive constants.
	assert_fn.call(CityHistory.MAX_MONTHS > 0, "CityHistory: MAX_MONTHS is positive")
	assert_fn.call(CityHistory.MAX_EVENTS > 0, "CityHistory: MAX_EVENTS is positive")


	_test_new_stats_and_legacy_save(assert_fn)


static func _test_new_stats_and_legacy_save(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(77, 32, 32)
	TerrainTools.flatten(w)
	w.road_graph.place_road_line(Vector2i(3, 5), Vector2i(18, 5), "street")
	w.road_graph.rebuild_graph()
	var per_trip: float = float((w.tuning["traffic"] as Dictionary).get("load_per_trip", 1.0))
	for e: Dictionary in w.road_graph.edges:
		w.traffic.edge_volumes[int(e["id"])] = 0.75 * float(e["capacity"]) * w.road_graph.capacity_mult / per_trip
	w.aging.ages[100] = {"children": 15, "adults": 60, "elderly": 25}
	w.civics.rating = 80.0
	w.civics.age_need_shortfalls = {"children": 0.5, "adults": 0.1, "elderly": 0.2}
	w.demand_model.jobs_c = 123
	w.demand_model.jobs_i = 45
	w.demand_model.landmark_jobs = 6
	w.civics.avg_air = 17.0
	w.month_count = 1
	w.history.record(w)
	var expected: float = (15 * w.aging.happiness(80.0, 0.5) + 60 * w.aging.happiness(80.0, 0.1) + 25 * w.aging.happiness(80.0, 0.2)) / 100.0
	assert_fn.call(is_equal_approx(w.history.get_last("happiness")[0], expected), "Happiness history uses the actual resident-weighted age scores")
	assert_fn.call(w.history.get_last("jobs")[0] == 174.0, "Jobs history includes commercial, industrial and landmark jobs")
	assert_fn.call(is_equal_approx(w.history.get_last("traffic")[0], 75.0), "Traffic history records measured road capacity use")
	assert_fn.call(w.history.get_last("air")[0] == 17.0, "Air pollution history retains the actual simulation value")
	var saved: Dictionary = SaveLoad.save_to_dict(w)
	var loaded: SimWorld = SaveLoad.load_from_dict(saved)
	for stat: String in ["population", "funds", "happiness", "jobs", "air", "traffic"]:
		assert_fn.call(loaded.history.get_last(stat) == w.history.get_last(stat), "Saved history retains " + stat)
	var old_series: Dictionary = saved["runtime"]["history"]["series"]
	for stat: String in ["happiness", "jobs", "traffic"]:
		old_series.erase(stat)
	var old: SimWorld = SaveLoad.load_from_dict(saved)
	assert_fn.call(old.history.get_last("happiness").is_empty(), "An older save does not invent past happiness")
	old.month_count = 2
	old.history.record(old)
	assert_fn.call(old.history.size() == 2 and old.history.get_last("happiness").size() == 1 and old.history.first_month_for("happiness") == 2, "New stats begin on their actual first recorded month")
	var panel: GraphPanel = GraphPanel.new()
	panel.setup(old)
	panel.toggle_visible()
	panel.select_stat("traffic")
	assert_fn.call(panel._chart.first_month == 2 and panel._chart.values.size() == 1 and GraphPanel.format_value("traffic", 75.0) == "75.0%", "The traffic chart dates and labels actual data")
	panel.free()
