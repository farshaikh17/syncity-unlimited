extends RefCounted


static func run(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(26, 48, 48)
	world.terrain.heights.fill(3.0)
	world.milestones.enforce_unlocks = false
	world.funds = 100000
	var bus: CommandBus = world.command_bus
	bus.place_road(Vector2i(0, 10), Vector2i(30, 10), "road")
	bus.place_road(Vector2i(8, 26), Vector2i(30, 26), "road")
	world.buildings[1] = {"origin": Vector2i(12, 9), "zone_cat": Zones.Category.COMMERCIAL, "jobs": 10}
	world.buildings[2] = {"origin": Vector2i(12, 25), "zone_cat": Zones.Category.INDUSTRIAL, "jobs": 15}
	world.goods.step(world)
	check.call(not world.goods.cut_off.has(1), "A shop on the road to a neighbour can receive goods")
	check.call(world.goods.cut_off.has(2), "A factory on an isolated road cannot send goods")
	bus.place_road(Vector2i(30, 10), Vector2i(30, 26), "street")
	world.goods.step_part(world, 0, 2)
	check.call(world.goods.cut_off.has(2), "The first slice leaves the previous month's result visible")
	world.goods.step_part(world, 1, 2)
	check.call(world.goods.cut_off.is_empty(), "The last slice publishes the connection for both businesses")
	bus.bulldoze(Rect2i(0, 10, 1, 1))
	world.goods.step(world)
	check.call(world.goods.cut_off.is_empty(), "The joined shop and factory can trade without the outside gate")
	bus.bulldoze(Rect2i(30, 18, 1, 1))
	world.goods.step(world)
	check.call(world.goods.cut_off == {1: true, 2: true}, "Cutting the street invalidates the cached road areas")
	world.buildings[2]["abandoned"] = true
	world.goods.step(world)
	check.call(not world.goods.cut_off.has(1), "An abandoned factory does not count as an operating supplier")
	world.traffic.freight_late = 0.25
	check.call(is_equal_approx(Goods.earnings(world), 0.95), "A quarter of deliveries running late costs five percent of earnings")
	world.traffic.freight_late = 0.0
	check.call(is_equal_approx(Goods.earnings(world), 1.0), "Clearing the delay restores full earnings")
