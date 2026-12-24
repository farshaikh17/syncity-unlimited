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

