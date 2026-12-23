class_name TestRegionTrade
extends RefCounted
## Power sold between the player's own cities is real: never sold twice, never resold, and the seller gets the buyer's money.


static func run(assert_fn: Callable) -> void:
	var region: RegionMap = RegionMap.new()
	region.generate(7)
	# A seller with two neighbours that both want its power.
	var a: int = -1
	var buyers: Array[Dictionary] = []
	for p: Dictionary in region.plots:
		buyers = region.neighbours_of(int(p["id"]))
		if buyers.size() >= 2:
			a = int(p["id"])
			break
	var b: int = int(buyers[0]["id"])
	var c: int = int(buyers[1]["id"])
	# Only the player's cities trade here, so the numbers are easy to follow.
	for p: Dictionary in region.plots:
		p["status"] = "free"
		p["pop"] = 0
	var seller: SimWorld = _city(region, a)
	for i: int in range(3):
		seller.command_bus.place_service(Vector2i(20 + i * 5, 41), "coal_plant")
	region.record_world(seller, "user://a.city")
	assert_fn.call(region.free_supply(a, "power") == 600, "Trade: the seller has 600 power to spare (%d)" % region.free_supply(a, "power"))

	var first: SimWorld = _city(region, b)
	region.apply_to_world(first)
	assert_fn.call(first.command_bus.set_deal("buy_power", 5), "Trade: the first city buys 500")
	region.record_world(first, "user://b.city")
	region.settle_trade(first)
	assert_fn.call(int(region.plots[a]["owed"]) == 650, "Trade: a month of 500 power is worth $650 to the seller")
	assert_fn.call(region.free_supply(b, "power") == 0, "Trade: bought power can't be sold on")

	var second: SimWorld = _city(region, c)
	region.apply_to_world(second)
	assert_fn.call(not second.command_bus.set_deal("buy_power", 2) and second.command_bus.set_deal("buy_power", 1), "Trade: only 100 is left for the second city")
	region.record_world(second, "user://c.city")

	region.apply_to_world(seller)
	assert_fn.call(NeighbourSystem.exports(seller, "power") == 600, "Trade: the seller really gives 600 away")
	assert_fn.call(int(seller.utilities.get_balance(seller, "power_plant")["supply"]) == 0, "Trade: so it is not in its own network any more")
	var funds: int = seller.funds
	assert_fn.call(region.collect_owed(seller) == 650 and seller.funds == funds + 650 and region.collect_owed(seller) == 0, "Trade: the seller gets its money once")
	assert_fn.call(seller.neighbours.settle_month(seller) == 780, "Trade: while the seller is played it earns every month")
	region.settle_trade(seller)
	assert_fn.call(int(region.plots[b]["owed"]) == -650 and int(region.plots[c]["owed"]) == -130, "Trade: and the buyers pay for that month")
	var copy: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(seller))
	assert_fn.call(NeighbourSystem.exports(copy, "power") == 600, "Trade: sales between cities are saved")

	# The seller loses two of its three plants.
	for x: int in [20, 25]:
		seller.command_bus.bulldoze(Rect2i(x, 41, 2, 2))
	seller.neighbours.settle_month(seller)
	assert_fn.call(NeighbourSystem.exports(seller, "power") == 200, "Trade: a seller without plants gives only what it has")
	region.record_world(seller, "user://a.city")
	region.apply_to_world(first)
	first.neighbours.settle_month(first)
	assert_fn.call(first.neighbours.units("buy_power") == 100, "Trade: the buyer's deal shrinks with it (%d)" % first.neighbours.units("buy_power"))

	var lonely: SimWorld = _city(region, b)
	lonely.wide.neighbour_supply = {"south": {"power": 500, "water": 0}}
	lonely.neighbours.connected = ["north"] as Array[String]
	assert_fn.call(not lonely.neighbours.set_deal("buy_power", 1, lonely), "Trade: nobody sells where the region ends")
	_test_without_computer_towns(assert_fn)


static func _test_without_computer_towns(assert_fn: Callable) -> void:
	var region: RegionMap = RegionMap.new()
	region.generate(7)
	var town: int = -1
	for p: Dictionary in region.plots:
		if str(p["status"]) == "town" and region.neighbours_of(int(p["id"])).size() >= 2:
			town = int(p["id"])
			break
	var people: int = int(region.plots[town]["pop"])
	var here: int = int(region.neighbours_of(town)[0]["id"])
	region.plots[here]["status"] = "free"
	region.plots[here]["pop"] = 0
	var world: SimWorld = _city(region, here)
	region.record_world(world, "user://here.city")
	region.apply_to_world(world)
	assert_fn.call(world.neighbours.connected.size() == 4 and world.command_bus.set_deal("export_garbage", 1), "Towns on: roads lead to neighbours and deals work")
	region.set_computer_towns(false)
	region.apply_to_world(world)
	var living: int = 0
	for p: Dictionary in region.plots:
		living += 1 if int(p["pop"]) > 0 and str(p["status"]) != "player" else 0
	assert_fn.call(living == 0 and world.neighbours.connected.is_empty() and world.neighbours.deals.is_empty(), "Towns off: nobody lives next door and every deal ends")
	assert_fn.call(not world.command_bus.set_deal("buy_power", 1), "Towns off: no deal with anybody")
	assert_fn.call(world.neighbours.roads_out == 4, "Towns off: the roads still reach the wider world")
	region.step_month()
	assert_fn.call(int(region.plots[town]["pop"]) == 0, "Towns off: they don't grow either")
	# A city of the player's own there is a real neighbour again, with real power.
	var sister: SimWorld = _city(region, town)
	sister.command_bus.place_service(Vector2i(20, 41), "coal_plant")
	region.record_world(sister, "user://sister.city")
	region.apply_to_world(world)
	assert_fn.call(world.neighbours.connected.size() == 1 and world.command_bus.set_deal("buy_power", 1) and not world.command_bus.set_deal("buy_power", 3), "Towns off: the player's own city still trades, up to what it has")
	var again: RegionMap = RegionMap.new()
	again.from_dict(region.to_dict())
	assert_fn.call(not again.computer_towns, "Towns off: saved with the region")
	again.set_computer_towns(true)
	var back: int = 0
	for p: Dictionary in again.plots:
		back += 1 if str(p["status"]) == "town" else 0
	assert_fn.call(back > 0 and str(again.plots[town]["status"]) == "player" and people > 0, "Towns on again: they come back, but not where the player built (%d)" % back)


## Flat land with a road across the whole map both ways, so every side is connected.
static func _city(region: RegionMap, plot_id: int) -> SimWorld:
	var dims: Vector2i = region.plot_dims(plot_id)
	var world: SimWorld = SimWorld.new(5, dims.x, dims.y)
	world.terrain.heights.fill(2.0)
	world.milestones.unlock_all()
	world.funds = 500000
	world.command_bus.place_road(Vector2i(0, 40), Vector2i(dims.x - 1, 40), "road")
	world.command_bus.place_road(Vector2i(48, 0), Vector2i(48, dims.y - 1), "road")
	world.neighbours.refresh_connections(world)
	world.wide.plot_id = plot_id
	return world
