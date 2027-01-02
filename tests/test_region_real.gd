extends RefCounted
## The regions made from real height data: each has lands, lines, and the city on a land is cut from the region map's ground.

static func run(assert_fn: Callable) -> void:
	for e: Dictionary in RegionCatalog.ENTRIES:
		if int(e["seed"]) == 0:
			continue
		var seed_value: int = int(e["seed"])
		var label: String = str(e["name"])
		var real: RealRegion = RegionCatalog.real_for_seed(seed_value)
		assert_fn.call(real != null and real.is_loaded(), "%s: the height data loads" % label)
		if real == null:
			continue
		var natural: RegionNatural = RegionNatural.of(seed_value)
		assert_fn.call(natural.plots.size() >= 7, "%s: at least seven city lands (%d)" % [label, natural.plots.size()])
		assert_fn.call(not natural.routes.is_empty(), "%s: has highways or railways (%d)" % [label, natural.routes.size()])
		var kinds: Dictionary = {}
		for r: Dictionary in natural.routes:
			kinds[str(r["kind"])] = true
		assert_fn.call(kinds.has("road"), "%s: has a highway" % label)
		# No line runs over a city land.
		var crossed: int = 0
		for r: Dictionary in natural.routes:
			for p: Vector2 in r["pts"] as PackedVector2Array:
				for pl: Dictionary in natural.plots:
					if Geometry2D.is_point_in_polygon(p, pl["poly"] as PackedVector2Array):
						crossed += 1
		assert_fn.call(crossed == 0, "%s: lines stay off the city lands (%d points inside)" % [label, crossed])
		# Lands are dry enough to found a city on.
		var land: RegionLand = RegionLand.new(seed_value, RegionLand.NATURAL_VERSION)
		var worst: float = 1.0
		for i: int in range(natural.plots.size()):
			var rect: Rect2i = natural.plots[i]["rect"] as Rect2i
			worst = minf(worst, land.buildable_share(rect.position * RegionLand.CELL_TILES, rect.size * RegionLand.CELL_TILES, 16))
		assert_fn.call(worst >= 0.3, "%s: every land can be built on (worst %.0f%%)" % [label, worst * 100.0])
		# The ground of a city is the ground of the region map.
		var map: RegionMap = RegionMap.new()
		map.generate_natural(seed_value)
		var plot: int = 1
		var origin: Vector2i = map.plot_origin(plot)
		var terrain: TerrainMap = TerrainMap.new(64, 64)
		land.fill(terrain, origin)
		var same: int = 0
		var stride: int = 65
		for cy: int in range(0, 65, 8):
			for cx: int in range(0, 65, 8):
				if is_equal_approx(terrain.heights[cy * stride + cx], natural.height(origin.x + cx, origin.y + cy)):
					same += 1
		assert_fn.call(same == 81, "%s: a city's ground is the region's ground (%d of 81 corners)" % [label, same])
		# Saved regions keep their land; climate and credits.
		var copy: RegionMap = RegionMap.new()
		copy.from_dict(map.to_dict())
		assert_fn.call(copy.seed_value == seed_value and copy.layout == "natural" and copy.plots.size() == map.plots.size(), "%s: saving keeps the region" % label)
		assert_fn.call(RegionLand.climate_for_seed(seed_value) != "", "%s: has its own climate" % label)
	var credits: String = FileAccess.get_file_as_string("res://assets/CREDITS.md")
	assert_fn.call(credits.contains("OpenStreetMap") and credits.contains("Copernicus"), "Credits name Copernicus and OpenStreetMap")
