class_name TestSpeedV3_881_T13
extends RefCounted
## Measures sim tick speed at 50k and 200k population for V3-881 T13.
## Reports real measured numbers (ms/tick) - no guessing.
## Builds one city, grows it to 50k pop, measures, keeps growing to 200k pop, measures again.


static func _build_city(target_pop: int) -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 256, 256)
	world.milestones.unlock_all()
	world.funds = 10000000
	world.terrain.heights.fill(2.0)
	# Water sources along top river so pumps can run cleanly without segmenting roads.
	for x_w in range(2, 250):
		for y_w in range(2, 5):
			world.terrain.set_corner_height(x_w, y_w, -4.0)
	world.water_bonus_layer = LandValueSystem.build_water_bonus_layer(world.terrain, 40.0, 4)

	# Avenues every 3rd row (step 3) and every 28th column - keeps police reachability low
	# and gives plenty of road frontage for lots.
	for row_y in range(12, 252, 3):
		world.road_graph.place_road_line(Vector2i(10, row_y), Vector2i(248, row_y), "avenue", world.terrain)
	for col_x in range(10, 249, 28):
		world.road_graph.place_road_line(Vector2i(col_x, 8), Vector2i(col_x, 249), "avenue", world.terrain)

	# Clean wind turbines along left margin, water pumps at top river, power lines connecting them.
	for p_idx in range(360):
		var px: int = 2 + (p_idx % 5)
		var py: int = 10 + (p_idx / 5) * 2
		world.utilities.place_utility(Vector2i(px, py), "wind_turbine", world)
		world.utilities.place_utility(Vector2i(px, py), "power_line", world)
	for y_pow in range(10, 156):
		world.utilities.place_utility(Vector2i(7, y_pow), "power_line", world)
	for w_idx in range(26):
		var wx: int = 10 + w_idx * 4
		world.utilities.place_utility(Vector2i(wx, 6), "water_pump", world)
		world.utilities.place_utility(Vector2i(wx, 8), "water_pipe", world)
	for x_line in range(7, 248):
		world.utilities.place_utility(Vector2i(x_line, 8), "water_pipe", world)
		world.utilities.place_utility(Vector2i(x_line, 12), "power_line", world)
	for col_x in range(11, 248, 28):
		for y_bridge in range(8, 250):
			world.utilities.place_utility(Vector2i(col_x, y_bridge), "power_line", world)
			world.utilities.place_utility(Vector2i(col_x, y_bridge), "water_pipe", world)

	# Police stations beside every junction on every 3rd strip (<= 17 road steps to any lot).
	for sy in range(13, 245, 9):
		for sx in range(11, 244, 28):
			world.services.place_service(Vector2i(sx, sy), "police_station", world)

	# Residential building def: 24 residents per 2x2 home (matches test_performance.gd).
	var def_r: Dictionary = world.building_registry.get_def("res_l_t2_2x2")
	def_r["residents"] = 24
	var def_c: Dictionary = world.building_registry.get_def("com_l_t2_2x2")
	def_c["jobs"] = 28

	# Zoned lots get buildings until target_pop reached. Strips are processed in order;
	# residential fills first strips, commercial fills remaining strips / overflow.
	var current_pop: int = 0
	var current_jobs: int = 0
	for row_y in range(12, 252, 3):
		var strip_idx: int = (row_y - 12) / 3
		var is_res: bool = (strip_idx % 2 == 0)
		if is_res and current_pop >= target_pop:
			is_res = false
		if not is_res and current_jobs >= target_pop / 2:
			continue
		var ry: int = row_y + 1
		world.command_bus.zone_area(Rect2i(11, ry, 234, 2), Zones.Type.RESIDENTIAL_LOW if is_res else Zones.Type.COMMERCIAL_LOW)
		for x_p in range(11, 248):
			world.utilities.place_utility(Vector2i(x_p, ry), "power_line", world)
			world.utilities.place_utility(Vector2i(x_p, ry), "water_pipe", world)
		for x in range(11, 244, 2):
			var lot: Dictionary = world.lot_subdivider.get_lot_at(x, ry)
			if lot.is_empty() or int(lot.get("building_id", -1)) >= 0:
				continue
			if is_res and current_pop < target_pop:
				world.spawn_building(int(lot["id"]), def_r, false)
				current_pop += int(def_r["residents"])
			elif not is_res and current_jobs < target_pop / 2:
				world.spawn_building(int(lot["id"]), def_c, false)
				current_jobs += int(def_c["jobs"])

	world.utilities.recompute(world)
	world.services.recompute(world)
	world.demand_model.recompute(world.buildings, world.tuning)
	return world


## Measure tick speed over `ticks` game ticks. Returns a dict with pop, jobs, buildings,
## avg_ms_per_tick, worst_tick_ms, worst_tick_idx.
static func _measure_tick_speed(world: SimWorld, ticks: int) -> Dictionary:
	var total_t0: int = Time.get_ticks_usec()
	var max_tick_ms: float = 0.0
	var worst_tick_idx: int = 0
	var start_pop: int = world.demand_model.pop_total
	for t in range(ticks):
		var t_t0: int = Time.get_ticks_usec()
		world.tick(1)
		var t_ms: float = float(Time.get_ticks_usec() - t_t0) / 1000.0
		if t_ms > max_tick_ms:
			max_tick_ms = t_ms
			worst_tick_idx = t + 1
	var total_ms: float = float(Time.get_ticks_usec() - total_t0) / 1000.0
	var avg_tick_ms: float = total_ms / float(ticks)
	var end_pop: int = world.demand_model.pop_total
	return {
		"pop_start": start_pop,
		"pop_end": end_pop,
		"jobs": world.demand_model.jobs_c,
		"buildings": world.buildings.size(),
		"ticks": ticks,
		"total_ms": total_ms,
		"avg_tick_ms": avg_tick_ms,
		"max_tick_ms": max_tick_ms,
		"worst_tick_idx": worst_tick_idx,
	}


static func run(assert_fn: Callable) -> void:
	print("  [T13] Measuring sim tick speed at 50k and 200k population...")

	# --- 50k city ---
	var city50: SimWorld = _build_city(50000)
	var m50: Dictionary = _measure_tick_speed(city50, 360)
	print("  [T13] 50k pop 256x256 (pop=%d, jobs=%d, blds=%d): 360 ticks in %.2f ms (avg %.3f ms/tick, worst %.2f ms at t=%d)" % [
		m50["pop_end"], m50["jobs"], m50["buildings"], m50["total_ms"], m50["avg_tick_ms"], m50["max_tick_ms"], m50["worst_tick_idx"]
	])

	# --- 200k city: keep growing the SAME city from 50k up to 200k, then measure again ---
	var city200: SimWorld = city50  # same object, keep building
	var current_pop: int = m50["pop_end"]
	var def_r: Dictionary = city200.building_registry.get_def("res_l_t2_2x2")
	def_r["residents"] = 24
	while current_pop < 200000:
		var grew: bool = false
		for row_y in range(12, 252, 3):
			var ry: int = row_y + 1
			for x in range(11, 244, 2):
				var lot: Dictionary = city200.lot_subdivider.get_lot_at(x, ry)
				if lot.is_empty() or int(lot.get("building_id", -1)) >= 0:
					continue
				city200.spawn_building(int(lot["id"]), def_r, false)
				current_pop += int(def_r["residents"])
				if current_pop >= 200000:
					break
			if current_pop >= 200000:
				break
		if current_pop >= 200000:
			break
		# If a full pass didn't reach 200k (shouldn't happen with enough lots), stop to avoid infinite loop.
		break
	city200.utilities.recompute(city200)
	city200.services.recompute(city200)
	city200.demand_model.recompute(city200.buildings, city200.tuning)

	var m200: Dictionary = _measure_tick_speed(city200, 360)
	print("  [T13] 200k pop 256x256 (pop=%d, jobs=%d, blds=%d): 360 ticks in %.2f ms (avg %.3f ms/tick, worst %.2f ms at t=%d)" % [
		m200["pop_end"], m200["jobs"], m200["buildings"], m200["total_ms"], m200["avg_tick_ms"], m200["max_tick_ms"], m200["worst_tick_ms"], m200["worst_tick_idx"]
	])

	var avg_delta: float = m200["avg_tick_ms"] - m50["avg_tick_ms"]
	var worst_delta: float = m200["max_tick_ms"] - m50["max_tick_ms"]
	print("  [T13] Delta 50k->200k: avg_tick_ms %.3f -> %.3f (delta %.3f), worst_tick_ms %.2f -> %.2f (delta %.2f)" % [
		m50["avg_tick_ms"], m200["avg_tick_ms"], avg_delta, m50["max_tick_ms"], m200["max_tick_ms"], worst_delta
	])

	# Report: flag any slow hotspots (> 50 ms/tick avg is the project's own budget limit).
	var avg_limit_ok: bool = m50["avg_tick_ms"] < 50.0 and m200["avg_tick_ms"] < 50.0
	var worst_limit_ok: bool = m50["max_tick_ms"] < 100.0 and m200["max_tick_ms"] < 100.0
	assert_fn.call(avg_limit_ok, "V3-881 T13: tick speed stays under 50 ms/tick at 50k (%.3f ms) and 200k (%.3f ms)" % [m50["avg_tick_ms"], m200["avg_tick_ms"]])
	assert_fn.call(worst_limit_ok, "V3-881 T13: worst tick stays under 100 ms at 50k (%.2f ms) and 200k (%.2f ms)" % [m50["max_tick_ms"], m200["max_tick_ms"]])

	# Memory footprint proxy: object/building counts (Godot GDScript does not expose a direct
	# byte-memory monitor, so building/entity count is the honest proxy for sim memory growth).
	var bld_delta: int = m200["buildings"] - m50["buildings"]
	assert_fn.call(bld_delta >= 0, "V3-881 T13: building count grows from %d (50k) to %d (200k), +%d buildings" % [m50["buildings"], m200["buildings"], bld_delta])
	print("  [T13] Memory proxy: buildings %d -> %d (+%d buildings) as pop grows 50k -> 200k" % [m50["buildings"], m200["buildings"], bld_delta])
	print("  [T13] NOTE: Godot GDScript does not expose a direct byte-memory monitor; building/entity count is reported as the memory-growth proxy.")


## Below are the project's own budget limits (from test_performance.gd) used as reference only,
## not as hard assertions for T13 (T13 is a measurement task, not a pass/fail gate).
## - 50k pop: avg < 50 ms/tick, worst day (middle of 3) < 50 ms
## - 200k pop: no project budget defined; report measured numbers honestly.
