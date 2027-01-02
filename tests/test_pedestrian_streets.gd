class_name TestPedestrianStreets
extends RefCounted
## Pedestrian streets: a footpath that joins a normal road within a short walk gives the buildings beside it access. Homes, shops,
## offices, parks and small services front onto it and grow there; industry and vehicle stations still need a road. It carries power
## and water, its road is where deliveries come in, shops and homes beside it gain, and old saves and old footpaths keep working.


static func run(assert_fn: Callable) -> void:
	_test_street_and_lots(assert_fn)
	_test_reach_limit_and_unconnected(assert_fn)
	_test_industry_and_vehicle_stations_need_a_road(assert_fn)
	_test_power_water_and_cutting(assert_fn)
	_test_bonuses_and_walking(assert_fn)
	_test_growth_and_traffic(assert_fn)
	_test_save_and_old_footpaths(assert_fn)


static func _city() -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 64, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(40, 10), "street")
	return world


static func _path(world: SimWorld, from: Vector2i, to: Vector2i) -> bool:
	return WalkPaths.apply(world, {"kind": "footpath", "from": from, "to": to})


static func _test_street_and_lots(assert_fn: Callable) -> void:
	var world: SimWorld = _city()
	assert_fn.call(_path(world, Vector2i(20, 11), Vector2i(20, 20)), "A footpath can be laid from a road into empty land")
	assert_fn.call(WalkPaths.is_street(world, Vector2i(20, 11)) and WalkPaths.is_street(world, Vector2i(20, 20)), "A footpath that joins a road is a pedestrian street")
	world.command_bus.zone_area(Rect2i(21, 12, 3, 7), Zones.Type.RESIDENTIAL_LOW)
	var lot: Dictionary = world.lot_subdivider.get_lot_at(21, 12)
	assert_fn.call(not lot.is_empty(), "Homes can be zoned beside a pedestrian street and get a plot there, with no road beside them")
	assert_fn.call(not world.road_graph.has_road(Vector2i(20, 12)) and not world.road_graph.has_road(Vector2i(21, 11)), "That plot really has no road next to it")
	assert_fn.call(lot.get("facing", Vector2i.ZERO) == Vector2i(-1, 0), "The plot faces the pedestrian street")
	assert_fn.call(lot.get("walk_front", Vector2i(-1, -1)) == Vector2i(20, 12), "The plot remembers the footpath tile it fronts")
	assert_fn.call(lot.get("road_tile", Vector2i(-1, -1)) == Vector2i(20, 10), "Its road tile is the road the street joins, where trucks come in")
	assert_fn.call(world.lot_subdivider.lot_touches_road(lot, world.road_graph), "A plot on a pedestrian street counts as having access")
	assert_fn.call(world.lot_subdivider.get_lot_at(20, 12).is_empty(), "Nothing is built on the footpath itself")
	for zone: int in [Zones.Type.COMMERCIAL_LOW, Zones.Type.COMMERCIAL_HIGH]:
		var w2: SimWorld = _city()
		_path(w2, Vector2i(20, 11), Vector2i(20, 20))
		w2.command_bus.zone_area(Rect2i(21, 12, 3, 7), zone)
		assert_fn.call(not w2.lot_subdivider.get_lot_at(21, 12).is_empty(), "Shops and offices (zone %d) may front onto a pedestrian street" % zone)


static func _test_reach_limit_and_unconnected(assert_fn: Callable) -> void:
	var world: SimWorld = _city()
	_path(world, Vector2i(20, 11), Vector2i(20, 28))
	assert_fn.call(WalkPaths.is_street(world, Vector2i(20, 11 + WalkPaths.STREET_REACH - 1)), "The footpath counts up to %d tiles from the road" % WalkPaths.STREET_REACH)
	assert_fn.call(not WalkPaths.is_street(world, Vector2i(20, 11 + WalkPaths.STREET_REACH)), "Further than that it is only a footpath, not a street buildings may front")
	assert_fn.call(not WalkPaths.is_street(world, Vector2i(20, 28)), "The far end of a long footpath is not a street")
	world.command_bus.zone_area(Rect2i(21, 26, 3, 3), Zones.Type.RESIDENTIAL_LOW)
	assert_fn.call(world.lot_subdivider.get_lot_at(21, 26).is_empty(), "No plot grows beside the part that is too far from a road")
	# A footpath that touches no road at all.
	var lone: SimWorld = _city()
	_path(lone, Vector2i(45, 25), Vector2i(45, 30))
	assert_fn.call(not WalkPaths.is_street(lone, Vector2i(45, 27)), "A footpath that joins no road is not a street")
	lone.command_bus.zone_area(Rect2i(46, 25, 2, 5), Zones.Type.RESIDENTIAL_LOW)
	assert_fn.call(lone.lot_subdivider.get_lot_at(46, 25).is_empty(), "Nothing grows beside a footpath that joins no road")
	# A footpath that only touches a highway is not joined to a road deliveries can use.
	var hw: SimWorld = _city()
	hw.command_bus.place_road(Vector2i(4, 30), Vector2i(40, 30), "highway")
	_path(hw, Vector2i(20, 29), Vector2i(20, 24))
	assert_fn.call(not WalkPaths.is_street(hw, Vector2i(20, 26)), "A footpath that touches only a highway is not a pedestrian street")


static func _test_industry_and_vehicle_stations_need_a_road(assert_fn: Callable) -> void:
	var world: SimWorld = _city()
	_path(world, Vector2i(20, 11), Vector2i(20, 20))
	world.command_bus.zone_area(Rect2i(21, 12, 3, 7), Zones.Type.INDUSTRIAL_LOW)
	assert_fn.call(world.lot_subdivider.get_lot_at(21, 12).is_empty(), "Industry gets no plot on a pedestrian street: it needs a road")
	var fake: Dictionary = {"origin": Vector2i(21, 12), "size": Vector2i(2, 2), "zone_type": Zones.Type.INDUSTRIAL_LOW}
	assert_fn.call(not world.lot_subdivider.lot_touches_road(fake, world.road_graph), "Industry does not count a pedestrian street as access")
	fake["zone_type"] = Zones.Type.RESIDENTIAL_LOW
	assert_fn.call(world.lot_subdivider.lot_touches_road(fake, world.road_graph), "Homes do")
	# Services: a park beside the street works, a fire station does not.
	var park_id: String = "park"
	var fire_id: String = "fire_station"
	assert_fn.call(world.services.has_def(park_id) and world.services.has_def(fire_id), "The park and fire station definitions exist")
	var sv: ServicesSystem = world.services
	assert_fn.call(sv._beside_road(world, Vector2i(21, 15), Vector2i(2, 2), "park"), "A small park beside a pedestrian street has its way out")
	assert_fn.call(not sv._beside_road(world, Vector2i(21, 15), Vector2i(2, 2), "fire"), "A fire station needs a real road, a pedestrian street is not enough")
	assert_fn.call(not sv._beside_road(world, Vector2i(21, 15), Vector2i(2, 2), "garbage"), "A garbage depot needs a real road too")
	assert_fn.call(not sv._beside_road(world, Vector2i(30, 25), Vector2i(2, 2), "park"), "A park far from any road or street has no way out")


static func _test_power_water_and_cutting(assert_fn: Callable) -> void:
	var world: SimWorld = _city()
	world.command_bus.place_service(Vector2i(3, 10), "wind_turbine")
	world.command_bus.place_service(Vector2i(3, 11), "water_tower")
	_path(world, Vector2i(20, 11), Vector2i(20, 20))
	assert_fn.call(world.lot_has_power(Vector2i(20, 18)) and world.lot_has_water(Vector2i(20, 18)), "A pedestrian street carries power and water like a road")
	world.command_bus.zone_area(Rect2i(21, 12, 3, 7), Zones.Type.RESIDENTIAL_LOW)
	assert_fn.call(world.lot_has_power(Vector2i(21, 12)) and world.lot_has_water(Vector2i(21, 12)), "A plot on it has power and water")
	var lot: Dictionary = world.lot_subdivider.get_lot_at(21, 12)
	assert_fn.call(GrowthSystem.site_blocker(world, lot).is_empty(), "Nothing blocks growth on a plot beside the street")
	var def: Dictionary = world.building_registry.get_def("res_l_t1_2x2")
	var bid: int = world.spawn_building(int(lot["id"]), def)
	assert_fn.call(bid >= 0 and bool(world.buildings[bid]["has_power"]), "A home built there has power")
	# Cutting the street in the middle cuts the part beyond from the road: its plots and power go, the near part stays.
	world.command_bus.bulldoze(Rect2i(20, 14, 1, 1))
	assert_fn.call(WalkPaths.is_street(world, Vector2i(20, 12)) and not WalkPaths.is_street(world, Vector2i(20, 16)), "Cutting the footpath leaves only the part still joined to the road a street")
	assert_fn.call(not world.lot_has_power(Vector2i(20, 18)), "Power stops beyond the cut")
	assert_fn.call(world.lot_subdivider.get_lot_at(21, 16).is_empty() or world.lot_subdivider.get_lot_at(21, 16).get("walk_front", Vector2i(-1, -1)).y <= 13, "Plots beyond the cut lose their street")
	# Taking the whole street away takes the plots, and with them the home.
	world.command_bus.bulldoze(Rect2i(20, 11, 1, 3))
	assert_fn.call(world.lot_subdivider.get_lot_at(21, 12).is_empty(), "With the street gone, its plots are gone")
	assert_fn.call(not world.buildings.has(bid), "The home that stood on it is gone too")


static func _test_bonuses_and_walking(assert_fn: Callable) -> void:
	var world: SimWorld = _city()
	_path(world, Vector2i(20, 11), Vector2i(20, 20))
	var plain: SimWorld = _city() # the same city without the street, to compare with
	var i: int = 14 * world.width + 22
	assert_fn.call(world.lot_subdivider.street_near[i] == 1, "Tiles beside the street are marked")
	assert_fn.call(world.lot_subdivider.street_near[14 * world.width + 40] == 0, "Tiles far from it are not")
	assert_fn.call(plain.lot_subdivider.street_near[i] == 0, "Without a street nothing is marked")
	DesirabilitySystem.step_month(world)
	DesirabilitySystem.step_month(plain)
	assert_fn.call(world.desirability_r_layer.get_value(22, 14) - plain.desirability_r_layer.get_value(22, 14) >= WalkPaths.HOME_BONUS - 0.01, "Homes beside a pedestrian street are more wanted")
	assert_fn.call(world.desirability_c_layer.get_value(22, 14) - plain.desirability_c_layer.get_value(22, 14) >= WalkPaths.SHOP_BONUS - 0.01, "Shops beside it get more customers (more wanted)")
	assert_fn.call(is_equal_approx(world.desirability_r_layer.get_value(40, 14), plain.desirability_r_layer.get_value(40, 14)), "Land far from the street is unchanged")
	LandValueSystem.step_month(world)
	LandValueSystem.step_month(plain)
	assert_fn.call(world.land_value_layer.get_value(22, 14) > plain.land_value_layer.get_value(22, 14), "Land beside it is worth more")
	# Car trips fall for people whose street meets the same footpath.
	var again: SimWorld = _city()
	_path(again, Vector2i(20, 11), Vector2i(20, 20))
	assert_fn.call(WalkPaths.share(again, Vector2i(20, 10), Vector2i(21, 10)) > 0.0, "Trips between streets that meet the footpath are partly made on foot")
	assert_fn.call(WalkPaths.share(again, Vector2i(5, 10), Vector2i(40, 10)) == 0.0, "Trips that do not use it are not")


static func _test_growth_and_traffic(assert_fn: Callable) -> void:
	var world: SimWorld = _city()
	world.cheats.set_flag(world, "unlimited_power", true)
	world.cheats.set_flag(world, "unlimited_water", true)
	_path(world, Vector2i(20, 11), Vector2i(20, 20))
	world.command_bus.zone_area(Rect2i(21, 12, 3, 7), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(17, 12, 3, 7), Zones.Type.COMMERCIAL_LOW)
	var homes: int = 0
	var shops: int = 0
	for lid_v: Variant in world.lot_subdivider.lots.keys():
		var lot: Dictionary = world.lot_subdivider.lots[lid_v] as Dictionary
		var def: Dictionary = world.building_registry.get_def("res_l_t1_2x2" if Zones.category_of(int(lot["zone_type"])) == Zones.Category.RESIDENTIAL else "com_l_t1_2x2")
		var sz: Variant = def.get("size", Vector2i.ZERO)
		var def_size: Vector2i = sz as Vector2i if sz is Vector2i else Vector2i(int((sz as Array)[0]), int((sz as Array)[1])) if sz is Array else Vector2i.ZERO
		if def.is_empty() or def_size != (lot["size"] as Vector2i):
			continue
		var bid: int = world.spawn_building(int(lot["id"]), def)
		if bid < 0:
			continue
		if Zones.category_of(int(lot["zone_type"])) == Zones.Category.RESIDENTIAL:
			homes += 1
		else:
			shops += 1
		var rt: Vector2i = world.traffic.building_road_tile(world.buildings[bid] as Dictionary, world)
		assert_fn.call(world.road_graph.has_road(rt), "A building on a pedestrian street is delivered to a real road tile %s" % str(rt))
	assert_fn.call(homes > 0 and shops > 0, "Homes (%d) and shops (%d) both stand on the pedestrian street" % [homes, shops])
	for day: int in range(40):
		world.tick()
	assert_fn.call(world.buildings.size() >= homes + shops, "The street's buildings are still there after 40 days")


static func _test_save_and_old_footpaths(assert_fn: Callable) -> void:
	var world: SimWorld = _city()
	_path(world, Vector2i(20, 11), Vector2i(20, 20))
	world.command_bus.zone_area(Rect2i(21, 12, 3, 7), Zones.Type.RESIDENTIAL_LOW)
	var path: String = "user://test_pedestrian_streets.city"
	assert_fn.call(SaveLoad.save_to_file(world, path), "A city with a pedestrian street saves")
	var back: SimWorld = SaveLoad.load_from_file(path)
	assert_fn.call(back != null and WalkPaths.is_street(back, Vector2i(20, 15)), "It loads with the street still a street")
	var lot: Dictionary = back.lot_subdivider.get_lot_at(21, 12) if back != null else {}
	assert_fn.call(not lot.is_empty() and lot.get("walk_front", Vector2i(-1, -1)) == Vector2i(20, 12), "Its plots keep facing the street")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	# An old city: footpaths beside a road and plots on roads only. Nothing changes for them.
	var old: SimWorld = _city()
	old.command_bus.zone_area(Rect2i(8, 11, 6, 2), Zones.Type.RESIDENTIAL_LOW)
	var before: int = old.lot_subdivider.lots.size()
	assert_fn.call(before > 0, "An ordinary road plot city has plots")
	_path(old, Vector2i(30, 9), Vector2i(36, 9))
	assert_fn.call(old.lot_subdivider.lots.size() == before, "A footpath laid beside a road changes none of the plots")
	for lid_v: Variant in old.lot_subdivider.lots.keys():
		assert_fn.call(not (old.lot_subdivider.lots[lid_v] as Dictionary).has("walk_front"), "Plots on a road have no street front")
