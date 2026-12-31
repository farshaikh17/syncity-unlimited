class_name TestHeritageWired
extends RefCounted


static func _town() -> SimWorld:
	var world: SimWorld = SimWorld.new(9, 96, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 5000000
	world.command_bus.place_road(Vector2i(4, 20), Vector2i(80, 20), "road")
	world.command_bus.zone_area(Rect2i(4, 18, 2, 2), Zones.Type.RESIDENTIAL_LOW)
	world.spawn_building(int(world.lot_subdivider.get_lot_at(4, 18)["id"]), world.building_registry.get_def("res_l_t1_2x2"), false)
	return world


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = _town()
	var bid: int = int(world.buildings.keys()[0])
	world.month_count = 100
	assert_fn.call(world.heritage.step_month(world).is_empty(), "Heritage: a young building is not offered")
	var offer: Dictionary = {}
	for m: int in range(900, 1200):
		world.month_count = m
		offer = world.heritage.step_month(world)
		if not offer.is_empty():
			break
	assert_fn.call(int(offer.get("building_id", -1)) == bid, "Heritage: an old building is offered in time")
	var said: Array = Advisors.advise(world).filter(func(a: Dictionary) -> bool: return a["problem"] == "heritage_offer")
	assert_fn.call(said.size() == 1 and int(said[0]["building"]) == bid, "Heritage: the adviser asks about it")
	assert_fn.call(world.command_bus.decide_heritage(bid, true) and world.heritage.is_protected(bid), "Heritage: the mayor protects it")
	world.budget.step_month(world)
	assert_fn.call(world.budget.last_heritage_cost == int(offer["monthly_cost"]), "Heritage: it costs money every month")
	assert_fn.call(not GrowthSystem._try_grow_lot(world, world.lot_subdivider.get_lot_at(4, 18), world.tuning.get("desirability", {}) as Dictionary), "Heritage: it is not rebuilt")

	var data: Dictionary = SaveLoad.save_to_dict(world)
	var loaded: SimWorld = SaveLoad.load_from_dict(data)
	assert_fn.call(loaded != null and loaded.heritage.is_protected(bid), "Heritage: protection survives save and load")
	(data["runtime"] as Dictionary).erase("heritage")
	var old: SimWorld = SaveLoad.load_from_dict(data)
	assert_fn.call(old != null and old.heritage.get_protected_ids().is_empty(), "Heritage: an older save loads with nothing protected")

	world.remove_building(bid)
	assert_fn.call(not world.heritage.is_protected(bid), "Heritage: a destroyed building is forgotten")
