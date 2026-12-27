class_name TestBorderIsolation
extends RefCounted
## Job 5: Each city stands alone. No smoke, noise, or roads cross a border. Cities in a region only trade.


static func run(assert_fn: Callable) -> void:
	_test_no_smoke_noise_or_roads_cross_border_but_trade_works(assert_fn)


static func _test_no_smoke_noise_or_roads_cross_border_but_trade_works(assert_fn: Callable) -> void:
	var region: RegionMap = RegionMap.new()
	region.generate(7)
	var land: RegionLand = RegionLand.new(7)

	# Find two adjacent plots (A west of B).
	var a: int = -1
	var b: int = -1
	for p: Dictionary in region.plots:
		var id: int = int(p["id"])
		for nb: Dictionary in region.neighbours_of(id):
			if str(nb["side"]) == "east" and region.plot_dims(id).y == region.plot_dims(int(nb["id"])).y:
				a = id
				b = int(nb["id"])
				break
		if a >= 0:
			break
	assert_fn.call(a >= 0 and b >= 0, "BorderIsolation: found two side-by-side region plots")
	if a < 0 or b < 0:
		return

	# Build City A with heavy smoke, a road, a power line, and a water pipe touching the east border, plus spare power to trade.
	var da: Vector2i = region.plot_dims(a)
	var city_a: SimWorld = SimWorld.new(101, da.x, da.y)
	land.apply(city_a, region.plot_origin(a))
	city_a.wide.land_from_region = true
	city_a.wide.region_seed = region.seed_value
	city_a.wide.plot_id = a
	city_a.milestones.unlock_all()
	city_a.funds = 2000000
	for x: int in range(da.x - 16, da.x + 1):
		for y: int in range(36, 48):
			city_a.terrain.set_corner_height(x, y, 3.0)
	city_a.command_bus.place_road(Vector2i(da.x - 12, 40), Vector2i(da.x - 1, 40), "road")
	city_a.utilities.place_utility(Vector2i(da.x - 1, 43), "power_line", city_a)
	city_a.utilities.place_utility(Vector2i(da.x - 1, 44), "water_pipe", city_a)
	city_a.utilities.place_utility(Vector2i(da.x - 10, 42), "coal_plant", city_a)
	city_a.pollution_air_layer.fill(85.0)
	city_a.civics.measure(city_a)
	region.record_world(city_a, "user://iso_a.city")

	# Now load City B next door and apply region state.
	var db: Vector2i = region.plot_dims(b)
	var city_b: SimWorld = SimWorld.new(102, db.x, db.y)
	land.apply(city_b, region.plot_origin(b))
	city_b.wide.land_from_region = true
	city_b.wide.region_seed = region.seed_value
	city_b.wide.plot_id = b
	city_b.wide.air_drift = 2.5 # simulate an older save that had air_drift set
	var roads_before: int = city_b.road_graph.road_tiles.size()
	region.apply_to_world(city_b)
	city_b.civics.measure(city_b)

	# 1. No smoke crosses the border.
	assert_fn.call(is_zero_approx(city_b.wide.air_drift), "BorderIsolation: air_drift is zero (no smoke crosses border)")
	assert_fn.call(is_zero_approx(city_b.civics.avg_air), "BorderIsolation: clean city B has zero air pollution despite smoky neighbour A")

	# 2. No noise crosses the border.
	city_b.noise_pollution.step(city_b)
	var max_noise: float = 0.0
	for v: float in city_b.noise_pollution.layer.raw_floats():
		max_noise = maxf(max_noise, v)
	assert_fn.call(is_zero_approx(max_noise), "BorderIsolation: empty city B has zero noise from neighbour A")

	# 3. No roads, power lines, or water pipes cross the border.
	assert_fn.call(city_b.road_graph.road_tiles.size() == roads_before, "BorderIsolation: no road stubs are stamped across border into city B")
	assert_fn.call(int(city_b.utilities.power_lines.get_value(0, 43)) == 0, "BorderIsolation: no power line crosses border into city B")
	assert_fn.call(int(city_b.utilities.water_pipes.get_value(0, 44)) == 0, "BorderIsolation: no water pipe crosses border into city B")

	# 4. Trade still works across the region.
	var west_supply: Dictionary = city_b.wide.neighbour_supply.get("west", {}) as Dictionary
	assert_fn.call(int(west_supply.get("power", 0)) > 0, "BorderIsolation: neighbour A's spare power is still available to trade")
	assert_fn.call(not city_b.wide.market_capacity.is_empty() or not city_b.wide.region_demand.is_empty(), "BorderIsolation: regional trade markets still apply")
