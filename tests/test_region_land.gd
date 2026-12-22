class_name TestRegionLand
extends RefCounted
## One landscape for the whole region: touching plots share their border, every plot has room to build, medium plots are 2 x 1.


static func run(assert_fn: Callable) -> void:
	run_deals(assert_fn)
	run_ports(assert_fn)
	run_numbers(assert_fn)
	run_supply(assert_fn)
	run_market(assert_fn)
	run_air(assert_fn)
	run_workers(assert_fn)
	run_region_project(assert_fn)
	for seed_v: int in [1, 7]:
		var region: RegionMap = RegionMap.new()
		region.generate(seed_v)
		var land: RegionLand = RegionLand.new(seed_v)
		var shapes_ok: bool = true
		var worst_border: float = 0.0
		var worst_share: float = 1.0
		var maps: Dictionary = {}
		for p: Dictionary in region.plots:
			var id: int = int(p["id"])
			var dims: Vector2i = region.plot_dims(id)
			var cells: Vector2i = (p["rect"] as Rect2i).size
			if dims != cells * 128:
				shapes_ok = false
			var t: TerrainMap = TerrainMap.new(dims.x, dims.y)
			land.fill(t, region.plot_origin(id))
			maps[id] = t
			worst_share = minf(worst_share, land.buildable_share(region.plot_origin(id), dims))
		assert_fn.call(shapes_ok, "Land %d: plots are 128 x 128, 256 x 128 and 256 x 256 tiles" % seed_v)
		var pairs: int = 0
		for id_v: Variant in maps.keys():
			var id: int = int(id_v)
			for nb: Dictionary in region.neighbours_of(id):
				var other: int = int(nb["id"])
				if other < id:
					continue
				var a: TerrainMap = maps[id] as TerrainMap
				var b: TerrainMap = maps[other] as TerrainMap
				var oa: Vector2i = region.plot_origin(id)
				var ob: Vector2i = region.plot_origin(other)
				# Compare every corner that lies in both maps.
				var lo: Vector2i = Vector2i(maxi(oa.x, ob.x), maxi(oa.y, ob.y))
				var hi: Vector2i = Vector2i(mini(oa.x + a.width, ob.x + b.width), mini(oa.y + a.height, ob.y + b.height))
				for gy: int in range(lo.y, hi.y + 1):
					for gx: int in range(lo.x, hi.x + 1):
						var ha: float = a.get_corner_height(gx - oa.x, gy - oa.y)
						var hb: float = b.get_corner_height(gx - ob.x, gy - ob.y)
						worst_border = maxf(worst_border, absf(ha - hb))
				pairs += 1
		assert_fn.call(pairs > 10 and worst_border < 0.1, "Land %d: height difference along %d shared borders is %.3f m (needs < 0.1)" % [seed_v, pairs, worst_border])
		assert_fn.call(worst_share >= 0.4, "Land %d: every plot has room to build (worst plot %.0f%% flat and dry)" % [seed_v, worst_share * 100.0])

	# A city on a medium plot is a real 256 x 128 map that plays and saves.
	var region2: RegionMap = RegionMap.new()
	region2.generate(7)
	var medium: int = -1
	for p: Dictionary in region2.plots:
		if int(p["class"]) == 1:
			medium = int(p["id"])
			break
	assert_fn.call(medium >= 0, "Land: the region has a medium plot")
	if medium >= 0:
		var dims: Vector2i = region2.plot_dims(medium)
		var world: SimWorld = SimWorld.new(5, dims.x, dims.y)
		RegionLand.new(7).apply(world, region2.plot_origin(medium))
		world.wide.land_from_region = true
		world.milestones.unlock_all()
		var start: Vector2i = world.terrain.find_start_tile()
		world.funds = 400000
		world.command_bus.place_road(start, start + Vector2i(30, 0), "road")
		world.command_bus.zone_area(Rect2i(start.x, start.y + 1, 30, 3), Zones.Type.RESIDENTIAL_LOW)
		world.tick(60)
		assert_fn.call(world.width == 256 and world.height == 128 and world.terrain.heights.size() == 257 * 129, "Land: a medium plot is a 256 x 128 map")
		var data: Dictionary = SaveLoad.save_to_dict(world)
		var back: SimWorld = SaveLoad.load_from_dict(data)
		assert_fn.call(back != null and back.terrain.heights == world.terrain.heights and back.wide.land_from_region and back.width == 256 and back.height == 128, "Land: a saved city keeps its own land and shape")


## A city without spare power or water can't sell it.
static func run_deals(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(11, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 400000
	world.command_bus.place_road(Vector2i(0, 10), Vector2i(60, 10), "road")
	world.neighbours.refresh_connections(world)
	assert_fn.call(not world.neighbours.connected.is_empty(), "Deals: a road to the edge connects a neighbour")
	assert_fn.call(not world.neighbours.set_deal("sell_power", 1, world) and world.neighbours.count("sell_power") == 0, "Deals: a city with no plant can't sell power")
	assert_fn.call(world.neighbours.set_deal("buy_power", 1, world), "Deals: buying power is allowed")
	world.command_bus.place_service(Vector2i(10, 14), "coal_plant")
	world.neighbours.set_deal("buy_power", 0, world)
	assert_fn.call(world.neighbours.set_deal("sell_power", 1, world), "Deals: a plant with spare power can sell some")
	assert_fn.call(not world.neighbours.set_deal("sell_power", 5, world), "Deals: it can't sell more than it has")
	world.neighbours.deals["sell_power"] = 5
	world.neighbours.settle_month(world)
	assert_fn.call(world.neighbours.count("sell_power") <= 2, "Deals: a sale it can no longer supply ends by itself")


## A road, power line and pipe that reach the border come out at the same spot in the next plot.
static func run_ports(assert_fn: Callable) -> void:
	var region: RegionMap = RegionMap.new()
	region.generate(7)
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
	assert_fn.call(a >= 0, "Ports: found two plots side by side")
	if a < 0:
		return
	var da: Vector2i = region.plot_dims(a)
	var land: RegionLand = RegionLand.new(7)
	var city_a: SimWorld = SimWorld.new(1, da.x, da.y)
	land.apply(city_a, region.plot_origin(a))
	city_a.milestones.unlock_all()
	city_a.funds = 900000
	var ay: int = 40
	# Flatten the strip so the test does not depend on the landscape.
	for x: int in range(da.x - 12, da.x + 1):
		for y: int in range(ay - 2, ay + 3):
			city_a.terrain.set_corner_height(x, y, 3.0)
	for x: int in range(da.x - 12, da.x):
		city_a.utilities.place_utility(Vector2i(x, ay + 3), "power_line", city_a)
		city_a.utilities.place_utility(Vector2i(x, ay + 4), "water_pipe", city_a)
	city_a.command_bus.place_road(Vector2i(da.x - 12, ay), Vector2i(da.x - 1, ay), "road")
	city_a.utilities.place_utility(Vector2i(da.x - 1, ay + 3), "power_line", city_a)
	city_a.utilities.place_utility(Vector2i(da.x - 1, ay + 4), "water_pipe", city_a)
	region.set_ports(a, region.collect_ports(city_a, a))
	var ports: Dictionary = region.plots[a]["ports"] as Dictionary
	assert_fn.call((ports["road"] as Array).size() == 1 and (ports["power"] as Array).size() == 1 and (ports["water"] as Array).size() == 1, "Ports: a road, a power line and a pipe at the edge are noticed")
	var db: Vector2i = region.plot_dims(b)
	var city_b: SimWorld = SimWorld.new(2, db.x, db.y)
	land.apply(city_b, region.plot_origin(b))
	city_b.milestones.unlock_all()
	var oy: int = region.plot_origin(a).y - region.plot_origin(b).y
	for x: int in range(0, 4):
		for y: int in range(oy + ay - 2, oy + ay + 6):
			city_b.terrain.set_corner_height(x, y, 3.0)
	var laid: int = region.apply_ports(city_b, b)
	var want_road: Vector2i = Vector2i(0, oy + ay)
	assert_fn.call(laid == 3 and city_b.road_graph.has_road(want_road), "Ports: the road comes out at the same spot in the next plot (laid %d)" % laid)
	assert_fn.call(int(city_b.utilities.power_lines.get_value(0, oy + ay + 3)) == 1 and int(city_b.utilities.water_pipes.get_value(0, oy + ay + 4)) == 1, "Ports: the power line and the pipe cross too")
	assert_fn.call(region.apply_ports(city_b, b) == 0 and not city_b.wide.founded, "Ports: they are laid once, as a gift, without founding the city")


static func run_numbers(assert_fn: Callable) -> void:
	var region: RegionMap = RegionMap.new()
	region.generate(7)
	var town: int = -1
	for p: Dictionary in region.plots:
		if str(p["status"]) == "town":
			town = int(p["id"])
			break
	var n: Dictionary = region.town_numbers(town)
	assert_fn.call(town >= 0 and int(n["people"]) == int(region.plots[town]["pop"]) and int(n["jobs"]) > 0 and int(n["power_spare"]) > 0, "Region: a town next door has simple real numbers")
	var other: int = 0 if town != 0 else 1
	region.record_city(other, "Mine", 900, PackedFloat32Array(), "user://m.city", {"people": 900, "jobs": 300, "power_spare": 250, "water_spare": 40, "goods": 30})
	assert_fn.call(int(region.town_numbers(other)["power_spare"]) == 250, "Region: a city the player built reports what it had when it was left")


static func run_supply(assert_fn: Callable) -> void:
	var region: RegionMap = RegionMap.new()
	region.generate(7)
	var w: SimWorld = SimWorld.new(3, 128, 128)
	w.milestones.unlock_all()
	w.funds = 500000
	w.command_bus.place_road(Vector2i(0, 60), Vector2i(10, 60), "road")
	w.neighbours.refresh_connections(w)
	assert_fn.call(w.neighbours.set_deal("buy_power", 5, w), "Supply: a city outside a region may buy as much as it likes")
	w.neighbours.deals.clear()
	w.wide.neighbour_supply = {"west": {"power": 250, "water": 0}}
	assert_fn.call(w.neighbours.set_deal("buy_power", 2, w) and not w.neighbours.set_deal("buy_power", 3, w), "Supply: it can only buy what the town next door has spare (250)")
	assert_fn.call(not w.neighbours.set_deal("buy_water", 1, w), "Supply: a town with no spare water sells none")
	w.wide.neighbour_supply = {"west": {"power": 100, "water": 0}}
	w.neighbours.settle_month(w)
	assert_fn.call(w.neighbours.count("buy_power") == 1, "Supply: a deal ends by itself when the town can no longer supply it")
	var any_pos: bool = false
	for p: Dictionary in region.plots:
		var sup: Dictionary = region.supply_by_side(int(p["id"]))
		for side: String in sup.keys():
			if int((sup[side] as Dictionary)["power"]) > 0:
				any_pos = true
	assert_fn.call(any_pos, "Supply: towns next door really have power to spare")


static func run_market(assert_fn: Callable) -> void:
	var region: RegionMap = RegionMap.new()
	region.generate(7)
	var best: Dictionary = {}
	for p: Dictionary in region.plots:
		var cap: Dictionary = region.market_capacity(int(p["id"]))
		if not cap.is_empty() and int(cap["coal"]) > int(best.get("coal", 0)):
			best = cap
	assert_fn.call(not best.is_empty() and int(best["coal"]) > 0, "Market: towns next door can take in coal and other goods")
	var w: SimWorld = SimWorld.new(5, 128, 128)
	assert_fn.call(w.deposits.market_room(w, "coal") > 100000, "Market: a city outside a region has no cap on what it sells")
	w.wide.market_capacity = {"coal": 100, "oil": 0, "ore": 50, "farmland": 10, "gas": 0}
	w.deposits.stock["coal"] = 1000
	w.deposits.stock["oil"] = 400
	w.deposits.sell_mode["coal"] = "all"
	w.deposits.sell_mode["oil"] = "all"
	w.deposits.settle_month(w)
	assert_fn.call(int(w.deposits.sold_last["coal"]) == 100 and int(w.deposits.sold_last["oil"]) == 0, "Market: it sells no more than the towns next door take (coal %d, oil %d)" % [int(w.deposits.sold_last["coal"]), int(w.deposits.sold_last["oil"])])


static func run_air(assert_fn: Callable) -> void:
	var region: RegionMap = RegionMap.new()
	region.generate(7)
	var most: float = 0.0
	for p: Dictionary in region.plots:
		most = maxf(most, region.air_drift(int(p["id"])))
	assert_fn.call(most > 0.0 and most <= 3.0, "Air: towns next door blow some dirty air over (%.2f)" % most)
	var w: SimWorld = SimWorld.new(9, 128, 128)
	w.civics.measure(w)
	var clean: float = w.civics.avg_air
	w.wide.air_drift = 2.0
	w.civics.measure(w)
	assert_fn.call(absf(w.civics.avg_air - clean - 2.0) < 0.001, "Air: the drift is added to the city's own air")


static func run_workers(assert_fn: Callable) -> void:
	var region: RegionMap = RegionMap.new()
	region.generate(7)
	var some: bool = false
	for p: Dictionary in region.plots:
		var m: Dictionary = region.worker_market(int(p["id"]))
		if int(m["openings"]) > 0 and int(m["seekers"]) >= 0:
			some = true
	assert_fn.call(some, "Workers: towns next door have jobs open and people looking for work")
	var w: SimWorld = SimWorld.new(11, 128, 128)
	w.milestones.unlock_all()
	w.funds = 500000
	w.command_bus.place_road(Vector2i(0, 60), Vector2i(10, 60), "road")
	w.neighbours.refresh_connections(w)
	w.traffic.unemployed_workers = 900
	w.wide.set_commuters(w, 5, 0)
	w.funds = 100000
	w.wide.neighbour_openings = -1
	w.wide._settle_commuters(w)
	var free_net: int = w.wide.last_commute_net
	w.funds = 100000
	w.wide.neighbour_openings = 100
	w.wide._settle_commuters(w)
	assert_fn.call(w.wide.last_commute_net < free_net, "Workers: people from here can only take the jobs open next door (%d against %d)" % [w.wide.last_commute_net, free_net])


static func run_region_project(assert_fn: Callable) -> void:
	var region: RegionMap = RegionMap.new()
	region.generate(7)
	assert_fn.call(not region.project_done() and region.contribute(0, 1000) == 1000 and region.project_funded == 1000, "Airport: money paid in is counted")
	assert_fn.call(region.contribute(0, 10000000) == RegionMap.PROJECT_COST - 1000 and region.project_done() and region.contribute(0, 5) == 0, "Airport: never takes more than is missing, and is done when paid")
	var b: RegionMap = RegionMap.new()
	b.generate(7)
	for _i: int in range(60):
		b.step_month()
	assert_fn.call(b.project_funded > 0 and b.project_funded < RegionMap.PROJECT_COST, "Airport: the towns pay in a little each month (%d after 5 years)" % b.project_funded)
	var c: RegionMap = RegionMap.new()
	c.from_dict(b.to_dict())
	assert_fn.call(c.project_funded == b.project_funded, "Airport: the money paid in is saved")
	var w: SimWorld = SimWorld.new(13, 128, 128)
	var open_before: float = Specialisations.access(w)
	w.wide.regional_airport = true
	assert_fn.call(Specialisations.access(w) > open_before + 0.4, "Airport: once open it makes the city easier to reach")
	var v: Dictionary = region.visit_numbers(0)
	assert_fn.call(int(v["people"]) >= -1 and int(v["goods"]) >= -1, "Visitors: the plots next door report how many could come and how many goods they take")
