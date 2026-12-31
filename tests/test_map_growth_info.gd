class_name TestMapGrowthInfo
extends RefCounted
## Job 4: Buying land shows which side can be bought, the price, and the plain reason when it can't,
## stopping at the next city (where another connection can be bought instead), and preserves historic corridors.


static func run(assert_fn: Callable) -> void:
	_test_sides_summary_and_stop_at_next_city(assert_fn)
	_test_grow_extends_historic_highway_and_rail(assert_fn)


static func _test_sides_summary_and_stop_at_next_city(assert_fn: Callable) -> void:
	var region: RegionMap = RegionMap.new()
	region.generate(9)
	for p: Dictionary in region.plots:
		p["status"] = "free"
	# Pick a plot that is not on the north/west/south/east edge if possible, or use plot 0 and test north (region edge) + east (town) + south (free).
	var id: int = 0
	var rect: Rect2i = region.plots[id]["rect"] as Rect2i
	region.plots[id]["status"] = "player"
	var world: SimWorld = SimWorld.new(9, rect.size.x * RegionLand.CELL_TILES, rect.size.y * RegionLand.CELL_TILES)
	world.terrain.heights.fill(2.0)
	world.wide.land_from_region = true
	world.wide.region_seed = 9
	world.wide.plot_id = id
	world.funds = 1000000

	# Place a neighbouring town directly east of plot 0, and another player city directly south (if within bounds).
	var east_nb: int = region.plot_at_cell(Vector2i(rect.end.x, rect.position.y))
	if east_nb >= 0:
		region.plots[east_nb]["status"] = "town"
		region.plots[east_nb]["name"] = "Millbrook"
	var south_nb: int = region.plot_at_cell(Vector2i(rect.position.x, rect.end.y))
	if south_nb >= 0:
		region.plots[south_nb]["status"] = "player"
		region.plots[south_nb]["name"] = "Harlow"

	var summary: Array[Dictionary] = MapGrowth.sides_summary(world, region)
	assert_fn.call(summary.size() == 4, "MapGrowthInfo: summary covers all 4 sides")

	var by_side: Dictionary = {}
	for item: Dictionary in summary:
		by_side[str(item["side"])] = item

	# North of plot 0 is the region edge.
	var north: Dictionary = by_side["north"] as Dictionary
	assert_fn.call(not bool(north["can_buy"]), "MapGrowthInfo: north edge of region cannot be bought")
	assert_fn.call(str(north["reason"]) == "This is the edge of the region", "MapGrowthInfo: region edge gives plain reason")
	assert_fn.call(not bool(north["blocked_by_city"]), "MapGrowthInfo: region edge is not blocked by a city")
	assert_fn.call(int(north["price"]) == MapGrowth.price(world, "north"), "MapGrowthInfo: north includes its price")

	if east_nb >= 0:
		var east: Dictionary = by_side["east"] as Dictionary
		assert_fn.call(not bool(east["can_buy"]), "MapGrowthInfo: growth stops at neighbouring town")
		assert_fn.call(str(east["reason"]).contains("Millbrook"), "MapGrowthInfo: town block names the neighbour in plain words")
		assert_fn.call(bool(east["blocked_by_city"]) and bool(east["can_buy_connection"]), "MapGrowthInfo: town block flags that a connection can be bought instead")

	if south_nb >= 0:
		var south: Dictionary = by_side["south"] as Dictionary
		assert_fn.call(not bool(south["can_buy"]), "MapGrowthInfo: growth stops at neighbouring player city")
		assert_fn.call(str(south["reason"]).contains("Harlow"), "MapGrowthInfo: player city block names the city in plain words")
		assert_fn.call(bool(south["blocked_by_city"]) and bool(south["can_buy_connection"]), "MapGrowthInfo: player city block flags that a connection can be bought instead")

	# Free the south neighbour and check that buying becomes available with exact price.
	if south_nb >= 0:
		region.plots[south_nb]["status"] = "free"
		var south_open: Dictionary = MapGrowth.side_info(world, "south", region)
		assert_fn.call(bool(south_open["can_buy"]) and str(south_open["reason"]).is_empty(), "MapGrowthInfo: free neighbour side can be bought")
		assert_fn.call(int(south_open["price"]) == MapGrowth.price(world, "south"), "MapGrowthInfo: open side reports exact price")

		# Check insufficient funds reason.
		world.funds = 10
		var south_poor: Dictionary = MapGrowth.side_info(world, "south", region)
		assert_fn.call(not bool(south_poor["can_buy"]) and str(south_poor["reason"]).contains("money"), "MapGrowthInfo: low funds gives plain reason")
		assert_fn.call(not bool(south_poor["blocked_by_city"]), "MapGrowthInfo: low funds is not a neighbour-city block")


static func _test_grow_extends_historic_highway_and_rail(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(11, 64, 64)
	world.terrain.heights.fill(2.0)
	var info: Dictionary = CityStart.setup(world)
	var hw_side: String = str(info["highway_side"])
	var rail_side: String = str(info["rail_side"])
	var grown: SimWorld = MapGrowth.grow(world, hw_side)

	assert_fn.call(grown.neighbours.has_edge_connection(grown, "highway", hw_side), "MapGrowthInfo: historic highway extends to the new edge after buying land")
	var found_historic_on_new_edge: bool = false
	for t_v: Variant in grown.road_graph.extras.historic.keys():
		var t: Vector2i = t_v as Vector2i
		if (hw_side == "north" and t.y == 0) or (hw_side == "south" and t.y == grown.height - 1) or (hw_side == "west" and t.x == 0) or (hw_side == "east" and t.x == grown.width - 1):
			found_historic_on_new_edge = true
			break
	assert_fn.call(found_historic_on_new_edge, "MapGrowthInfo: extended historic highway stays marked historic at the new edge")

	if rail_side == hw_side:
		var rail_on_edge: bool = false
		for r: Dictionary in grown.transit.external_rails:
			for pt_v: Variant in (r.get("path", []) as Array):
				var pt: Vector2i = pt_v as Vector2i
				if (rail_side == "north" and pt.y == 0) or (rail_side == "south" and pt.y == grown.height - 1) or (rail_side == "west" and pt.x == 0) or (rail_side == "east" and pt.x == grown.width - 1):
					rail_on_edge = true
					break
		assert_fn.call(rail_on_edge, "MapGrowthInfo: historic railway extends to the new edge after buying land")
