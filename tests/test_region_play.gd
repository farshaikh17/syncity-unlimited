class_name TestRegionPlay
extends RefCounted
## A player's evening in the region: found two cities next to each other, join them with a road, trade, bring in visitors,
## save, load, switch back and forth, and let years go by. Nothing may break or be lost on the way.


static func _city(region: RegionMap, land: RegionLand, plot: int, seed_value: int) -> SimWorld:
	var dims: Vector2i = region.plot_dims(plot)
	var w: SimWorld = SimWorld.new(seed_value, dims.x, dims.y)
	land.apply(w, region.plot_origin(plot))
	w.wide.land_from_region = true
	w.wide.region_seed = region.seed_value
	w.wide.plot_id = plot
	w.milestones.unlock_all()
	w.funds = 2000000
	return w


static func run(assert_fn: Callable) -> void:
	var region: RegionMap = RegionMap.new()
	region.generate(7)
	var land: RegionLand = RegionLand.new(7)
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
	assert_fn.call(a >= 0, "Region play: two plots side by side")
	if a < 0:
		return
	var city_a: SimWorld = _city(region, land, a, 31)
	var da: Vector2i = region.plot_dims(a)
	# Flat ground and a road to the east edge, a power line and a pipe next to it.
	for x: int in range(da.x - 30, da.x + 1):
		for y: int in range(34, 46):
			city_a.terrain.set_corner_height(x, y, 3.0)
	city_a.command_bus.place_road(Vector2i(da.x - 30, 40), Vector2i(da.x - 1, 40), "road")
	for x: int in range(da.x - 30, da.x):
		city_a.utilities.place_utility(Vector2i(x, 43), "power_line", city_a)
	city_a.neighbours.refresh_connections(city_a)
	assert_fn.call(city_a.neighbours.connected.has("east"), "Region play: the road to the east edge connects the city to the east")
	# Leave city A: it is recorded, saved, and the city next door gets the crossings.
	region.set_ports(a, region.collect_ports(city_a, a))
	region.record_city(a, "Alpha", 500, RegionMap.skyline_from_world(city_a), "user://play_a.city", {"people": 500, "jobs": 200, "power_spare": 100, "water_spare": 50, "goods": 20, "air": 1.0})
	assert_fn.call(SaveLoad.save_to_file(city_a, "user://play_a.city", "Alpha"), "Region play: city A saves")
	var city_b: SimWorld = _city(region, land, b, 32)
	var laid: int = region.apply_ports(city_b, b)
	assert_fn.call(laid >= 2, "Region play: the road and the power line come out in city B (%d crossings)" % laid)
	city_b.wide.neighbour_supply = region.supply_by_side(b)
	city_b.wide.market_capacity = region.market_capacity(b)
	city_b.wide.visitor_pool = int(region.visit_numbers(b)["people"])
	city_b.wide.neighbour_openings = int(region.worker_market(b)["openings"])
	city_b.neighbours.refresh_connections(city_b)
	assert_fn.call(city_b.neighbours.connected.has("west"), "Region play: city B is connected to the west, to city A")
	# Trade: power from next door, visitors, shoppers, and months go by.
	city_b.neighbours.set_deal("buy_power", 1, city_b)
	city_b.command_bus.place_service(Vector2i(60, 40), "theme_park")
	city_b.deposits.stock["coal"] = 300
	city_b.deposits.sell_mode["coal"] = "all"
	city_b.tick(city_b.ticks_per_month * 24)
	assert_fn.call(city_b.month_count >= 24 and city_b.funds > -100000, "Region play: two years in city B go by without trouble (month %d, funds %d)" % [city_b.month_count, city_b.funds])
	assert_fn.call(not city_b.wide.trade_lines(city_b).is_empty(), "Region play: the trade lines have something to say")
	# Save, load, and check that everything the region added is still there.
	assert_fn.call(SaveLoad.save_to_file(city_b, "user://play_b.city", "Beta"), "Region play: city B saves")
	var back_b: SimWorld = SaveLoad.load_from_file("user://play_b.city")
	assert_fn.call(back_b != null and back_b.wide.plot_id == b and back_b.wide.land_from_region and not back_b.wide.border_stubs.is_empty(), "Region play: city B comes back with its plot, its land and its crossings")
	assert_fn.call(back_b.wide.neighbour_supply == city_b.wide.neighbour_supply and back_b.wide.market_capacity == city_b.wide.market_capacity, "Region play: what the towns next door offer comes back too")
	assert_fn.call(back_b.terrain.heights == city_b.terrain.heights, "Region play: the landscape comes back exactly")
	var back_a: SimWorld = SaveLoad.load_from_file("user://play_a.city")
	assert_fn.call(back_a != null and back_a.road_graph.has_road(Vector2i(da.x - 1, 40)), "Region play: going back to city A finds its road to the border")
	back_a.tick(back_a.ticks_per_month * 12)
	assert_fn.call(back_a.month_count >= 12, "Region play: city A runs on after loading")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://play_a.city"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://play_b.city"))
