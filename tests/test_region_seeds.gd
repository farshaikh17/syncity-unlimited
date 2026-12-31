class_name TestRegionSeeds
extends RefCounted
## The region map is one landscape cut from a seed: different seeds must give
## different land (a coast, rivers, hills and forests that vary), and every one
## of the nine plots must stay buildable and connected to the corridors.

static func run(assert_fn: Callable) -> void:
	run_land_depends_on_seed(assert_fn)
	run_all_plots_buildable(assert_fn)
	run_all_plots_connected(assert_fn)
	run_coast_rivers_forests(assert_fn)


static func run_land_depends_on_seed(assert_fn: Callable) -> void:
	var land_a: RegionLand = RegionLand.new(1, RegionLand.GENERIC_VERSION)
	var land_b: RegionLand = RegionLand.new(7, RegionLand.GENERIC_VERSION)
	var size: int = 512
	var different: int = 0
	var total: int = 0
	for y: int in range(0, size, 8):
		for x: int in range(0, size, 8):
			var ha: float = land_a.height(x, y)
			var hb: float = land_b.height(x, y)
			if ha <= -8.0 and hb <= -8.0:
				continue # open sea is clamped to the same floor on every seed
			total += 1
			if ha != hb:
				different += 1
	assert_fn.call(different > total * 0.9, "Seeds: different seeds give different land (%.0f%% of sampled corners differ)" % [different * 100.0 / total])


static func run_all_plots_buildable(assert_fn: Callable) -> void:
	for seed_v: int in [1, 7, 42, 99]:
		var region: RegionMap = RegionMap.new()
		region.generate_nine(seed_v)
		var land: RegionLand = RegionLand.new(seed_v, RegionLand.GENERIC_VERSION)
		var worst: float = 1.0
		for p: Dictionary in region.plots:
			var id: int = int(p["id"])
			var share: float = land.buildable_share(region.plot_origin(id), region.plot_dims(id))
			worst = minf(worst, share)
		assert_fn.call(worst >= 0.25, "Seeds %d: every one of the 9 plots has room to build (worst plot %.0f%% flat and dry)" % [seed_v, worst * 100.0])


static func run_all_plots_connected(assert_fn: Callable) -> void:
	for seed_v: int in [1, 7, 42]:
		var region: RegionMap = RegionMap.new()
		region.generate_nine(seed_v)
		for p: Dictionary in region.plots:
			var id: int = int(p["id"])
			var any_open: bool = false
			for side: String in ["north", "south", "west", "east"]:
				if region.why_not_grow(id, side) == "":
					any_open = true
					break
			assert_fn.call(any_open, "Seeds %d: plot %d still has a side that can be bought (not landlocked by the highway or railway)" % [seed_v, id])


static func run_coast_rivers_forests(assert_fn: Callable) -> void:
	var land: RegionLand = RegionLand.new(1, RegionLand.GENERIC_VERSION)
	var size: int = RegionLayout.TILES
	var sea: int = 0
	var interior_water: bool = false
	var forest: int = 0
	var total: int = 0
	for y: int in range(0, size, 16):
		for x: int in range(0, size, 16):
			total += 1
			var h: float = land.height(x, y)
			if h < 0.0:
				sea += 1
			if x > 120 and x < size - 120 and y > 120 and y < 600 and h < 0.0:
				interior_water = true
			if land.forests.get_value(x, y) > 0:
				forest += 1
	assert_fn.call(sea > 0, "Coast: the region has sea below height zero")
	assert_fn.call(interior_water, "River: water runs through the interior of the region")
	assert_fn.call(forest > 0, "Forests: the region has wooded tiles")
