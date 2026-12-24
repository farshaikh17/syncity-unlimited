class_name TestGooseNeighbours extends RefCounted
## Tests for sim/neighbours.gd: count, units, set_deal, settle_month, supply_limit.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	var n: NeighbourSystem = world.neighbours

	# 1. No deals exist at the start.
	for kind: String in n.DEALS.keys():
		assert_fn.call(n.count(kind) == 0, "Neighbours: %s starts with 0 deals" % kind)

	# 2. setup() gave every side a neighbouring city name.
	assert_fn.call(n.city_names.size() == 4, "Neighbours: setup() names all 4 sides")

	# 3. With no road to the map edge nothing is connected and deals are refused.
	assert_fn.call(n.connected.is_empty(), "Neighbours: nothing connected before a road to the edge")
	assert_fn.call(not n.set_deal("buy_power", 1, world), "Neighbours: set_deal() refused with no connection")

	# 4. Build roads to all four map edges and refresh connections.
	world.command_bus.place_road(Vector2i(0, 10), Vector2i(31, 10), "street")
	world.command_bus.place_road(Vector2i(10, 0), Vector2i(10, 31), "street")
	n.refresh_connections(world)

	# 5. After roads to the edge, at least one side is connected.
	assert_fn.call(not n.connected.is_empty(), "Neighbours: sides connected after roads to the edge")
	assert_fn.call(n.roads_out > 0, "Neighbours: roads_out counts roads to the edge")

	# 6. A buy deal can be set when connected (next-door supply unknown -> allowed).
	assert_fn.call(n.set_deal("buy_power", 1, world), "Neighbours: set_deal() buy_power succeeds when connected")
	assert_fn.call(n.count("buy_power") == 1, "Neighbours: buy_power count is 1 after set_deal")
	assert_fn.call(n.units("buy_power") == 100, "Neighbours: units() is count times the deal unit")

	# 7. The deal amount is clamped to MAX_PER_KIND.
	assert_fn.call(n.set_deal("buy_power", 99, world), "Neighbours: set_deal() clamps to MAX_PER_KIND")
	assert_fn.call(n.count("buy_power") == 5, "Neighbours: buy_power count clamped to 5")

	# 8. An unknown kind is refused.
	assert_fn.call(not n.set_deal("nonsense", 1, world), "Neighbours: set_deal() refuses an unknown kind")

	# 9. With no region supply, the limit is -1 (no limit).
	assert_fn.call(n.supply_limit(world, "power") == -1, "Neighbours: supply_limit() is -1 with no neighbour supply")

	# 10. settle_month() charges for the active buy deal.
	var money: int = n.settle_month(world)
	assert_fn.call(money < 0, "Neighbours: settle_month() charges for bought power (%d)" % money)

