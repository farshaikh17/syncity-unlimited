class_name TestNewCityPlot
extends RefCounted
## Starting a new city on a plot of the region.


static func run(assert_fn: Callable) -> void:
	var host: WorldHost = WorldHost.new()
	var map: RegionMap = RegionMap.load_or_create(WorldHost.DEFAULT_REGION_SEED)
	var plot: int = -1
	for p: Dictionary in map.plots:
		if str(p["status"]) != "player":
			plot = int(p["id"])
			break
	assert_fn.call(plot >= 0, "New city plot: the region has a free plot")
	if plot >= 0:
		var w: SimWorld = host.new_world_on_plot(plot, "Plot Test")
		var dims: Vector2i = map.plot_dims(plot)
		assert_fn.call(w != null and w.width == dims.x and w.height == dims.y, "New city plot: the map has the plot's shape")
		assert_fn.call(w != null and w.wide.land_from_region and w.wide.plot_id == plot and w.wide.region_seed == WorldHost.DEFAULT_REGION_SEED, "New city plot: the city knows its plot")
		var origin: Vector2i = map.plot_origin(plot)
		var land: RegionLand = RegionLand.new(WorldHost.DEFAULT_REGION_SEED, w.wide.region_land_version if w != null else 1)
		assert_fn.call(w != null and is_equal_approx(w.terrain.heights[0], land.height(origin.x, origin.y)), "New city plot: the land is the region's land")
	assert_fn.call(host.new_world_on_plot(-1, "x") == null and host.new_world_on_plot(9999, "x") == null, "New city plot: a plot that does not exist gives nothing")
	var pic: ImageTexture = MainMenu.make_plot_picture(RegionLand.new(1), Vector2i(0, 0), Vector2i(256, 128))
	assert_fn.call(pic.get_width() == 128 and pic.get_height() == 64, "New city plot: the picture keeps the plot's shape")
	host.free()
