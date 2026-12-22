class_name TestRegionLand
extends RefCounted
## One landscape for the whole region: touching plots share their border, every plot has room to build, medium plots are 2 x 1.


static func run(assert_fn: Callable) -> void:
	run_deals(assert_fn)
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
