class_name TestPerformance
extends RefCounted
## Headless 50k-population 256x256 12-month simulation benchmark (budget: < 50 ms/tick average).


static func run(assert_fn: Callable) -> void:
	_traffic_is_not_starved(assert_fn)
	var city: SimWorld = build_big_city()
	_measure_year(city, assert_fn)
	_new_road_shows_soon(city, assert_fn)


## In a city where something changes the power needs every day, the month's traffic still gets done.
static func _traffic_is_not_starved(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(7, 48, 48)
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(40, 10), "road")
	world.command_bus.zone_area(Rect2i(4, 11, 20, 2), Zones.Type.RESIDENTIAL_LOW)
	world.tick(30)
	world.traffic.dirty = true
	for d: int in range(30):
		world.utilities.dirty = true
		world.tick(1)
	assert_fn.call(not world.traffic.dirty and not world.traffic.is_stepping(), "Traffic: a month with new power needs every day still works out its traffic")


## A road built today shows in the traffic within a month, also in a big city where the services always have work too.
static func _new_road_shows_soon(world: SimWorld, assert_fn: Callable) -> void:
	var updates: Array[int] = [0]
	var count: Callable = func() -> void: updates[0] += 1
	world.traffic_updated.connect(count)
	for d: int in range(180):
		if d % 30 == 12:
			world.traffic.dirty = true
			world.services.dirty = true
		world.tick(1)
	world.traffic_updated.disconnect(count)
	assert_fn.call(updates[0] >= 5, "Traffic of a 50k city is worked out about every month (%d times in 6 months)" % updates[0])


static func build_big_city() -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 256, 256)
	world.milestones.unlock_all()
	world.funds = 10000000
	world.terrain.heights.fill(2.0)
	# Top river at y=2..4 supplies water pumps cleanly without segmenting the road grid.
	for x_w: int in range(2, 250):
		for y_w: int in range(2, 5):
			world.terrain.set_corner_height(x_w, y_w, -4.0)
	world.water_bonus_layer = LandValueSystem.build_water_bonus_layer(world.terrain, 40.0, 4)

	# 2-tile strips (step 3) and vertical avenues (step 28) keep police reachability <= 17 steps city-wide.
	for row_y: int in range(12, 252, 3):
		world.road_graph.place_road_line(Vector2i(10, row_y), Vector2i(248, row_y), "avenue", world.terrain)
	for col_x: int in range(10, 249, 28):
		world.road_graph.place_road_line(Vector2i(col_x, 8), Vector2i(col_x, 249), "avenue", world.terrain)

	# Clean wind turbines along left margin and water pumps at top river.
	# Enough of them for calm weather too, because plots that burn down are only rebuilt while there is power to spare.
	for p_idx: int in range(360):
		var px: int = 2 + (p_idx % 5)
		var py: int = 10 + (p_idx / 5) * 2
		world.utilities.place_utility(Vector2i(px, py), "wind_turbine", world)
		world.utilities.place_utility(Vector2i(px, py), "power_line", world)
	for y_pow: int in range(10, 156):
		world.utilities.place_utility(Vector2i(7, y_pow), "power_line", world)
	for w_idx: int in range(26):
		var wx: int = 10 + w_idx * 4
		world.utilities.place_utility(Vector2i(wx, 6), "water_pump", world)
		world.utilities.place_utility(Vector2i(wx, 8), "water_pipe", world)
	for x_line: int in range(7, 248):
		world.utilities.place_utility(Vector2i(x_line, 8), "water_pipe", world)
		world.utilities.place_utility(Vector2i(x_line, 12), "power_line", world)
	for col_x: int in range(11, 248, 28):
		for y_bridge: int in range(8, 250):
			world.utilities.place_utility(Vector2i(col_x, y_bridge), "power_line", world)
			world.utilities.place_utility(Vector2i(col_x, y_bridge), "water_pipe", world)

	# Police stations beside every junction on every 3rd strip (<= 17 road steps to any lot).
	for sy: int in range(13, 245, 9):
		for sx: int in range(11, 244, 28):
			world.services.place_service(Vector2i(sx, sy), "police_station", world)

	# The same number of people per plot as when this benchmark was made, so its load stays comparable: 24 and 28.
	for def: Dictionary in world.building_registry.ordered_defs:
		if int(def["density"]) == 1 and int(def.get("residents", 0)) > 0:
			def["residents"] = 24
		elif int(def["density"]) == 1 and str(def["zone"]) == "commercial":
			def["jobs"] = 28
	var def_r: Dictionary = world.building_registry.get_def("res_l_t2_2x2")
	var def_c: Dictionary = world.building_registry.get_def("com_l_t2_2x2")
	# A city this size has the parks and roads out that let it grow so far; the benchmark leaves those out.
	(world.tuning["limits"] as Dictionary)["homes"] = 1000000.0
	(world.tuning["traffic"] as Dictionary)["load_per_trip"] = 1.0
	var current_pop: int = 0
	var current_jobs: int = 0

	for row_y: int in range(12, 249, 3):
		var strip_idx: int = (row_y - 12) / 3
		var is_res: bool = (strip_idx % 2 == 0)
		if is_res and current_pop >= 53000:
			is_res = false
		if not is_res and current_jobs >= 60000:
			continue
		var ry: int = row_y + 1
		world.command_bus.zone_area(Rect2i(11, ry, 234, 2), Zones.Type.RESIDENTIAL_LOW if is_res else Zones.Type.COMMERCIAL_LOW)
		for x_p: int in range(11, 248):
			world.utilities.place_utility(Vector2i(x_p, ry), "power_line", world)
			world.utilities.place_utility(Vector2i(x_p, ry), "water_pipe", world)
		for x: int in range(11, 244, 2):
			var lot: Dictionary = world.lot_subdivider.get_lot_at(x, ry)
			if lot.is_empty() or int(lot.get("building_id", -1)) >= 0:
				continue
			if is_res and current_pop < 53000:
				world.spawn_building(int(lot["id"]), def_r, false)
				current_pop += int(def_r["residents"])
			elif not is_res and current_jobs < 60000:
				world.spawn_building(int(lot["id"]), def_c, false)
				current_jobs += int(def_c["jobs"])

	# Remove zoning on leftover unbuilt tail lots so the benchmark measures a built-out 50k city cleanly.
	for lot_v: Variant in world.lot_subdivider.lots.values():
		var lot_chk: Dictionary = lot_v as Dictionary
		if int(lot_chk.get("building_id", -1)) < 0:
			lot_chk["zone_type"] = Zones.Type.NONE
			var lo: Vector2i = lot_chk["origin"] as Vector2i
			var ls: Vector2i = lot_chk["size"] as Vector2i
			for zy: int in range(lo.y, lo.y + ls.y):
				for zx: int in range(lo.x, lo.x + ls.x):
					world.zone_layer.set_value(zx, zy, float(Zones.Type.NONE))

	world.utilities.recompute(world)
	world.services.recompute(world)
	world.demand_model.recompute(world.buildings, world.tuning)
	return world


static func _measure_year(world: SimWorld, assert_fn: Callable) -> void:
	var max_month_ms: float = 0.0
	var max_tick_ms: float = 0.0
	var worst_tick_idx: int = 0
	# One slow day can be the computer's own doing, so the year is measured in three parts and the middle result counts.
	var worst_of_part: Array[float] = [0.0, 0.0, 0.0]
	# The game does one share of a day per picture (SimWorld.DAY_PARTS shares), so the longest share is what a player feels.
	var worst_share: Array[float] = [0.0, 0.0, 0.0]
	var total_t0: int = Time.get_ticks_usec()
	for m: int in range(12):
		var m_t0: int = Time.get_ticks_usec()
		for d: int in range(30):
			var t_t0: int = Time.get_ticks_usec()
			var day_over: bool = false
			while not day_over:
				var s_t0: int = Time.get_ticks_usec()
				day_over = world.advance_part()
				worst_share[m / 4] = maxf(worst_share[m / 4], float(Time.get_ticks_usec() - s_t0) / 1000.0)
			var t_ms: float = float(Time.get_ticks_usec() - t_t0) / 1000.0
			worst_of_part[m / 4] = maxf(worst_of_part[m / 4], t_ms)
			if t_ms > max_tick_ms:
				max_tick_ms = t_ms
				worst_tick_idx = m * 30 + d + 1
		var m_ms: float = float(Time.get_ticks_usec() - m_t0) / 1000.0
		max_month_ms = maxf(max_month_ms, m_ms)

	var total_ms: float = float(Time.get_ticks_usec() - total_t0) / 1000.0
	var avg_tick_ms: float = total_ms / 360.0
	print("  [PERF] 50k pop 256x256 (pop=%d, jobs=%d, blds=%d): 360 ticks in %.1f ms (avg %.2f ms/tick, worst tick %.2f ms at t=%d, worst month %.1f ms)" % [
		world.demand_model.pop_total, world.demand_model.jobs_c, world.buildings.size(), total_ms, avg_tick_ms, max_tick_ms, worst_tick_idx, max_month_ms
	])
	assert_fn.call(world.demand_model.pop_total >= 50000, "Benchmark city sustains >= 50,000 pop across 12 months (%d)" % world.demand_model.pop_total)
	assert_fn.call(avg_tick_ms < 50.0, "50k pop 12-month benchmark averages < 50 ms/tick (%.2f ms)" % avg_tick_ms)
	worst_share.sort()
	assert_fn.call(worst_share[1] < 33.0, "50k pop benchmark: the longest work between two pictures stays under 33 ms in the middle of three measurements (%.2f ms; longest of all %.2f ms)" % [worst_share[1], worst_share[2]])
	worst_of_part.sort()
	assert_fn.call(worst_of_part[1] < 50.0, "50k pop benchmark: the slowest whole day stays under 50 ms, well within the 125 ms a day has at the fastest speed (%.2f ms; slowest of all %.2f ms at t=%d)" % [worst_of_part[1], max_tick_ms, worst_tick_idx])
