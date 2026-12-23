class_name TestCityOptions
extends RefCounted
## The switches of a city: what they change, and that they are saved.


static func run(assert_fn: Callable) -> void:
	_deposits(assert_fn)
	_small_streets(assert_fn)
	_all_options(assert_fn)
	_future(assert_fn)


static func _deposits(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(9, 64, 64)
	w.terrain.heights.fill(2.0)
	w.funds = 500000
	w.milestones.unlock_all()
	w.command_bus.place_road(Vector2i(5, 20), Vector2i(50, 20), "road")
	w.deposits.paint("coal", Vector2i(20, 24), 8, 150.0)
	assert_fn.call(w.command_bus.place_service(Vector2i(20, 21), "coal_mine"), "Options: a mine stands on coal")
	var start: int = w.deposits.total("coal")
	w.options.resources_run_out = false
	w.tick(w.ticks_per_month * 4)
	assert_fn.call(w.deposits.total("coal") == start and int(w.deposits.made_last["coal"]) > 0, "Options: with running out off, the mine works and the ground stays full")
	var copy: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(w))
	assert_fn.call(not copy.options.resources_run_out, "Options: the switch is saved")
	w.options.resources_run_out = true
	w.deposits.set_sell_mode("coal", "all")
	w.tick(w.ticks_per_month * 4)
	var used: int = w.deposits.total("coal")
	assert_fn.call(used < start, "Options: with running out on, the ground empties (%d of %d)" % [used, start])
	var fresh: SimWorld = SimWorld.new(9, 64, 64)
	fresh.terrain.heights.fill(2.0)
	var natural: int = fresh.deposits.total("oil")
	w.deposits.paint("oil", Vector2i(32, 32), 60, -255.0)
	w.deposits.refill()
	assert_fn.call(w.deposits.total("oil") == natural and w.deposits.total("coal") >= used, "Options: refilling brings back what the ground held (%d)" % natural)
	assert_fn.call(not ResourceSystem.runs_out(w, "farmland"), "Options: fields never run out")


static func _small_streets(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(9, 64, 64)
	w.terrain.heights.fill(2.0)
	w.funds = 500000
	assert_fn.call(w.options.small_streets, "Options: small streets are on in a new city")
	# Painted before any road came, then the player switched the streets off.
	w.command_bus.zone_area(Rect2i(10, 21, 20, 12), Zones.Type.RESIDENTIAL_LOW, true)
	w.options.small_streets = false
	w.command_bus.place_road(Vector2i(5, 20), Vector2i(50, 20), "road")
	var edges: int = w.road_graph.edges.size()
	assert_fn.call(w.road_graph.edges.size() == 1 and w.wide.waiting_zones.size() == 1, "Options: a waiting zone gets no streets while they are off")
	w.options.small_streets = true
	w.command_bus.place_road(Vector2i(5, 40), Vector2i(8, 40), "road")
	assert_fn.call(w.road_graph.edges.size() > edges + 1 and w.wide.waiting_zones.is_empty(), "Options: and gets them after switching on again")


static func _all_options(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(9, 64, 64)
	assert_fn.call(CityOptions.read(w) == CityOptions.DEFAULTS, "Options: a new city has exactly the values the first page shows")
	var other: Dictionary = {"growth": 2, "future": "never", "computer_towns": true, "disasters": 2, "weather": false, "resources_run_out": false, "small_streets": false, "can_resign": false, "unlimited_money": true}
	assert_fn.call(other.keys() == CityOptions.DEFAULTS.keys(), "Options: this test covers every option")
	CityOptions.apply(w, other)
	assert_fn.call(CityOptions.read(w) == other, "Options: every option can be changed")
	var back: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(w))
	assert_fn.call(CityOptions.read(back) == other, "Options: and every one is saved")
	assert_fn.call(not back.wide.weather.enabled and back.wide.weather.state == WeatherSystem.State.CLEAR, "Options: weather off means clear")
	var sizes: Array[int] = []
	w.terrain.heights.fill(2.0)
	w.command_bus.place_road(Vector2i(5, 20), Vector2i(50, 20), "road")
	w.command_bus.zone_area(Rect2i(5, 21, 40, 2), Zones.Type.RESIDENTIAL_LOW, false)
	for speed: int in range(3):
		w.options.growth = speed
		sizes.append(GrowthSystem.pick_lots(w).size())
	assert_fn.call(sizes[0] > 0 and sizes[0] < sizes[1] and sizes[2] == sizes[1] * 2, "Options: slow tries fewer plots a month, fast more (%s)" % str(sizes))


static func _future(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(9, 64, 64)
	for item: Dictionary in BottomToolbar.ITEMS["future"] as Array:
		assert_fn.call(CityOptions.FUTURE_KEYS.has(str(item.get("service", item.get("transit", "")))), "Options: %s counts as futuristic" % str(item["label"]))
	assert_fn.call(not w.milestones.is_unlocked("fusion_plant"), "Options: futuristic buildings start locked")
	CityOptions.set_value(w, "future", "now")
	assert_fn.call(w.milestones.is_unlocked("fusion_plant") and not w.milestones.is_unlocked("nuclear_plant"), "Options: open from the start, and nothing else with them")
	CityOptions.set_value(w, "future", "never")
	w.milestones.evaluate(100000)
	assert_fn.call(not w.milestones.is_unlocked("skyspire") and w.milestones.is_unlocked("nuclear_plant"), "Options: never means never, however big the city")
	w.cheats.unlock_everything(w)
	assert_fn.call(w.milestones.is_unlocked("skyspire"), "Options: the cheat that unlocks everything wins")
