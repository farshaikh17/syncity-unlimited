class_name TestTrafficClock
extends RefCounted
## Rush hours, and the airport and seaport.


static func run(assert_fn: Callable) -> void:
	var night: float = TrafficClock.share(0.1)
	var morning: float = TrafficClock.share(8.0 / 24.0)
	var noon: float = TrafficClock.share(0.5)
	var evening: float = TrafficClock.share(17.3 / 24.0)
	assert_fn.call(morning > noon and noon > night, "Streets are busiest in the morning rush, quieter at noon, quietest at night (%.2f %.2f %.2f)" % [morning, noon, night])
	assert_fn.call(evening > noon, "The evening rush is busier than noon")
	assert_fn.call(morning <= 1.0 and night >= TrafficClock.NIGHT, "The share of cars stays between night level and 1")
	assert_fn.call(TrafficClock.is_rush_hour(8.0 / 24.0) and not TrafficClock.is_rush_hour(0.5), "Rush hours are 7-9 and 16:30-18:30")

	var world: SimWorld = SimWorld.new(1, 32, 32)
	var air: Dictionary = world.services.defs.get("airport", {}) as Dictionary
	var port: Dictionary = world.services.defs.get("seaport", {}) as Dictionary
	assert_fn.call(int(air.get("limit_offices", 0)) == 1500 and int(air.get("limit_shops", 0)) == 500, "The airport raises the office and shop limits")
	assert_fn.call(int(port.get("limit_industry", 0)) == 1500, "The seaport raises the industry limit")
	var fallback: int = LandmarkBuilder.get_mesh("unknown", Vector2i(2, 2), 8.0).surface_get_array_len(0)
	assert_fn.call(LandmarkBuilder.get_mesh("airport", Vector2i(20, 12), 8.0).surface_get_array_len(0) > fallback * 2, "The airport has its own model")
	test_noise(assert_fn)
	test_junctions(assert_fn)
	test_overpass(assert_fn)
	test_vehicle_panel(assert_fn)
	test_person_day(assert_fn)
	test_interchange(assert_fn)
	test_cloverleaf(assert_fn)
	test_trumpet(assert_fn)
	test_truck_ban(assert_fn)
	test_bend(assert_fn)
	test_snap(assert_fn)
	test_retype(assert_fn)
	assert_fn.call(LandmarkBuilder.get_mesh("seaport", Vector2i(12, 8), 8.0).surface_get_array_len(0) > fallback * 2, "The seaport has its own model")


static func test_noise(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(2, 32, 32)
	world.terrain.heights.fill(2.0)
	world.funds = 1.0e9
	world.milestones.enforce_unlocks = false
	world.command_bus.place_road(Vector2i(4, 8), Vector2i(28, 8), "street")
	world.command_bus.place_road(Vector2i(4, 20), Vector2i(28, 20), "avenue")
	for x: int in range(4, 29):
		world.traffic_layer.set_value(x, 8, 200.0)
		world.traffic_layer.set_value(x, 20, 200.0)
	LandValueSystem.step_base_rows(world, 0, 32)
	var quiet: float = world.land_value_layer.get_value(16, 14)
	var street: float = world.land_value_layer.get_value(16, 8)
	var avenue: float = world.land_value_layer.get_value(16, 20)
	assert_fn.call(street < quiet - 20.0, "A busy street has a lower land value than quiet land (%.0f against %.0f)" % [street, quiet])
	assert_fn.call(avenue > street + 10.0, "Trees on an avenue soften the noise (%.0f against %.0f)" % [avenue, street])


static func test_junctions(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(2, 32, 32)
	world.terrain.heights.fill(2.0)
	world.funds = 100000
	world.milestones.enforce_unlocks = false
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(20, 10), "street")
	world.command_bus.place_road(Vector2i(12, 4), Vector2i(12, 16), "street")
	var rg: RoadGraph = world.road_graph
	var j: Vector2i = Vector2i(12, 10)
	assert_fn.call(rg.is_junction(j) and rg.junction_control(j) == "stop", "A crossing of streets starts with stop signs")
	var before: float = float(rg.junction_info(j, {})["limit"])
	var funds: int = world.funds
	assert_fn.call(world.command_bus.set_junction(j, "lights"), "Traffic lights can be set at a junction")
	assert_fn.call(rg.junction_control(j) == "lights" and float(rg.junction_info(j, {})["limit"]) > before * 1.5, "Traffic lights pass more cars than stop signs")
	assert_fn.call(world.funds == funds - 800, "Traffic lights cost $800")
	assert_fn.call(not world.command_bus.set_junction(Vector2i(8, 10), "lights"), "A plain bit of road is not a junction")
	var quiet: float = float(rg.junction_info(j, {})["delay_min"])
	var busy: float = float(rg.junction_info(j, {j: float(rg.junction_info(j, {})["limit"]) * 1.5})["delay_min"])
	assert_fn.call(busy > quiet * 3.0, "A busy junction costs every car more time (%.2f against %.2f minutes)" % [busy, quiet])
	world.command_bus.set_junction(j, "auto")
	assert_fn.call(rg.junction_control(j) == "stop", "Giving the choice back returns to the automatic control")
	# One-way streets can be turned around
	world.command_bus.place_shaped_road(Vector2i(4, 22), Vector2i(20, 22), "street", "straight", true, "ground")
	var tile: Vector2i = Vector2i(10, 22)
	var d0: int = int(rg.extras.one_way[tile])
	assert_fn.call(world.command_bus.flip_one_way(tile), "A one-way street can be turned around")
	assert_fn.call(int(rg.extras.one_way[tile]) == (d0 + 2) % 4, "Cars now go the other way")
	assert_fn.call(not world.command_bus.flip_one_way(Vector2i(8, 10)), "A two-way street has nothing to turn")
	# Saved with the city
	world.command_bus.set_junction(j, "lights")
	var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	assert_fn.call(loaded.road_graph.junction_control(j) == "lights", "Junction control survives a save")


static func test_overpass(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(3, 40, 40)
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	world.milestones.enforce_unlocks = false
	var rg: RoadGraph = world.road_graph
	world.command_bus.place_road(Vector2i(14, 4), Vector2i(14, 20), "street")
	world.command_bus.place_shaped_road(Vector2i(8, 7), Vector2i(20, 7), "road", "straight", false, "bridge")
	assert_fn.call(not rg.extras.span.has(Vector2i(14, 7)) or rg.get_road_type(Vector2i(14, 7)) == "street", "A deck over a road leaves the road in place")
	assert_fn.call(rg.extras.span.has(Vector2i(14, 7)), "A bridge can pass over a road")
	var a: Vector2i = Vector2i(9, 7)
	var b: Vector2i = Vector2i(19, 7)
	var path: Dictionary = rg.find_shortest_path(a, b)
	assert_fn.call(not (path.get("tiles", []) as Array).is_empty(), "Cars can drive over the deck")
	assert_fn.call(not (path.get("tiles", []) as Array).has(Vector2i(14, 7)), "The deck does not join the road below")
	var south: Dictionary = rg.find_shortest_path(Vector2i(14, 4), Vector2i(14, 20))
	assert_fn.call(not (south.get("tiles", []) as Array).is_empty() and (south["tiles"] as Array).has(Vector2i(14, 7)), "The road below still runs straight through")
	assert_fn.call(rg.get_level(Vector2i(14, 7)) == RoadGraph.LEVEL_GROUND, "The ground road stays on the ground")
	# Same network as a full rebuild
	var before: int = rg.edges.size()
	var before_tiles: Array = []
	for e: Dictionary in rg.edges:
		before_tiles.append((e["tiles"] as Array).duplicate())
	rg.rebuild_graph()
	var same: bool = rg.edges.size() == before
	if same:
		for i: int in range(before):
			if (rg.edges[i]["tiles"] as Array) != before_tiles[i]:
				same = false
	assert_fn.call(same, "A bridge over a road gives the same network as a full rebuild")
	# Saved with the city
	var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	assert_fn.call(loaded.road_graph.extras.span.has(Vector2i(14, 7)), "The deck survives a save")
	# Taking the bridge away leaves the road
	world.command_bus.bulldoze(Rect2i(10, 7, 1, 1))
	assert_fn.call(rg.has_road(Vector2i(14, 4)) and rg.find_shortest_path(Vector2i(14, 4), Vector2i(14, 20)).get("tiles", []).size() > 0, "Removing part of the bridge leaves the road below")


static func test_vehicle_panel(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(4, 32, 32)
	world.terrain.heights.fill(2.0)
	world.funds = 100000
	world.milestones.enforce_unlocks = false
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(20, 10), "street")
	var tiles: Array[Vector2i] = []
	for x: int in range(4, 21):
		tiles.append(Vector2i(x, 10))
	var car: Dictionary = VehiclePanel.describe(world, {"tiles": tiles, "body": VehicleModels.Body.SEDAN, "seed": 12345, "key": 1})
	assert_fn.call(str(car["title"]).contains(" ") and str(car["text"]).contains("Home:") and str(car["text"]).contains("Work:"), "A clicked car shows a name, a home and a workplace")
	var again: Dictionary = VehiclePanel.describe(world, {"tiles": tiles, "body": VehicleModels.Body.SEDAN, "seed": 12345, "key": 1})
	assert_fn.call(str(again["title"]) == str(car["title"]), "The same car always has the same driver")
	var truck: Dictionary = VehiclePanel.describe(world, {"tiles": tiles, "body": VehicleModels.Body.TRUCK, "seed": 1, "key": 2})
	assert_fn.call(str(truck["title"]) == "Delivery truck", "A truck is a delivery truck")


static func test_person_day(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(6, 48, 32)
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	world.milestones.enforce_unlocks = false
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(40, 10), "road")
	world.command_bus.zone_area(Rect2i(4, 11, 8, 1), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(30, 11, 8, 1), Zones.Type.COMMERCIAL_LOW)
	world.command_bus.zone_area(Rect2i(14, 8, 6, 1), Zones.Type.COMMERCIAL_LOW)
	for lid_v: Variant in world.lot_subdivider.lots.keys():
		var lot: Dictionary = world.lot_subdivider.lots[lid_v] as Dictionary
		var def_id: String = "res_l_t1_1x1" if (lot["origin"] as Vector2i).x < 13 else "com_l_t1_1x1"
		var bid: int = world.spawn_building(int(lid_v), world.building_registry.get_def(def_id), false)
		if bid >= 0 and def_id.begins_with("res"):
			world.aging.set_mix(world.buildings[bid], world.aging.split_residents(6))
	world.traffic.step(world)
	var day: Dictionary = PersonDay.plan(world, Vector2i(6, 10), 5)
	assert_fn.call(bool(day.get("ok", false)), "A person on a street beside homes has a day: %s" % str(day.get("why", "")))
	if not bool(day.get("ok", false)):
		return
	var stops: Array = day["stops"] as Array
	assert_fn.call(str((stops[0] as Dictionary)["place"]) == "Home" and str((stops[stops.size() - 1] as Dictionary)["place"]) == "Home", "The day starts and ends at home")
	assert_fn.call(stops.size() >= 3, "The simulated trips give this person somewhere to go (%d stops, note: %s)" % [stops.size(), str(day.get("note", ""))])
	var work: Dictionary = stops[1] as Dictionary
	assert_fn.call(str(work["place"]) == "Work" or str(work["place"]) == "School", "The first outing is work or school")
	var again: Dictionary = PersonDay.plan(world, Vector2i(6, 10), 5)
	assert_fn.call(str(again["name"]) == str(day["name"]) and str(PersonDay.describe(again, 10.0)) == str(PersonDay.describe(day, 10.0)), "The same person always has the same day")
	assert_fn.call(PersonDay.stop_at(day, 3.0) == 0 and PersonDay.stop_at(day, 10.0) == 1 and PersonDay.stop_at(day, 23.0) == stops.size() - 1, "The clock decides where they are")
	assert_fn.call(not bool(PersonDay.plan(world, Vector2i(44, 28), 1).get("ok", true)), "Far from any home there is nobody to follow")
	assert_fn.call(str(PersonDay.describe(day, 10.0)).contains("Now 10:00"), "The text says what they are doing now")
	var film: Array[Dictionary] = PersonJourney.steps(day)
	assert_fn.call(film.size() == stops.size() * 2 - 1, "A stay at every place and a trip between each pair")
	var total: float = 0.0
	for step: Dictionary in film:
		total += float(step["seconds"])
	var going: Dictionary = PersonJourney.sample(film, PersonJourney.STAY_SECONDS + float(film[1]["seconds"]) * 0.5)
	assert_fn.call(bool(going["go"]) and int(going["stop"]) == 1 and (going["at"] as Vector2).distance_to(Vector2((stops[0] as Dictionary)["tile"] as Vector2i)) > 1.0, "Half way through the first trip they have left home")
	var ended: Dictionary = PersonJourney.sample(film, total + 1.0)
	assert_fn.call(bool(ended["done"]) and Vector2i(ended["at"] as Vector2) == ((stops[0] as Dictionary)["tile"] as Vector2i), "The day ends back home")


static func test_interchange(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	world.milestones.enforce_unlocks = false
	var rg: RoadGraph = world.road_graph
	world.command_bus.place_road(Vector2i(24, 6), Vector2i(24, 40), "road")
	var c: Vector2i = Vector2i(24, 22)
	var info: Dictionary = RoadBuilder.check_interchange(world, c, 0)
	assert_fn.call(bool(info["ok"]) and int(info["cost"]) > 0, "A diamond interchange fits over a straight road (%s)" % str(info["reason"]))
	assert_fn.call(not bool(RoadBuilder.check_interchange(world, Vector2i(10, 10), 0)["ok"]), "No interchange where there is no road")
	var blocked: SimWorld = SimWorld.new(5, 48, 48)
	blocked.terrain.heights.fill(2.0)
	blocked.funds = 1000000
	blocked.milestones.enforce_unlocks = false
	blocked.command_bus.place_road(Vector2i(24, 6), Vector2i(24, 40), "road")
	blocked.command_bus.place_service(Vector2i(26, 20), "park")
	assert_fn.call(not bool(RoadBuilder.check_interchange(blocked, Vector2i(24, 22), 0)["ok"]), "A slip road cannot go over a park or any other service")
	var before: int = world.funds
	assert_fn.call(world.command_bus.place_interchange(c, 0), "The interchange can be built")
	assert_fn.call(world.funds == before - int(info["cost"]), "It costs what the preview said")
	var west: Vector2i = Vector2i(20, 22)
	var east: Vector2i = Vector2i(28, 22)
	assert_fn.call(rg.has_road(west) and rg.get_road_type(west) == "highway" and rg.get_level(c + Vector2i(2, 0)) == RoadGraph.LEVEL_RAMP, "A highway with a ramp runs across")
	assert_fn.call(not (rg.find_shortest_path(west, east).get("tiles", []) as Array).has(c), "Highway traffic passes over the road, not through it")
	var onto: Dictionary = rg.find_shortest_path(Vector2i(24, 14), east)
	assert_fn.call(bool(onto.get("reachable", false)) and (onto["tiles"] as Array).size() > 0, "Cars can go from the road up the slip road onto the highway")
	var off: Dictionary = rg.find_shortest_path(west, Vector2i(24, 30))
	assert_fn.call(bool(off.get("reachable", false)), "Cars can come off the highway onto the road")
	var rebuilt: int = rg.edges.size()
	rg.rebuild_graph()
	assert_fn.call(rg.edges.size() == rebuilt, "The interchange gives the same network as a full rebuild")


static func test_cloverleaf(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 5000000
	world.milestones.enforce_unlocks = false
	var rg: RoadGraph = world.road_graph
	world.command_bus.place_road(Vector2i(24, 4), Vector2i(24, 44), "road")
	var c: Vector2i = Vector2i(24, 24)
	var info: Dictionary = RoadBuilder.check_interchange(world, c, 0, "cloverleaf")
	assert_fn.call(bool(info["ok"]) and int(info["cost"]) > 0, "A cloverleaf fits over a straight road (%s)" % str(info["reason"]))
	var before: int = world.funds
	assert_fn.call(world.command_bus.place_interchange(c, 0, "cloverleaf"), "The cloverleaf can be built (%s)" % world.last_action_error)
	assert_fn.call(world.funds == before - int(info["cost"]), "It costs what the preview said")
	var west: Vector2i = c + Vector2i(-8, 0)
	var east: Vector2i = c + Vector2i(8, 0)
	var north: Vector2i = c + Vector2i(0, -10)
	var south: Vector2i = c + Vector2i(0, 10)
	assert_fn.call(not (rg.find_shortest_path(west, east).get("tiles", []) as Array).has(c), "Highway traffic passes over the road, not through it")
	assert_fn.call(not (rg.find_shortest_path(north, south).get("tiles", []) as Array).is_empty(), "Traffic on the road still goes straight through under the highway")
	for from_tile: Vector2i in [west, east]:
		for to_tile: Vector2i in [north, south]:
			assert_fn.call(bool(rg.find_shortest_path(from_tile, to_tile).get("reachable", false)), "A car on the highway at %s can turn onto the road at %s" % [from_tile, to_tile])
			assert_fn.call(bool(rg.find_shortest_path(to_tile, from_tile).get("reachable", false)), "A car on the road at %s can join the highway at %s" % [to_tile, from_tile])
	var one_ways: int = rg.extras.one_way.size()
	assert_fn.call(one_ways >= 4 * 9 + 4 * 11, "The loops and ramps are one-way (%d tiles)" % one_ways)
	var rebuilt: int = rg.edges.size()
	rg.rebuild_graph()
	assert_fn.call(rg.edges.size() == rebuilt, "The cloverleaf gives the same network as a full rebuild")
	# A park in the way stops it.
	var blocked: SimWorld = SimWorld.new(5, 48, 48)
	blocked.terrain.heights.fill(2.0)
	blocked.funds = 5000000
	blocked.milestones.enforce_unlocks = false
	blocked.command_bus.place_road(Vector2i(24, 4), Vector2i(24, 44), "road")
	blocked.command_bus.place_service(Vector2i(30, 20), "park")
	assert_fn.call(not bool(RoadBuilder.check_interchange(blocked, c, 0, "cloverleaf")["ok"]), "A cloverleaf cannot go over a park")


static func test_trumpet(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 64, 64)
	world.terrain.heights.fill(2.0)
	world.funds = 5000000
	world.milestones.enforce_unlocks = false
	var rg: RoadGraph = world.road_graph
	world.command_bus.place_road(Vector2i(32, 8), Vector2i(32, 30), "highway")
	var c: Vector2i = Vector2i(32, 30)
	assert_fn.call(not bool(RoadBuilder.check_interchange(world, Vector2i(32, 20), 0, "trumpet")["ok"]), "A trumpet needs the end of a road, not a tile in the middle")
	var info: Dictionary = RoadBuilder.check_interchange(world, c, 0, "trumpet")
	assert_fn.call(bool(info["ok"]) and int(info["cost"]) > 0, "A trumpet fits at the end of a straight road (%s)" % str(info["reason"]))
	var before: int = world.funds
	assert_fn.call(world.command_bus.place_interchange(c, 0, "trumpet"), "The trumpet can be built (%s)" % world.last_action_error)
	assert_fn.call(world.funds == before - int(info["cost"]), "It costs what the preview said (%d)" % (before - world.funds))
	var west: Vector2i = Vector2i(20, 35)
	var east: Vector2i = Vector2i(44, 35)
	var stem: Vector2i = Vector2i(32, 10)
	assert_fn.call(bool(rg.find_shortest_path(west, east).get("reachable", false)) and bool(rg.find_shortest_path(east, west).get("reachable", false)), "The through highway carries traffic both ways")
	assert_fn.call(bool(rg.find_shortest_path(west, stem).get("reachable", false)), "Eastbound traffic can turn off onto the stem (right turn)")
	assert_fn.call(bool(rg.find_shortest_path(stem, east).get("reachable", false)), "The stem can join the highway going east (right turn)")
	assert_fn.call(bool(rg.find_shortest_path(east, stem).get("reachable", false)), "Westbound traffic can turn onto the stem (left turn, by the loop)")
	assert_fn.call(bool(rg.find_shortest_path(stem, west).get("reachable", false)), "The stem can join the highway going west (left turn, by the loop)")
	var left_off: Array = rg.find_shortest_path(east, stem).get("tiles", []) as Array
	assert_fn.call(left_off.has(Vector2i(28, 39)) or left_off.has(Vector2i(28, 31)) or left_off.size() > 40, "The left turn goes round the loop, over the highway")
	var rebuilt: int = rg.edges.size()
	rg.rebuild_graph()
	assert_fn.call(rg.edges.size() == rebuilt, "The trumpet gives the same network as a full rebuild")


static func test_truck_ban(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(6, 32, 32)
	world.terrain.heights.fill(2.0)
	world.funds = 100000
	world.milestones.enforce_unlocks = false
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(20, 10), "street")
	world.command_bus.place_road(Vector2i(12, 4), Vector2i(12, 16), "street")
	var rg: RoadGraph = world.road_graph
	assert_fn.call(not world.command_bus.toggle_truck_ban(Vector2i(12, 10)), "A junction cannot take a truck ban, only the road between junctions")
	assert_fn.call(world.command_bus.toggle_truck_ban(Vector2i(8, 10)), "Trucks can be banned from a road")
	assert_fn.call(rg.extras.no_trucks.has(Vector2i(6, 10)) and rg.extras.no_trucks.has(Vector2i(10, 10)), "The whole stretch between junctions is banned")
	assert_fn.call(not rg.extras.no_trucks.has(Vector2i(16, 10)), "The next stretch is not")
	var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	assert_fn.call(loaded.road_graph.extras.no_trucks.has(Vector2i(8, 10)), "A truck ban survives a save")
	assert_fn.call(world.command_bus.toggle_truck_ban(Vector2i(8, 10)) and rg.extras.no_trucks.is_empty(), "Clicking again lets trucks back on")


static func test_retype(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	world.milestones.enforce_unlocks = false
	world.command_bus.place_shaped_road(Vector2i(10, 20), Vector2i(30, 20), "street", "straight", true)
	world.command_bus.place_road(Vector2i(20, 10), Vector2i(20, 30), "street")
	world.command_bus.toggle_truck_ban(Vector2i(15, 20))
	world.command_bus.set_junction(Vector2i(20, 20), "lights")
	var rg: RoadGraph = world.road_graph
	assert_fn.call(rg.extras.one_way.has(Vector2i(12, 20)), "The one-way street starts one-way")
	world.command_bus.place_shaped_road(Vector2i(10, 20), Vector2i(30, 20), "avenue", "straight", false, "ground", Vector2i(-1, -1), true)
	assert_fn.call(rg.get_road_type(Vector2i(12, 20)) == "avenue", "Drawing an avenue over the street upgrades it in place")
	assert_fn.call(rg.extras.one_way.has(Vector2i(12, 20)), "An upgrade keeps the one-way direction")
	assert_fn.call(rg.extras.no_trucks.size() > 0, "An upgrade keeps the truck ban")
	assert_fn.call(rg.junction_control(Vector2i(20, 20)) == "lights", "An upgrade keeps the junction setting")
	assert_fn.call(bool(rg.find_shortest_path(Vector2i(10, 20), Vector2i(30, 20))["reachable"]) and not bool(rg.find_shortest_path(Vector2i(30, 20), Vector2i(10, 20))["reachable"]), "After the upgrade traffic still only goes the one-way direction")


static func test_snap(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	world.milestones.enforce_unlocks = false
	world.command_bus.place_road(Vector2i(10, 20), Vector2i(30, 20), "road")
	assert_fn.call(world.road_graph.nearest_node(Vector2i(31, 21), 2) == Vector2i(30, 20), "A click just beside a road end snaps onto that end")
	assert_fn.call(world.road_graph.nearest_node(Vector2i(40, 40), 2) == Vector2i(-1, -1), "Far from any road end nothing snaps")
	assert_fn.call(world.road_graph.end_direction(Vector2i(30, 20)) == Vector2i(1, 0), "A road ending going east continues east")
	assert_fn.call(world.road_graph.end_direction(Vector2i(10, 20)) == Vector2i(-1, 0), "A road ending going west continues west")


static func test_bend(assert_fn: Callable) -> void:
	var bounds: Rect2i = Rect2i(0, 0, 64, 64)
	var a: Vector2i = Vector2i(10, 40)
	var b: Vector2i = Vector2i(40, 40)
	var via: Vector2i = Vector2i(25, 10)
	var tiles: Array[Vector2i] = RoadShapes.tiles_for(RoadShapes.Shape.BEND, a, b, bounds, via)
	assert_fn.call(tiles.size() > 30 and tiles[0] == a and tiles[tiles.size() - 1] == b, "A bent road runs from the first click to the last")
	var joined: bool = true
	for i: int in range(1, tiles.size()):
		if absi(tiles[i].x - tiles[i - 1].x) + absi(tiles[i].y - tiles[i - 1].y) != 1:
			joined = false
	assert_fn.call(joined, "A bent road has no gaps or diagonal jumps")
	var top: int = 99
	for t: Vector2i in tiles:
		top = mini(top, t.y)
	assert_fn.call(top < 30 and top > 10, "It bends towards the middle click without going through it (highest row %d)" % top)
	var world: SimWorld = SimWorld.new(8, 64, 64)
	world.terrain.heights.fill(2.0)
	world.funds = 100000
	world.milestones.enforce_unlocks = false
	assert_fn.call(world.command_bus.place_shaped_road(a, b, "street", "bend", false, "ground", via), "A bent road can be built")
	assert_fn.call(world.road_graph.has_road(tiles[tiles.size() / 2]) and world.road_graph.find_shortest_path(a, b).get("reachable", false), "Cars can drive the whole bend")
