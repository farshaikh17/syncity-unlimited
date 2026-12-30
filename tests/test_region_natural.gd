extends RefCounted
## The random region of the menu map: what the map draws is what the city on a land gets.

static func run(assert_fn: Callable) -> void:
	var coasts: Dictionary = {}
	for seed_value: int in [1, 2, 3]:
		var natural: RegionNatural = RegionNatural.of(seed_value)
		coasts[natural.coast] = true
		var sizes: Dictionary = {}
		for p: Dictionary in natural.plots:
			sizes[(p["rect"] as Rect2i).size] = true
		assert_fn.call(natural.plots.size() == 9 and sizes.size() >= 4, "Random region %d: nine lands of several sizes" % seed_value)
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
