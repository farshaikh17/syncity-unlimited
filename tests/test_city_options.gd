class_name TestCityOptions
extends RefCounted
## The switches of a city: what they change, and that they are saved.


static func run(assert_fn: Callable) -> void:
	_deposits(assert_fn)
	_small_streets(assert_fn)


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
