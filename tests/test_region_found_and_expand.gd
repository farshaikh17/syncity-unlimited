class_name TestRegionFoundAndExpand
extends RefCounted
## Founding a city on a region plot and expanding it (buying a strip of land)
## really work: the grown city keeps its buildings and people, its road keeps
## reaching the new edge, and the region records the new plot shape.


static func _city(region: RegionMap, land: RegionLand, plot: int, seed_value: int) -> SimWorld:
	var dims: Vector2i = region.plot_dims(plot)
	var w: SimWorld = SimWorld.new(seed_value, dims.x, dims.y)
	land.apply(w, region.plot_origin(plot))
	w.wide.land_from_region = true
	w.wide.region_seed = region.seed_value
	w.wide.plot_id = plot
	w.milestones.unlock_all()
	w.funds = 2_000_000
	return w


static func run(assert_fn: Callable) -> void:
	var region: RegionMap = RegionMap.new()
	region.generate_nine(7)
	var land: RegionLand = RegionLand.new(7)
	# Pick a plot with free zone land on its east side so the city can grow.
	var id: int = -1
	for p: Dictionary in region.plots:
		var dims: Vector2i = region.plot_dims(int(p["id"]))
		var east_free: bool = false
		for nb: Dictionary in region.neighbours_of(int(p["id"])):
			if str(nb["side"]) == "east" and region.plot_dims(int(nb["id"])).y == dims.y:
				east_free = true
				break
		if east_free:
			id = int(p["id"])
			break
	assert_fn.call(id >= 0, "Found and expand: found a plottable zone with an east neighbour")
	if id < 0:
		return
	var origin: Vector2i = region.plot_origin(id)
	var dims: Vector2i = region.plot_dims(id)
	var world: SimWorld = _city(region, land, id, 31)
	# Flat ground and a road to the east edge, a power line and a pipe beside it.
	for x: int in range(dims.x - 30, dims.x + 1):
		for y: int in range(34, 46):
			world.terrain.set_corner_height(x, y, 3.0)
	world.command_bus.place_road(Vector2i(dims.x - 30, 40), Vector2i(dims.x - 1, 40), "road")
	for x: int in range(dims.x - 30, dims.x):
		world.utilities.place_utility(Vector2i(x, 43), "power_line", world)
	world.neighbours.refresh_connections(world)
	assert_fn.call(world.neighbours.connected.has("east"), "Found and expand: the road reaches the east edge")
	# Leave city A: it is recorded in the region.
	region.set_ports(id, region.collect_ports(world, id))
	region.record_city(id, "Alpha", 500, RegionMap.skyline_from_world(world), "user://expand_a.city", {"people": 500, "jobs": 200, "power_spare": 100, "water_spare": 50, "goods": 20, "air": 1.0})
	assert_fn.call(SaveLoad.save_to_file(world, "user://expand_a.city", "Alpha"), "Found and expand: city saves")
	var before: Rect2i = region.plots[id]["rect"] as Rect2i
	# Expand east onto the region land of the plot.
	var grown: SimWorld = MapGrowth.grow(world, "east", region.plot_origin(id))
	assert_fn.call(grown != null, "Found and expand: grow returns a city")
	assert_fn.call(Vector2i(grown.width, grown.height) == MapGrowth.new_size(world, "east"), "Found and expand: the map is larger")
	# Nothing from the old city is lost.
	assert_fn.call(grown.demand_model.pop_total == world.demand_model.pop_total and grown.buildings.size() == world.buildings.size(), "Found and expand: nobody and nothing is lost")
	# The road still reaches the new east edge.
	assert_fn.call(grown.road_graph.has_road(Vector2i(grown.width - 1, 40)), "Found and expand: the road reaches the new east edge")
	assert_fn.call(grown.neighbours.connected.has("east"), "Found and expand: still connected on the east")
	# The region records the wider plot (WorldHost.buy_land makes this call right after the map grows).
	region.grow_plot(id, "east")
	var after: Rect2i = region.plots[id]["rect"] as Rect2i
	assert_fn.call(after.size.x == before.size.x + 1 and region.plot_dims(id).x == after.size.x * RegionLand.CELL_TILES, "Found and expand: region records the wider plot")
	# Save and reload keeps the expansion and the region identity.
	assert_fn.call(SaveLoad.save_to_file(grown, "user://expand_grown.city", "Alpha"), "Found and expand: grown city saves")
	var back: SimWorld = SaveLoad.load_from_file("user://expand_grown.city")
	assert_fn.call(back != null and back.wide.plot_id == id and back.wide.land_from_region and back.wide.region_seed == region.seed_value, "Found and expand: grown city reloads on its plot")
	assert_fn.call(back.terrain.heights == grown.terrain.heights, "Found and expand: the grown landscape comes back exactly")
	assert_fn.call(back.road_graph.has_road(Vector2i(back.width - 1, 40)), "Found and expand: the road survives reload at the new edge")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://expand_a.city"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://expand_grown.city"))
