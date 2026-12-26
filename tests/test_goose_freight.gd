extends RefCounted


static func run(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(25, 64, 48)
	world.terrain.heights.fill(3.0)
	world.milestones.enforce_unlocks = false
	world.funds = 100000
	var bus: CommandBus = world.command_bus
	var gate: Vector2i = Vector2i(0, 20)
	bus.place_road(gate, Vector2i(58, 20), "road")
	var mill: int = _business(world, 22, Zones.Type.INDUSTRIAL_LOW, "ind_l_t1_2x2", 50)
	var shop: int = _business(world, 42, Zones.Type.COMMERCIAL_LOW, "com_l_t1_2x2", 200)
	var mill_road: Vector2i = world.traffic.building_road_tile(world.buildings[mill], world)
	var shop_road: Vector2i = world.traffic.building_road_tile(world.buildings[shop], world)
	var plan: Array[Dictionary] = Freight.plan(world)
	check.call(Freight.ways_out(world) == [gate], "Freight identifies the only road out of the map")
	check.call(is_equal_approx(_trucks(plan, mill_road, shop_road), 6.5), "The local shop takes 6.5 of the mill's ten daily truckloads")
	check.call(is_equal_approx(_trucks(plan, mill_road, gate), 3.5), "The other 3.5 loads go through the gate")
	check.call(is_equal_approx(_trucks(plan, gate, shop_road), 3.5), "Imports fill the shop's remaining shortage")
	check.call(plan == Freight.plan(world) and plan.size() == 3, "The same unchanged city generates the same three deliveries")

	world.buildings[mill]["abandoned"] = true
	plan = Freight.plan(world)
	check.call(plan.size() == 1 and is_equal_approx(_trucks(plan, gate, shop_road), 10.0), "An abandoned factory stops hauling and the shop imports all ten loads")
	world.buildings[mill]["abandoned"] = false
	world.buildings[shop]["abandoned"] = true
	plan = Freight.plan(world)
	check.call(plan.size() == 1 and is_equal_approx(_trucks(plan, mill_road, gate), 10.0), "An abandoned shop sends all the mill's production to the gate")
	bus.bulldoze(Rect2i(gate, Vector2i.ONE))
	check.call(Freight.ways_out(world).is_empty() and Freight.plan(world).is_empty(), "Without the gate or an operating destination, no route is generated")


static func _business(world: SimWorld, x: int, zone: int, def_id: String, jobs: int) -> int:
	var at: Vector2i = Vector2i(x, 18)
	world.command_bus.zone_area(Rect2i(at, Vector2i(2, 2)), zone)
	var lot: Dictionary = world.lot_subdivider.get_lot_at(at.x, at.y)
	var id: int = world.spawn_building(int(lot["id"]), world.building_registry.get_def(def_id), false)
	world.buildings[id]["jobs"] = jobs
	return id


static func _trucks(plan: Array[Dictionary], from: Vector2i, to: Vector2i) -> float:
	var trucks: float = 0.0
	for route: Dictionary in plan:
		if route["src"] == from and route["dst"] == to and route["kind"] == "freight":
			trucks += float(route["trucks"])
	return trucks
