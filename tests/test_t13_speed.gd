extends RefCounted
## V3-881 T13: Verify simulation speed at 50,000 and 200,000 population.
## Tests headless simulation step execution on built-out cities.
## Budget: average daily tick under 50 ms for 50k, and under 100 ms for 200k.


static func run(check: Callable) -> void:
	_measure_50k(check)
	_measure_200k(check)


static func _measure_50k(check: Callable) -> void:
	var world: SimWorld = _build_benchmark_city(50, 53000, 24, 60000, 28)
	check.call(world != null, "T13: 50k city built successfully")
	if world == null:
		return
	check.call(world.demand_model.pop_total >= 50000,
		"T13: 50k city reaches target population (%d)" % world.demand_model.pop_total)

	var total_t0: int = Time.get_ticks_usec()
	var worst_tick_ms: float = 0.0
	for d: int in range(30):
		var t0: int = Time.get_ticks_usec()
		world.tick(1)
		var dt_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
		worst_tick_ms = maxf(worst_tick_ms, dt_ms)

	var total_ms: float = float(Time.get_ticks_usec() - total_t0) / 1000.0
	var avg_tick_ms: float = total_ms / 30.0
	print("  [T13 SPEED 50k] 30 ticks in %.1f ms (avg %.2f ms/tick, worst %.2f ms)" % [total_ms, avg_tick_ms, worst_tick_ms])
	check.call(avg_tick_ms < 50.0,
		"T13: 50k pop averages < 50 ms/tick (%.2f ms, worst %.2f ms)" % [avg_tick_ms, worst_tick_ms])
	check.call(world.demand_model.pop_total >= 50000,
		"T13: 50k city sustains >= 50,000 pop after 1 month (%d)" % world.demand_model.pop_total)
	check.call(world.funds > 0 and not world.budget.bankruptcy_triggered,
		"T13: 50k city remains solvent")


static func _measure_200k(check: Callable) -> void:
	var world: SimWorld = _build_benchmark_city(200, 205000, 100, 215000, 105)
	check.call(world != null, "T13: 200k city built successfully")
	if world == null:
		return
	check.call(world.demand_model.pop_total >= 200000,
		"T13: 200k city reaches target population (%d)" % world.demand_model.pop_total)

	var total_t0: int = Time.get_ticks_usec()
	var worst_tick_ms: float = 0.0
	for d: int in range(30):
		var t0: int = Time.get_ticks_usec()
		world.tick(1)
		var dt_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
		worst_tick_ms = maxf(worst_tick_ms, dt_ms)

	var total_ms: float = float(Time.get_ticks_usec() - total_t0) / 1000.0
	var avg_tick_ms: float = total_ms / 30.0
	print("  [T13 SPEED 200k] 30 ticks in %.1f ms (avg %.2f ms/tick, worst %.2f ms)" % [total_ms, avg_tick_ms, worst_tick_ms])
	check.call(avg_tick_ms < 100.0,
		"T13: 200k pop averages < 100 ms/tick (%.2f ms, worst %.2f ms)" % [avg_tick_ms, worst_tick_ms])
	check.call(world.demand_model.pop_total >= 200000,
		"T13: 200k city sustains >= 200,000 pop after 1 month (%d)" % world.demand_model.pop_total)
	check.call(world.funds > 0 and not world.budget.bankruptcy_triggered,
		"T13: 200k city remains solvent")


static func _build_benchmark_city(seed_val: int, target_pop: int, pop_per_lot: int, target_jobs: int, jobs_per_lot: int) -> SimWorld:
	var world: SimWorld = SimWorld.new(seed_val, 256, 256)
	world.milestones.unlock_all()
	world.funds = 50000000
	world.terrain.heights.fill(2.0)
	for x_w: int in range(2, 250):
		for y_w: int in range(2, 5):
			world.terrain.set_corner_height(x_w, y_w, -4.0)
	world.water_bonus_layer = LandValueSystem.build_water_bonus_layer(world.terrain, 40.0, 4)

	# Avenue grid: horizontal lines every 3 tiles, vertical avenues every 28 tiles
	for row_y: int in range(12, 252, 3):
		world.road_graph.place_road_line(Vector2i(10, row_y), Vector2i(248, row_y), "avenue", world.terrain)
	for col_x: int in range(10, 249, 28):
		world.road_graph.place_road_line(Vector2i(col_x, 8), Vector2i(col_x, 249), "avenue", world.terrain)

	# Power and water along perimeter/rivers
	for p_idx: int in range(480):
		var px: int = 2 + (p_idx % 5)
		var py: int = 10 + (p_idx / 5) * 2
		world.utilities.place_utility(Vector2i(px, py), "wind_turbine", world)
		world.utilities.place_utility(Vector2i(px, py), "power_line", world)
	for y_pow: int in range(10, 200):
		world.utilities.place_utility(Vector2i(7, y_pow), "power_line", world)
	for w_idx: int in range(40):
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

	# Police stations beside junctions
	for sy: int in range(13, 245, 9):
		for sx: int in range(11, 244, 28):
			world.services.place_service(Vector2i(sx, sy), "police_station", world)

	# Calibrate density
	for def: Dictionary in world.building_registry.ordered_defs:
		if int(def["density"]) == 1 and int(def.get("residents", 0)) > 0:
			def["residents"] = pop_per_lot
		elif int(def["density"]) == 1 and str(def["zone"]) == "commercial":
			def["jobs"] = jobs_per_lot
	var def_r: Dictionary = world.building_registry.get_def("res_l_t2_2x2")
	var def_c: Dictionary = world.building_registry.get_def("com_l_t2_2x2")

	(world.tuning["limits"] as Dictionary)["homes"] = 2000000.0
	(world.tuning["traffic"] as Dictionary)["load_per_trip"] = 1.0
	var current_pop: int = 0
	var current_jobs: int = 0

	for row_y: int in range(12, 249, 3):
		var strip_idx: int = (row_y - 12) / 3
		var is_res: bool = (strip_idx % 2 == 0)
		if is_res and current_pop >= target_pop:
			is_res = false
		if not is_res and current_jobs >= target_jobs:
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
			if is_res and current_pop < target_pop:
				world.spawn_building(int(lot["id"]), def_r, false)
				current_pop += int(def_r["residents"])
			elif not is_res and current_jobs < target_jobs:
				world.spawn_building(int(lot["id"]), def_c, false)
				current_jobs += int(def_c["jobs"])

	# Clear leftover unbuilt tail lots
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
