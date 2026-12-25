class_name TestFreight
extends RefCounted
## Trucks: from factories to shops, out of the city, and in when the city makes too little.


static func run(assert_fn: Callable) -> void:
	_test_ways(assert_fn)
	_test_port(assert_fn)
	_test_many_shops(assert_fn)
	_test_work_ahead(assert_fn)


static func _world(road_from: int) -> SimWorld:
	var world: SimWorld = SimWorld.new(9, 96, 64)
	world.milestones.enforce_unlocks = false
	world.terrain.heights.fill(2.0)
	world.funds = 5000000
	world.command_bus.place_road(Vector2i(road_from, 20), Vector2i(80, 20), "road")
	return world


static func _add(world: SimWorld, x: int, zone: Zones.Type, def_id: String, jobs: int) -> void:
	world.command_bus.zone_area(Rect2i(x, 18, 2, 2), zone)
	var bid: int = world.spawn_building(int(world.lot_subdivider.get_lot_at(x, 18)["id"]), world.building_registry.get_def(def_id), false)
	(world.buildings[bid] as Dictionary)["jobs"] = jobs


static func _sum(jobs: Array[Dictionary], edge_src: bool, edge_dst: bool) -> float:
	var total: float = 0.0
	for j: Dictionary in jobs:
		if ((j["src"] as Vector2i).x == 0) == edge_src and ((j["dst"] as Vector2i).x == 0) == edge_dst:
			total += float(j["trucks"])
	return total


static func _test_ways(assert_fn: Callable) -> void:
	var shut: SimWorld = _world(4)
	_add(shut, 30, Zones.Type.INDUSTRIAL_LOW, "ind_l_t1_2x2", 100)
	_add(shut, 60, Zones.Type.COMMERCIAL_LOW, "com_l_t1_2x2", 100)
	var plan: Array[Dictionary] = Freight.plan(shut)
	assert_fn.call(plan.size() == 1 and is_equal_approx(float(plan[0]["trucks"]), 20.0), "With no way out, all goods go to the shops")
	var open: SimWorld = _world(0)
	_add(open, 30, Zones.Type.INDUSTRIAL_LOW, "ind_l_t1_2x2", 100)
	_add(open, 60, Zones.Type.COMMERCIAL_LOW, "com_l_t1_2x2", 100)
	plan = Freight.plan(open)
	assert_fn.call(is_equal_approx(_sum(plan, false, true), 7.0) and is_equal_approx(_sum(plan, false, false), 13.0), "With a road to a neighbour, some of them are sold there")
	assert_fn.call(_sum(plan, true, false) == 0.0, "Nothing comes in while the factories make enough")
	open.traffic.step(open)
	assert_fn.call(roundi(open.traffic.truck_trips) == 20, "Every truck finds its way (%d)" % roundi(open.traffic.truck_trips))
	var road: Array[Vector2i] = []
	for x: int in range(30, -1, -1):
		road.append(Vector2i(x, 20))
	var info: Dictionary = VehiclePanel.describe(open, {"tiles": road, "body": VehicleModels.Body.TRUCK, "seed": 1})
	assert_fn.call(str(info["text"]).contains("out of the city"), "Clicking such a truck says where it goes")
	var shops: SimWorld = _world(0)
	_add(shops, 60, Zones.Type.COMMERCIAL_LOW, "com_l_t1_2x2", 100)
	assert_fn.call(is_equal_approx(_sum(Freight.plan(shops), true, false), 5.0), "Shops without factories are supplied from next door")


static func _test_port(assert_fn: Callable) -> void:
	var world: SimWorld = _world(0)
	_add(world, 60, Zones.Type.INDUSTRIAL_LOW, "ind_l_t1_2x2", 100)
	world.services.service_buildings[1] = {"def_id": "seaport", "origin": Vector2i(70, 21), "size": Vector2i(5, 4)}
	var plan: Array[Dictionary] = Freight.plan(world)
	assert_fn.call(plan.size() == 1 and (plan[0]["dst"] as Vector2i).x > 60, "A port nearby is used instead of the long road out")


static func _test_many_shops(assert_fn: Callable) -> void:
	var world: SimWorld = _world(4)
	for i: int in range(12):
		_add(world, 6 + i * 2, Zones.Type.INDUSTRIAL_LOW, "ind_l_t1_2x2", 30)
		_add(world, 40 + i * 2, Zones.Type.COMMERCIAL_LOW, "com_l_t1_2x2", 30)
	var plan: Array[Dictionary] = Freight.plan(world)
	var served: Dictionary = {}
	var trucks: float = 0.0
	for j: Dictionary in plan:
		served[j["dst"]] = true
		trucks += float(j["trucks"])
	assert_fn.call(served.size() >= 3, "Trucks visit several shops (%d)" % served.size())
	assert_fn.call(is_equal_approx(trucks, 72.0), "Grouping factories keeps every truck (%.1f)" % trucks)


## The game works out a few routes in each picture. However many that are, the city must come out the same.
static func _test_work_ahead(assert_fn: Callable) -> void:
	var seen: Array = []
	for usec: int in [-1, 0, 200]:
		var world: SimWorld = _world(0)
		for i: int in range(8):
			_add(world, 6 + i * 4, Zones.Type.INDUSTRIAL_LOW, "ind_l_t1_2x2", 30)
			_add(world, 42 + i * 4, Zones.Type.RESIDENTIAL_LOW, "res_l_t1_2x2", 0)
			world.aging.set_mix(world.buildings[world.buildings.keys()[-1]], world.aging.split_residents(40))
		var days: int = 0
		while days < 45:
			if usec < 0:
				world.tick(1)
				days += 1
				continue
			days += int(world.advance_part())
			world.work_ahead(usec)
		world.finish_day()
		seen.append([world.traffic.edge_volumes, world.traffic.truck_trips, world.state_hash()])
	assert_fn.call(float(seen[0][1]) > 0.0 and not (seen[0][0] as Dictionary).is_empty(), "The town has traffic")
	assert_fn.call(seen[0] == seen[1] and seen[0] == seen[2], "Working ahead between pictures changes nothing in the city")
