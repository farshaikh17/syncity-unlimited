class_name TestMapGrowth
extends RefCounted
## Buying land at the city's edge (V3-218): the city stays as it was, on a larger map.


static func run(check: Callable) -> void:
	for side: String in MapGrowth.SIDES:
		_test_side(check, side)
	_test_region_plots(check)


static func _town() -> SimWorld:
	var w: SimWorld = SimWorld.new(5, 128, 128)
	w.terrain.heights.fill(2.0)
	w.cheats.set_flag(w, "unlimited_money", true)
	w.command_bus.place_road(Vector2i(0, 60), Vector2i(127, 60), "road")
	w.command_bus.place_road(Vector2i(60, 0), Vector2i(60, 127), "road")
	w.command_bus.zone_area(Rect2i(30, 61, 25, 4), Zones.Type.RESIDENTIAL_LOW, false, false)
	w.command_bus.zone_area(Rect2i(65, 61, 25, 4), Zones.Type.INDUSTRIAL_LOW, false, false)
	w.command_bus.zone_area(Rect2i(30, 56, 25, 4), Zones.Type.COMMERCIAL_LOW, false, false)
	w.utilities.place_utility(Vector2i(40, 55), "wind_turbine", w)
	for flag: String in ["unlimited_power", "unlimited_water", "high_demand"]:
		w.cheats.set_flag(w, flag, true)
	for i: int in range(180):
		w.tick()
	return w


static func _test_side(check: Callable, side: String) -> void:
	var w: SimWorld = _town()
	var people: int = w.demand_model.pop_total
	var homes: int = w.buildings.size()
	var by: Vector2i = Vector2i(128 if side == "west" else 0, 128 if side == "north" else 0)
	var old_height: float = w.terrain.get_tile_height(60, 60)
	var grown: SimWorld = MapGrowth.grow(w, side)
	check.call(people > 0 and homes > 0, "growth %s: the test town has people" % side)
	check.call(Vector2i(grown.width, grown.height) == MapGrowth.new_size(w, side), "growth %s: the map is larger" % side)
	check.call(grown.demand_model.pop_total == people and grown.buildings.size() == homes, "growth %s: nobody and nothing is lost" % side)
	check.call(is_equal_approx(grown.terrain.get_tile_height(60 + by.x, 60 + by.y), old_height), "growth %s: the old land is where it was" % side)
	var placed: bool = true
	for id: Variant in grown.buildings.keys():
		var origin: Vector2i = (grown.buildings[id] as Dictionary)["origin"] as Vector2i
		placed = placed and grown.tile_to_building[origin.y * grown.width + origin.x] == int(id)
	check.call(placed, "growth %s: every building stands on its own tiles" % side)
	var end: Vector2i = {"north": Vector2i(60 + by.x, 0), "south": Vector2i(60, grown.height - 1), "west": Vector2i(0, 60 + by.y), "east": Vector2i(grown.width - 1, 60)}[side]
	check.call(grown.road_graph.has_road(end), "growth %s: the road out still reaches the edge" % side)
	check.call(grown.neighbours.connected.has(side), "growth %s: the neighbour on that side is still connected" % side)
	var twin: SimWorld = _town()
	for i: int in range(150):
		grown.tick()
		twin.tick()
	check.call(grown.demand_model.pop_total >= twin.demand_model.pop_total * 9 / 10, "growth %s: the town does as well as if it had stayed (%d, %d)" % [side, grown.demand_model.pop_total, twin.demand_model.pop_total])
	var again: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(grown))
	check.call(again.width == grown.width and again.demand_model.pop_total == grown.demand_model.pop_total, "growth %s: saves and loads" % side)


static func _test_region_plots(check: Callable) -> void:
	var region: RegionMap = RegionMap.new()
	region.generate(3)
	for p: Dictionary in region.plots:
		p["status"] = "free"
	var id: int = 0
	var side: String = "east"
	var before: Rect2i = region.plots[id]["rect"] as Rect2i
	check.call(region.why_not_grow(id, "north") == "This is the edge of the region", "growth: no land past the region's edge")
	var after: Rect2i = region.grow_plot(id, side)
	check.call(after.size.x == before.size.x + 1 and region.plot_dims(id).x == after.size.x * RegionLand.CELL_TILES, "growth: the plot is a cell wider")
	var owned: int = 0
	var overlap: bool = false
	for p: Dictionary in region.plots:
		if int(p["id"]) != id:
			overlap = overlap or (p["rect"] as Rect2i).intersects(after)
		owned += (p["rect"] as Rect2i).get_area()
	check.call(not overlap and owned <= RegionMap.COLS * RegionMap.ROWS, "growth: nobody else keeps the land that was bought")
	var next: int = region.plot_at_cell(Vector2i(after.end.x, after.position.y))
	if next >= 0:
		region.plots[next]["status"] = "town"
		check.call(region.why_not_grow(id, side).contains("lives on that land"), "growth: a town keeps its land")
