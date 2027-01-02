extends RefCounted
## The random region of the menu map: what the map draws is what the city on a land gets.

static func run(assert_fn: Callable) -> void:
	_test_prepared_region(assert_fn)
	var coasts: Dictionary = {}
	for seed_value: int in [1, 2, 3]:
		var natural: RegionNatural = RegionNatural.of(seed_value)
		coasts[natural.coast] = true
		var sizes: Dictionary = {}
		for p: Dictionary in natural.plots:
			sizes[(p["rect"] as Rect2i).size] = true
		assert_fn.call(natural.plots.size() == 9 and sizes.size() >= 4, "Random region %d: nine lands of several sizes" % seed_value)
	for seed_value: int in [1, 2, 3, 11]:
		var natural: RegionNatural = RegionNatural.of(seed_value)
		var missed: int = 0
		for i: int in range(natural.plots.size()):
			missed += 0 if _can_reach(natural, i) else 1
		assert_fn.call(missed == 0, "Random region %d: every land can reach a highway and a railway (%d cannot)" % [seed_value, missed])
		var loose: int = 0
		for r: Dictionary in natural.routes:
			var pts: PackedVector2Array = r["pts"]
			for end: Vector2 in [pts[0], pts[pts.size() - 1]]:
				if minf(minf(end.x, end.y), minf(RegionNatural.TILES - end.x, RegionNatural.TILES - end.y)) < 8.0:
					continue
				if not natural.routes.any(func(o: Dictionary) -> bool: return not is_same(o, r) and o["kind"] == r["kind"] and Array(o["pts"]).any(func(q: Vector2) -> bool: return q.distance_to(end) < 10.0)):
					loose += 1
		assert_fn.call(loose == 0 and natural.routes.size() <= 6, "Random region %d: a few lines, none stopping inside the map (%d lines, %d loose ends)" % [seed_value, natural.routes.size(), loose])
	for seed_value: int in [1, 2, 3, 11]:
		var natural: RegionNatural = RegionNatural.of(seed_value)
		var high: float = 0.0
		var tunnels: int = 0
		for r: Dictionary in natural.routes:
			var pts: PackedVector2Array = r["pts"]
			tunnels += (r["tunnels"] as Array).size()
			for i: int in range(pts.size()):
				if not (r["tunnels"] as Array).any(func(t: Vector2i) -> bool: return i >= t.x and i <= t.y):
					high = maxf(high, natural.height(int(pts[i].x), int(pts[i].y)))
		assert_fn.call(tunnels > 0 and high < 5.0, "Random region %d: no line climbs a mountain, they tunnel (%d tunnels, %.1f m)" % [seed_value, tunnels, high])
	_tunnel_in_city(assert_fn)
	assert_fn.call(coasts.size() == 3, "Random region: the sea can lie west, south or east")
	var region: RegionMap = RegionMap.new()
	region.generate_natural(1)
	assert_fn.call(region.layout == "natural" and region.has_corridors() and region.land_version == RegionLand.NATURAL_VERSION, "Random region: saved as its own layout")
	var back: RegionMap = RegionMap.new()
	back.from_dict(bytes_to_var(var_to_bytes(region.to_dict())) as Dictionary)
	assert_fn.call(back.layout == "natural" and back.plots.size() == 9, "Random region: survives saving")

	# A city on the largest land: same ground, rivers, highway and railway as the region.
	var natural: RegionNatural = RegionNatural.of(1)
	var land: RegionLand = RegionLand.new(1, RegionLand.NATURAL_VERSION)
	var origin: Vector2i = region.plot_origin(0)
	var dims: Vector2i = region.plot_dims(0)
	var world: SimWorld = SimWorld.new(int(region.plots[0]["seed"]), dims.x, dims.y)
	land.apply(world, origin)
	world.wide.land_from_region = true
	world.wide.region_seed = 1
	world.wide.plot_id = 0
	world.apply_land_rules()
	CityStart.setup_region(world, land, origin)
	var wrong_water: int = 0
	for y: int in range(0, dims.y, 3):
		for x: int in range(0, dims.x, 3):
			var h: float = natural.height(origin.x + x, origin.y + y) + natural.height(origin.x + x + 1, origin.y + y) + natural.height(origin.x + x, origin.y + y + 1) + natural.height(origin.x + x + 1, origin.y + y + 1)
			if h < -4.0 and not world.terrain.is_water_tile(x, y):
				wrong_water += 1
	assert_fn.call(wrong_water == 0, "Random region: the city has water where the map has it (%d wrong)" % wrong_water)
	var roads: int = 0
	var rails: int = 0
	var missing: int = 0
	for piece: Dictionary in natural.tile_paths(Rect2i(origin, dims)):
		for t: Vector2i in piece["path"] as Array[Vector2i]:
			if str(piece["kind"]) == "road":
				roads += 1
				if not world.road_graph.has_road(t):
					missing += 1
			else:
				rails += 1
	assert_fn.call(roads > 40 and missing == 0, "Random region: the map's highway is in the city (%d tiles, %d missing)" % [roads, missing])
	assert_fn.call(rails > 40 and not world.transit.historic_rail.is_empty(), "Random region: the map's railway is in the city")
	var outside: int = 0
	for i: int in range(dims.x * dims.y):
		outside += world.terrain.outside[i]
	var share: float = float(outside) / float(dims.x * dims.y)
	assert_fn.call(share > 0.03 and share < 0.4, "Random region: the land's shape limits the city (%d%% outside)" % int(share * 100.0))

	# Buying land: the limits open out on that side up to the highway or railway, and streets stay joined to the highway.
	world.funds = 1000000000
	var streets: Array[Vector2i] = []
	for t: Vector2i in world.road_graph.extras.historic.keys():
		for d: Vector2i in CityStart.DIRS:
			if world.command_bus.place_road(t + d, t + d * 6, "street") and world.road_graph.connects(t, t + d):
				streets.append(t + d)
				break
		if streets.size() >= 3:
			break
	var free: int = MapGrowth.free_tiles(world, "west")
	assert_fn.call(MapGrowth.why_not(world, "west", region) == "" and free > 5000, "Random region: a city can buy more land (%d more tiles)" % free)
	var before: int = world.terrain.outside.count(0)
	var grown: SimWorld = MapGrowth.grow(world, "west", origin)
	grown.wide.land_rect = region.grow_plot(0, "west")
	grown.apply_land_rules()
	assert_fn.call(grown.terrain.outside.count(0) == before + free, "Random region: the bought land is inside the city limits")
	var unlaid: int = 0
	for piece: Dictionary in natural.tile_paths(Rect2i(region.plot_origin(0), Vector2i(grown.width, grown.height))):
		if str(piece["kind"]) == "road":
			for t: Vector2i in piece["path"] as Array[Vector2i]:
				unlaid += 0 if grown.road_graph.has_road(t) else 1
	assert_fn.call(unlaid == 0, "Random region: the highway carries on as the map draws it (%d missing)" % unlaid)
	assert_fn.call(not streets.is_empty() and CityStart.has_highway_connection(grown), "Random region: streets stay joined to the highway after buying land")


## A city over a highway tunnel: the road passes under the mountain and traffic can still drive through.
static func _tunnel_in_city(assert_fn: Callable) -> void:
	var natural: RegionNatural = RegionNatural.of(1)
	var mouth: Vector2 = Vector2.INF
	for r: Dictionary in natural.routes:
		for t: Vector2i in r["tunnels"] as Array[Vector2i]:
			var pts: PackedVector2Array = r["pts"]
			if r["kind"] == "road" and mouth == Vector2.INF and t.x > 30 and t.y < pts.size() - 30:
				mouth = (pts[t.x] + pts[t.y]) * 0.5
	var size: int = 384
	var origin: Vector2i = Vector2i(((mouth - Vector2.ONE * size * 0.5) / 8.0).floor()) * 8
	origin = origin.clamp(Vector2i.ZERO, Vector2i.ONE * (RegionNatural.TILES - size))
	var world: SimWorld = SimWorld.new(5, size, size)
	RegionLand.new(1, RegionLand.NATURAL_VERSION).apply(world, origin)
	world.wide.land_from_region = true
	world.wide.region_seed = 1
	CityStart.setup_region(world, RegionLand.new(1, RegionLand.NATURAL_VERSION), origin)
	var rg: RoadGraph = world.road_graph
	var under: int = 0
	var over: int = 0
	var broken: int = 0
	for piece: Dictionary in natural.tile_paths(Rect2i(origin, Vector2i(size, size))):
		if piece["kind"] != "road":
			continue
		var path: Array[Vector2i] = piece["path"]
		for i: int in range(path.size()):
			if i > 0 and not rg.connects(path[i - 1], path[i]):
				broken += 1
			if rg.get_level(path[i]) != RoadGraph.LEVEL_TUNNEL:
				continue
			var y: float = rg.raised_y(path[i], world.terrain)
			under += 0 if is_nan(y) else 1
			over += 1 if y > world.terrain.get_tile_height(path[i].x, path[i].y) else 0
	assert_fn.call(under > 10 and over == 0, "Random region: in the city the highway goes under the mountain (%d tiles under, %d over)" % [under, over])
	assert_fn.call(broken == 0, "Random region: traffic can drive through the tunnel (%d breaks)" % broken)


## True when the land has a line of both kinds running through it, or its limits meet one after buying as far as allowed.
static func _can_reach(natural: RegionNatural, plot: int) -> bool:
	var got: Dictionary = {}
	for kind: String in ["road", "rail"]:
		if natural._served(plot, kind):
			got[kind] = true
	var rect: Rect2i = natural.plots[plot]["rect"]
	for corner: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
		if got.size() == 2:
			return true
		var area: Rect2i = Rect2i(rect.position * 128, rect.size * 128)
		area = area.grow_side(SIDE_LEFT if corner.x < 0 else SIDE_RIGHT, maxi(0, MapGrowth.MAX_TILES_NATURAL - area.size.x))
		area = area.grow_side(SIDE_TOP if corner.y < 0 else SIDE_BOTTOM, maxi(0, MapGrowth.MAX_TILES_NATURAL - area.size.y))
		area = area.intersection(Rect2i(0, 0, RegionNatural.TILES, RegionNatural.TILES))
		var mask: PackedByteArray = natural.outside_mask(plot, area.size.x, area.size.y, area)
		for route: Dictionary in natural.routes:
			for p: Vector2 in route["pts"]:
				var t: Vector2i = Vector2i(p) - area.position
				for d: Vector2i in [Vector2i(-3, 0), Vector2i(3, 0), Vector2i(0, -3), Vector2i(0, 3)]:
					var q: Vector2i = t + d
					if q.x >= 0 and q.y >= 0 and q.x < area.size.x and q.y < area.size.y and mask[q.y * area.size.x + q.x] == 0:
						got[route["kind"]] = true
	return got.size() == 2

## Cold generation on a private worker uses exactly the same seed and land as
## the synchronous path; it only enters the shared cache after the join.
static func _test_prepared_region(check: Callable) -> void:
	var seed: int = 727451
	check.call(not RegionNatural.is_cached(seed), "Fresh worker fixture is not cached")
	var worker: Thread = Thread.new()
	var error: Error = worker.start(func() -> RegionNatural: return RegionNatural.new(seed))
	check.call(error == OK, "Private region generation starts on a worker")
	if error != OK:
		return
	var prepared: RegionNatural = worker.wait_to_finish() as RegionNatural
	check.call(prepared != null and not RegionNatural.is_cached(seed), "Worker leaves the shared cache untouched")
	if prepared == null:
		return
	var ordinary: RegionNatural = RegionNatural.new(seed)
	check.call(prepared.plots == ordinary.plots and prepared.routes == ordinary.routes and prepared.rivers == ordinary.rivers and prepared.lakes == ordinary.lakes, "Worker generates identical plots, routes and water")
	check.call(is_equal_approx(prepared.height(600, 800), ordinary.height(600, 800)), "Worker generates identical terrain")
	RegionNatural.remember_prepared(prepared)
	check.call(RegionNatural.is_cached(seed) and RegionNatural.of(seed) == prepared, "Joined region is reused by the normal loader")
	RegionNatural.remember_prepared(ordinary)
	check.call(RegionNatural.of(seed) == prepared, "An existing cached region is never replaced")
