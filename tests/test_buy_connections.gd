class_name TestBuyConnections
extends RefCounted
## Job 3: Buying another highway or railway connection: choose a map edge, see the route and the price first, then pay.


static func run(assert_fn: Callable) -> void:
	_test_preview_then_buy_highway_and_rail(assert_fn)
	_test_bridge_pricing_and_validation(assert_fn)


static func _test_preview_then_buy_highway_and_rail(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(19, 48, 48)
	world.terrain.heights.fill(2.0)
	world.milestones.enforce_unlocks = false
	var start_info: Dictionary = CityStart.setup(world)
	var hw_side: String = str(start_info.get("highway_side", "west"))
	var rail_side: String = str(start_info.get("rail_side", "west"))

	# Pick an edge that does not yet have a highway, and one that does not yet have a railway.
	var new_hw_side: String = _other_side(hw_side)
	var new_rail_side: String = _other_side(rail_side)

	var funds_before: int = world.funds
	var roads_before: int = world.road_graph.road_tiles.size()
	var rails_before: int = world.transit.external_rails.size()

	# Preview highway first: must return a route and price without mutating the map or funds.
	var hw_plan: Dictionary = world.neighbours.preview_connection(world, "highway", new_hw_side)
	assert_fn.call(bool(hw_plan.get("ok", false)), "BuyConn: highway preview succeeds on open edge")
	assert_fn.call((hw_plan.get("path", []) as Array).size() >= 2, "BuyConn: highway preview includes a route")
	assert_fn.call(int(hw_plan.get("price", 0)) > 0, "BuyConn: highway preview includes a positive price")
	assert_fn.call(world.funds == funds_before, "BuyConn: preview does not deduct funds")
	assert_fn.call(world.road_graph.road_tiles.size() == roads_before, "BuyConn: preview does not alter roads")

	# Now pay and build the highway connection via CommandBus.
	var hw_price: int = int(hw_plan["price"])
	var bought_hw: bool = world.command_bus.buy_connection("highway", new_hw_side)
	assert_fn.call(bought_hw, "BuyConn: buying previewed highway succeeds")
	assert_fn.call(world.funds == funds_before - hw_price, "BuyConn: exact highway price is deducted")
	assert_fn.call(world.neighbours.has_edge_connection(world, "highway", new_hw_side), "BuyConn: new edge now has a highway")
	assert_fn.call(world.neighbours.roads_out >= 2, "BuyConn: neighbours.roads_out increases after buying highway")
	var hw_path: Array = hw_plan["path"] as Array
	var first_hw: Vector2i = hw_path[0] as Vector2i
	assert_fn.call(not CityStart.is_historic_highway(world, first_hw), "BuyConn: bought highway is not marked historic")

	# Buying a second highway on the same edge is rejected with a plain reason.
	var dup_hw: Dictionary = world.neighbours.preview_connection(world, "highway", new_hw_side)
	assert_fn.call(not bool(dup_hw.get("ok", false)) and not str(dup_hw.get("problem", "")).is_empty(), "BuyConn: duplicate highway on same edge is rejected with reason")

	# Preview railway first, then pay and build it.
	var funds_mid: int = world.funds
	var rail_plan: Dictionary = world.neighbours.preview_connection(world, "rail", new_rail_side)
	assert_fn.call(bool(rail_plan.get("ok", false)), "BuyConn: railway preview succeeds on open edge")
	assert_fn.call((rail_plan.get("path", []) as Array).size() >= 2, "BuyConn: railway preview includes a route")
	assert_fn.call(int(rail_plan.get("price", 0)) > 0, "BuyConn: railway preview includes a positive price")
	assert_fn.call(world.transit.external_rails.size() == rails_before, "BuyConn: railway preview does not alter tracks")

	var rail_price: int = int(rail_plan["price"])
	var bought_rail: bool = world.command_bus.buy_connection("rail", new_rail_side)
	assert_fn.call(bought_rail, "BuyConn: buying previewed railway succeeds")
	assert_fn.call(world.funds == funds_mid - rail_price, "BuyConn: exact railway price is deducted")
	assert_fn.call(world.transit.external_rails.size() == rails_before + 1, "BuyConn: external_rails grows by 1")
	assert_fn.call(world.neighbours.has_edge_connection(world, "rail", new_rail_side), "BuyConn: new edge now has a railway")
	var first_rail: Vector2i = (rail_plan["path"] as Array)[0] as Vector2i
	assert_fn.call(not CityStart.is_historic_rail(world, first_rail), "BuyConn: bought railway is not marked historic")


static func _test_bridge_pricing_and_validation(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(23, 48, 48)
	world.terrain.heights.fill(2.0)
	# Carve a north-south river along the east side so an east highway must cross water.
	var stride: int = world.width + 1
	for y: int in range(world.height + 1):
		for x: int in range(36, 40):
			world.terrain.heights[y * stride + x] = -2.0
	world.funds = 100 # too low to afford
	var poor_plan: Dictionary = world.neighbours.preview_connection(world, "highway", "east")
	assert_fn.call(not bool(poor_plan.get("ok", false)), "BuyConn: cannot buy when funds are too low")
	assert_fn.call((poor_plan.get("path", []) as Array).size() >= 2 and int(poor_plan.get("price", 0)) > 100, "BuyConn: still previews route and price when funds are too low")
	assert_fn.call(int(poor_plan.get("bridges", 0)) > 0, "BuyConn: preview counts water bridge tiles")
	assert_fn.call(str(poor_plan.get("problem", "")).contains("money"), "BuyConn: low funds gives plain reason")
	assert_fn.call(not world.command_bus.buy_connection("highway", "east") and world.funds == 100, "BuyConn: purchase fails cleanly when unaffordable")

	# Invalid edge and kind fail cleanly.
	var bad_side: Dictionary = world.neighbours.preview_connection(world, "highway", "up")
	assert_fn.call(not bool(bad_side.get("ok", false)) and not str(bad_side.get("problem", "")).is_empty(), "BuyConn: invalid edge fails with plain reason")
	var bad_kind: Dictionary = world.neighbours.preview_connection(world, "ferry", "east")
	assert_fn.call(not bool(bad_kind.get("ok", false)) and not str(bad_kind.get("problem", "")).is_empty(), "BuyConn: invalid connection kind fails with plain reason")


static func _other_side(side: String) -> String:
	for s: String in NeighbourSystem.SIDES:
		if s != side:
			return s
	return "east"
