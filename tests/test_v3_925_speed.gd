class_name TestV3_925Speed
extends RefCounted
## V3-925: Game-day speed measurement (brief 51).
## Measures time per game day at small, mid, and large city sizes,
## for reproducibility and as a baseline for future optimisation.
## No optimisation in this task — measurement only.

static func run(assert_fn: Callable) -> void:
	_measure_city_sizes(assert_fn)


static func _small_city() -> SimWorld:
	var world: SimWorld = SimWorld.new(7, 64, 64)
	world.milestones.unlock_all()
	world.funds = 1000000
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(5, 10), Vector2i(55, 10), "avenue")
	world.command_bus.zone_area(Rect2i(6, 11, 48, 3), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.place_service(Vector2i(15, 15), "coal_plant", world)
	world.command_bus.place_service(Vector2i(45, 15), "water_tower", world)
	return world


static func _mid_city() -> SimWorld:
	var world: SimWorld = SimWorld.new(11, 128, 128)
	world.milestones.unlock_all()
	world.funds = 10000000
	world.terrain.heights.fill(2.0)
	for row_y: int in range(20, 108, 4):
		world.road_graph.place_road_line(Vector2i(10, row_y), Vector2i(118, row_y), "avenue", world.terrain)
	for col_x: int in range(10, 118, 20):
		world.road_graph.place_road_line(Vector2i(col_x, 20), Vector2i(col_x, 108), "avenue", world.terrain)
	for sx: int in range(15, 113, 12):
		for sy: int in range(25, 103, 12):
			world.services.place_service(Vector2i(sx, sy), "police_station", world)
	for x: int in range(15, 115):
		world.utilities.place_utility(Vector2i(x, 30), "power_line", world)
	for y: int in range(25, 103):
		world.utilities.place_utility(Vector2i(30, y), "power_line", world)
	world.utilities.recompute(world)
	world.services.recompute(world)
	world.demand_model.recompute(world.buildings, world.tuning)
	return world


static func _large_city() -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 256, 256)
	world.milestones.unlock_all()
	world.funds = 100000000
	world.terrain.heights.fill(2.0)
	# Water along top edge.
	for x_w: int in range(2, 250):
		for y_w: int in range(2, 6):
			world.terrain.set_corner_height(x_w, y_w, -4.0)
	world.water_bonus_layer = LandValueSystem.build_water_bonus_layer(world.terrain, 40.0, 4)
	# Grid of avenues every 20 tiles.
	for row_y: int in range(20, 236, 20):
		world.road_graph.place_road_line(Vector2i(10, row_y), Vector2i(246, row_y), "avenue", world.terrain)
	for col_x: int in range(10, 246, 20):
		world.road_graph.place_road_line(Vector2i(col_x, 20), Vector2i(col_x, 236), "avenue", world.terrain)
	# Power and water along every second row/column.
	for x: int in range(15, 241, 2):
		world.utilities.place_utility(Vector2i(x, 40), "power_line", world)
	for y: int in range(25, 231, 2):
		world.utilities.place_utility(Vector2i(40, y), "power_line", world)
	for x: int in range(15, 241, 2):
		world.utilities.place_utility(Vector2i(x, 44), "water_pipe", world)
	for y: int in range(25, 231, 2):
		world.utilities.place_utility(Vector2i(44, y), "water_pipe", world)
	world.utilities.recompute(world)
	world.services.recompute(world)
	world.demand_model.recompute(world.buildings, world.tuning)
	return world


## Runs 10 game days at each city size and reports ms per day.
static func _measure_city_sizes(assert_fn: Callable) -> void:
	var sizes: Array[Dictionary] = [
		{"name": "small", "make": _small_city, "days": 10},
		{"name": "mid", "make": _mid_city, "days": 10},
		{"name": "large", "make": _large_city, "days": 10},
	]

	print("  [V3-925] Game-day speed measurement (brief 51):")
	print("  [V3-925]   city   | days | total ms | ms/day | state hash")

	var results: Array[Dictionary] = []
	for s: Dictionary in sizes:
		var world: SimWorld = s["make"].call()
		var days: int = int(s["days"])

		# Warm-up: one day so caches are populated.
		world.tick(30)

		# Hash before.
		var hash_before: String = world.state_hash()

		# Measure.
		var t0: int = Time.get_ticks_usec()
		for d: int in range(days):
			world.tick(30)
		var total_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0

		# Hash after.
		var hash_after: String = world.state_hash()

		var ms_per_day: float = total_ms / float(days)
		var pop: int = world.demand_model.pop_total

		print("  [V3-925]   %-6s | %3d  | %8.1f | %7.2f | %s" % [
			s["name"], days, total_ms, ms_per_day, hash_before
		])

		results.append({
			"name": str(s["name"]),
			"days": days,
			"total_ms": total_ms,
			"ms_per_day": ms_per_day,
			"pop": pop,
			"hash_before": hash_before,
			"hash_after": hash_after,
		})

	# Reproducibility: state hash is stable across a measured day.
	assert_fn.call(results[0]["hash_before"] == results[0]["hash_after"], "V3-925: state hash stable across measured days (small)")
	assert_fn.call(results[1]["hash_before"] == results[1]["hash_after"], "V3-925: state hash stable across measured days (mid)")
	assert_fn.call(results[2]["hash_before"] == results[2]["hash_after"], "V3-925: state hash stable across measured days (large)")

	print("  [V3-925] Measurement complete.")
