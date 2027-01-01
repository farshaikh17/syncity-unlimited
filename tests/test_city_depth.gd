class_name TestCityDepth
extends RefCounted
## City rules, loans, funding, neighbours, schooling, health, rubbish, fires, history and reward buildings.


static func run(assert_fn: Callable) -> void:
	_test_policies(assert_fn)
	_test_money(assert_fn)
	_test_neighbours(assert_fn)
	_test_people(assert_fn)
	_test_rubbish(assert_fn)
	_test_fires(assert_fn)
	_test_history_and_save(assert_fn)
	_test_reward_buildings(assert_fn)
	_test_menu_is_complete(assert_fn)
	_test_services_never_share_ground_with_houses(assert_fn)
	_test_fire_view(assert_fn)


## A small, fully supplied town that has already grown for a while.
static func _town(months: int = 8) -> SimWorld:
	var world: SimWorld = SimWorld.new(21, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 500000
	for y: int in [10, 15, 20, 25]:
		world.command_bus.place_road(Vector2i(6, y), Vector2i(50, y), "road")
	for x: int in [6, 28, 50]:
		world.command_bus.place_road(Vector2i(x, 10), Vector2i(x, 25), "road")
	world.command_bus.place_service(Vector2i(2, 9), "gas_plant")
	world.command_bus.place_road(Vector2i(5, 9), Vector2i(6, 10), "road")
	world.command_bus.place_service(Vector2i(51, 12), "gas_plant")
	world.command_bus.place_service(Vector2i(51, 18), "water_tower")
	world.command_bus.zone_area(Rect2i(7, 11, 20, 4), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(7, 16, 20, 4), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(29, 11, 20, 4), Zones.Type.COMMERCIAL_LOW)
	world.command_bus.zone_area(Rect2i(29, 21, 20, 4), Zones.Type.INDUSTRIAL_LOW)
	world.tick(30 * months)
	return world


static func _test_policies(assert_fn: Callable) -> void:
	var world: SimWorld = _town(2)
	var ids: Dictionary = {}
	for d: Dictionary in world.policies.defs:
		ids[str(d["id"])] = true
	assert_fn.call(world.policies.defs.size() >= 20 and ids.size() == world.policies.defs.size(), "At least 20 different city rules (%d)" % ids.size())
	assert_fn.call(world.command_bus.set_policy("neighbourhood_watch", true), "A city rule can be switched on")
	assert_fn.call(world.policies.factor("crime") < 1.0, "Neighbourhood watch lowers crime (%.2f)" % world.policies.factor("crime"))
	assert_fn.call(not world.command_bus.set_policy("no_such_rule", true), "Unknown rules are refused")
	world.tick(30)
	assert_fn.call(world.budget.last_policy_cost > 0, "Rules cost money every month ($%d)" % world.budget.last_policy_cost)
	world.command_bus.set_policy("neighbourhood_watch", false)
	assert_fn.call(is_equal_approx(world.policies.factor("crime"), 1.0), "Switching a rule off takes its effect away")


static func _test_money(assert_fn: Callable) -> void:
	var world: SimWorld = _town(3)
	var before: int = world.funds
	assert_fn.call(world.command_bus.take_loan(10000) and world.funds == before + 10000, "A loan pays out at once")
	assert_fn.call(not world.command_bus.take_loan(12345), "Only fixed loan sizes are offered")
	world.tick(30)
	assert_fn.call(world.budget.last_loan_cost == BudgetSystem.loan_monthly(10000), "The loan is paid back monthly ($%d)" % world.budget.last_loan_cost)
	world.tick(30 * BudgetSystem.LOAN_MONTHS)
	assert_fn.call(world.budget.loans.is_empty(), "A loan ends after ten years")
	for _i: int in range(6):
		world.command_bus.take_loan(10000)
	assert_fn.call(world.budget.loans.size() == BudgetSystem.MAX_LOANS, "The bank stops at %d loans" % BudgetSystem.MAX_LOANS)

	var full: int = world.budget.department_cost(world, "power")
	world.command_bus.set_funding("power", 0.5)
	assert_fn.call(world.budget.department_cost(world, "power") < full, "Lower funding costs less")
	var u: Dictionary = world.utilities.utility_buildings.values()[0] as Dictionary
	assert_fn.call(world.utilities.plant_output(u, world) < int(u["capacity"]), "Lower funding makes less power")


static func _test_neighbours(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 64, 64)
	world.terrain.heights.fill(2.0)
	world.milestones.unlock_all()
	assert_fn.call(not world.command_bus.set_deal("buy_power", 1), "No deals without a road to the neighbours")
	world.command_bus.place_road(Vector2i(0, 20), Vector2i(20, 20), "road")
	assert_fn.call(world.neighbours.connected == (["west"] as Array[String]), "A road at the west edge connects the west neighbour")
	assert_fn.call(world.command_bus.set_deal("buy_power", 1), "Power can be bought from a neighbour")
	world.tick(3)
	assert_fn.call(world.lot_has_power(Vector2i(10, 20)), "Bought power arrives along the road, without any plant")
	world.tick(30)
	assert_fn.call(world.budget.last_deal_net < 0, "Bought power is paid for ($%d)" % world.budget.last_deal_net)
	var bg: BudgetSystem = world.budget
	assert_fn.call(bg.last_net == bg.last_tax_income + bg.last_deal_net + bg.last_resource_net + bg.last_transit_income + bg.last_special_income - bg.last_road_upkeep - bg.last_utility_upkeep - bg.last_service_upkeep - bg.last_policy_cost - bg.last_loan_cost - bg.last_staff_cost, "The rows on the money page add up to the result")


static func _test_people(assert_fn: Callable) -> void:
	var plain: SimWorld = _town(12)
	var cared: SimWorld = _town(4)
	cared.command_bus.place_service(Vector2i(20, 26), "elementary_school")
	cared.command_bus.place_service(Vector2i(24, 26), "high_school")
	cared.command_bus.place_service(Vector2i(12, 26), "health_clinic")
	cared.command_bus.place_service(Vector2i(15, 26), "hospital")
	cared.command_bus.place_service(Vector2i(8, 26), "large_park")
	cared.tick(30 * 24)
	plain.tick(30 * 16)
	assert_fn.call(cared.civics.education > plain.civics.education + 15.0, "Schools educate the city (%.0f against %.0f)" % [cared.civics.education, plain.civics.education])
	assert_fn.call(cared.civics.health > plain.civics.health + 10.0, "Clinics and hospitals keep people healthy (%.0f against %.0f)" % [cared.civics.health, plain.civics.health])
	assert_fn.call(cared.civics.rating > plain.civics.rating + 5.0, "People like a mayor who cares (%.0f against %.0f)" % [cared.civics.rating, plain.civics.rating])
	assert_fn.call(cared.civics.industry_smoke(cared) < plain.civics.industry_smoke(plain) + 0.001, "Educated cities have cleaner industry")
	var before: float = cared.demand_model.get_tier_demand(Zones.Category.RESIDENTIAL, 3)
	assert_fn.call(is_finite(before), "Demand for rich homes stays a number")


static func _test_rubbish(assert_fn: Callable) -> void:
	var world: SimWorld = _town(4)
	world.demand_model.pop_total = 2000
	for _m: int in range(10):
		world.civics.measure(world)
		world.civics.step_environment(world)
	assert_fn.call(world.civics.garbage_stress > 0.8, "Without a landfill rubbish piles up in a city (%.2f)" % world.civics.garbage_stress)
	assert_fn.call(world.command_bus.place_service(Vector2i(20, 26), "landfill") and world.command_bus.place_service(Vector2i(28, 26), "landfill"), "Landfills can be built")
	for _m: int in range(48):
		world.civics.step_environment(world)
	assert_fn.call(world.civics.garbage_stress < 0.05, "Landfills clear the rubbish (%.2f)" % world.civics.garbage_stress)
	assert_fn.call(world.park_layer.get_value(24, 24) < 0.0, "Nobody wants to live next to a landfill")


static func _test_fires(assert_fn: Callable) -> void:
	var world: SimWorld = _town(6)
	var bid: int = int(world.buildings.keys()[0])
	assert_fn.call(world.fires.ignite(world, bid), "A building can catch fire")
	world.tick(20)
	assert_fn.call(not world.buildings.has(bid), "Without a fire station it burns down")
	world.command_bus.place_service(Vector2i(20, 26), "fire_station")
	world.services.recompute(world)
	for b_v: Variant in world.fires.burning.keys():
		world.fires.burning.erase(b_v)
	var near: int = -1
	for b_v: Variant in world.buildings.keys():
		var o: Vector2i = (world.buildings[b_v] as Dictionary)["origin"] as Vector2i
		if world.coverage_fire_layer.get_value(o.x, o.y) > 120.0:
			near = int(b_v)
	assert_fn.call(near >= 0 and world.fires.ignite(world, near), "A covered building catches fire")
	world.tick(12)
	assert_fn.call(world.buildings.has(near) and not world.fires.burning.has(near) and world.fires.saved_total > 0, "Fire engines save it")


static func _test_history_and_save(assert_fn: Callable) -> void:
	var world: SimWorld = _town(5)
	world.command_bus.set_policy("neighbourhood_watch", true)
	world.command_bus.take_loan(25000)
	world.command_bus.set_funding("police", 0.8)
	world.fires.ignite(world, int(world.buildings.keys()[3]))
	assert_fn.call(world.history.size() == world.month_count, "Every month is remembered (%d)" % world.history.size())
	var pops: PackedFloat32Array = world.history.get_last("population")
	assert_fn.call(pops.size() == world.history.size() and pops[pops.size() - 1] > 0.0, "The graph of people ends with today's number")
	world.tick(7)
	var copy: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	assert_fn.call(copy.state_hash() == world.state_hash(), "A saved city opens exactly as it was, with rules, loans and fires")
	world.tick(75)
	copy.tick(75)
	assert_fn.call(copy.state_hash() == world.state_hash(), "The opened city carries on exactly like the original")
	assert_fn.call(copy.history.size() == world.history.size(), "History is saved too")


static func _test_reward_buildings(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(3, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 100000
	world.command_bus.place_road(Vector2i(5, 10), Vector2i(30, 10), "road")
	assert_fn.call(not world.command_bus.place_service(Vector2i(8, 8), "mayor_house"), "The mayor's house has to be earned")
	world.milestones.evaluate(1200)
	world.civics.rating = 40.0
	assert_fn.call(not world.special_building_problem("mayor_house").is_empty(), "An unpopular mayor gets no house")
	world.civics.rating = 75.0
	assert_fn.call(world.command_bus.place_service(Vector2i(8, 8), "mayor_house"), "A popular mayor of a big enough town does")
	assert_fn.call(not world.command_bus.place_service(Vector2i(14, 8), "mayor_house"), "Reward buildings can only be built once")


static func _test_menu_is_complete(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(3, 32, 32)
	var in_menu: Dictionary = {}
	for items_v: Variant in BottomToolbar.ITEMS.values():
		for item: Dictionary in (items_v as Array):
			in_menu[str(item.get("service", item.get("road", "")))] = true
	# A building merged into another card as one of its looks is picked through that card
	# (one 7x7 nuclear plant, one solar farm). Its own entry is only kept for old saves.
	var looks: Dictionary = {}
	for card_v: Variant in in_menu.keys():
		for model: String in ModelDefs.models_of(str(card_v)):
			looks[model] = true
	var missing: Array[String] = []
	var no_level: Array[String] = []
	for id_v: Variant in world.services.defs.keys() + world.utilities.defs.keys():
		if not in_menu.has(str(id_v)) and not looks.has(ModelDefs.model_of(str(id_v))):
			missing.append(str(id_v))
		# Connected models have no levels: they are open from the start.
		var found: bool = ModelDefs.is_always_open(str(id_v))
		for m: Dictionary in world.milestones.milestones:
			found = found or (m.get("unlocks", []) as Array).has(str(id_v))
		if not found:
			no_level.append(str(id_v))
	assert_fn.call(missing.is_empty(), "Every building can be picked in the build menu (missing: %s)" % str(missing))
	assert_fn.call(no_level.is_empty(), "Every building opens at some city size (never: %s)" % str(no_level))


static func _test_services_never_share_ground_with_houses(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(9, 48, 48)
	world.terrain.heights.fill(2.0)
	world.milestones.unlock_all()
	world.funds = 200000
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(40, 10), "road")
	world.command_bus.place_service(Vector2i(4, 11), "gas_plant")
	world.command_bus.zone_area(Rect2i(9, 11, 28, 4), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.place_service(Vector2i(14, 11), "police_hq")
	world.command_bus.place_service(Vector2i(22, 11), "gas_plant")
	world.tick(30 * 6)
	var shared: int = 0
	for i: int in range(world.width * world.height):
		if world.tile_to_building[i] >= 0 and (world.services.tile_to_service[i] >= 0 or world.utilities.tile_to_utility[i] >= 0):
			shared += 1
	assert_fn.call(world.buildings.size() > 3 and shared == 0, "Houses never grow through services or plants (%d shared tiles)" % shared)


static func _test_fire_view(assert_fn: Callable) -> void:
	var world: SimWorld = _town(5)
	world.fires.burning.clear()
	world.civics.garbage_stress = 0.0
	var view: FireView = FireView.new()
	view.setup(world)
	assert_fn.call(view.get_fire_count() == 0 and view.get_bag_count() == 0, "A calm, clean town shows no flames and no rubbish")
	world.fires.ignite(world, int(world.buildings.keys()[1]))
	view.refresh()
	assert_fn.call(view.get_fire_count() == 1, "A burning building shows flames")
	world.civics.garbage_stress = 1.0
	view._refresh_bags()
	assert_fn.call(view.get_bag_count() > 5, "Rubbish bags appear on the pavements (%d)" % view.get_bag_count())
	view.free()
