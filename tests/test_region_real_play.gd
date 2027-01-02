extends RefCounted
## Found a city on a land of each real region: it gets the region's ground, highways and railways, keeps its region through
## saving and loading, and the lands can reach the routes that carry trade between the cities.

static func run(assert_fn: Callable) -> void:
	for e: Dictionary in RegionCatalog.ENTRIES:
		var seed_value: int = int(e["seed"])
		if seed_value == 0:
			continue
		var label: String = str(e["name"])
		var natural: RegionNatural = RegionNatural.of(seed_value)
		var region: RegionMap = RegionMap.new()
		region.generate_natural(seed_value)
		var reach: int = 0
		for i: int in range(natural.plots.size()):
			if _can_reach(natural, i):
				reach += 1
		assert_fn.call(reach >= 4, "%s: at least four lands can reach both a highway and a railway (%d)" % [label, reach])
		var plot: int = 1
		var dims: Vector2i = region.plot_dims(plot)
		var land: RegionLand = RegionLand.new(seed_value, RegionLand.NATURAL_VERSION)
		var world: SimWorld = SimWorld.new(int(region.plots[plot]["seed"]), dims.x, dims.y)
		land.apply(world, region.plot_origin(plot))
		world.wide.land_from_region = true
		world.wide.region_seed = seed_value
		world.wide.plot_id = plot
		world.apply_land_rules()
		CityStart.setup_region(world, land, region.plot_origin(plot))
		assert_fn.call(world.wide.climate == RegionLand.climate_for_seed(seed_value), "%s: the city has the region's climate (%s)" % [label, world.wide.climate])
		var heights_before: PackedFloat32Array = world.terrain.heights.duplicate()
		var data: Dictionary = SaveLoad.save_to_dict(world)
		var loaded: SimWorld = SaveLoad.load_from_dict(data)
		assert_fn.call(loaded != null and loaded.wide.region_seed == seed_value and loaded.wide.plot_id == plot, "%s: a saved city keeps its region and land" % label)
		if loaded != null:
			var same: bool = loaded.terrain.heights.size() == heights_before.size()
			if same:
				for k: int in range(0, heights_before.size(), 97):
					if not is_equal_approx(loaded.terrain.heights[k], heights_before[k]):
						same = false
						break
			assert_fn.call(same, "%s: a loaded city has the same ground" % label)
			assert_fn.call(loaded.wide.climate == world.wide.climate, "%s: a loaded city keeps its climate" % label)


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
