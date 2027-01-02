class_name TestBudget
extends RefCounted
## Unit tests for BudgetSystem tax income, road/utility upkeep, tax rate updates, and bankruptcy warning.


static func run(assert_fn: Callable) -> void:
	_test_known_buildings_budget(assert_fn)
	_test_bankruptcy_warning(assert_fn)
	_test_waterfront_ledger(assert_fn)
	_test_waterfront_upkeep_clamp(assert_fn)
	_test_commuter_ledger(assert_fn)
	_test_fire_damage_ledger(assert_fn)


static func _test_known_buildings_budget(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(2, 4), Vector2i(5, 4), "street") # 4 tiles, upkeep 4
	world.command_bus.place_service(Vector2i(2, 7), "wind_turbine") # upkeep 30
	world.command_bus.zone_area(Rect2i(2, 5, 4, 2), Zones.Type.RESIDENTIAL_LOW)
	var lot: Dictionary = world.lot_subdivider.get_lot_at(2, 5)
	var def_r: Dictionary = world.building_registry.get_def("res_l_t1_2x2") # 4 people on 4 tiles of land
	world.spawn_building(int(lot["id"]), def_r)
	world.command_bus.set_tax_rate(Zones.Category.RESIDENTIAL, 1, 10.0)

	var before_funds: int = world.funds
	var res: Dictionary = world.budget.step_month(world)
	# 4 people * 13 + 4 tiles of land * 62 = 300, of which 10% is 30; upkeep = 4 + 30 = 34; net = -4
	assert_fn.call(int(res["income"]) == 30, "Tax income for one family house at 10% is 30")
	assert_fn.call(int(res["road_upkeep"]) == 4, "4 street tiles upkeep is 4")
	assert_fn.call(int(res["utility_upkeep"]) == 30, "Wind turbine upkeep is 30")
	assert_fn.call(int(res["net"]) == -4 and world.funds == before_funds - 4, "Monthly net cash flow updates funds accurately")


static func _test_bankruptcy_warning(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 16, 16)
	world.funds = -100001
	var warnings: Array[int] = []
	world.budget.bankruptcy_warning.connect(func(m: int) -> void: warnings.append(m))
	for _i: int in range(11):
		world.budget.step_month(world)
	assert_fn.call(warnings.is_empty(), "No bankruptcy warning before 12 consecutive months")
	world.budget.step_month(world)
	assert_fn.call(warnings.size() == 1 and world.budget.bankruptcy_triggered, "Bankruptcy warning triggers at 12 months <= -$100,000")


static func _test_waterfront_ledger(check: Callable) -> void:
	var world := SimWorld.new(42, 16, 16)
	var previous: int = world.budget.department_cost(world, "park")
	world.waterfront.layer.set_value(2, 2, WaterfrontSystem.BEACH)
	world.waterfront.upkeep_per_month = 2
	world.waterfront.water_polluted = true
	var before: int = world.funds
	world.waterfront.step_month(world)
	check.call(world.funds == before and world.waterfront.closed_beaches == 1, "Beach closure does not charge cash")
	check.call(world.budget.department_cost(world, "park") == previous + 2, "Waterfront upkeep appears in park ledger")
	world.civics._step_rating(world, 1000.0, 0.0, 0.0)
	check.call(float(world.civics.opinions.get("Closed beaches", 0.0)) < 0.0, "Closed beaches reduce approval")
	world.budget.step_month(world)
	check.call(world.funds - before == world.budget.last_net, "Waterfront costs reconcile with monthly net")


static func _test_waterfront_upkeep_clamp(check: Callable) -> void:
	var world := SimWorld.new(42, 16, 16)
	var tile := Vector2i(2, 2)
	world.waterfront.layer.set_value(tile.x, tile.y, WaterfrontSystem.BEACH)
	world.waterfront.upkeep_per_month = 0
	check.call(world.waterfront.remove(world, tile) and world.waterfront.upkeep_per_month == 0, "Removing a mismatched saved waterfront never produces negative upkeep")


static func _test_commuter_ledger(check: Callable) -> void:
	var world := SimWorld.new(42, 16, 16)
	world.neighbours.connected.append("east")
	world.wide.set_commuters(world, 2, 0)
	world.traffic.unemployed_workers = 0
	var before: int = world.funds
	world.budget.step_month(world)
	check.call(world.wide.last_commute_net == -50, "Two unused commuter contracts incur their monthly cost")
	check.call(world.budget.last_deal_net == -50 and world.funds - before == world.budget.last_net, "Commuter cost is part of the monthly ledger and cash movement")


static func _test_fire_damage_ledger(check: Callable) -> void:
	var world := SimWorld.new(42, 16, 16)
	var incident: Dictionary = {"arrive": FireSystem.LATE_DAYS, "size": Vector2i(2, 2), "origin": Vector2i(2, 2)}
	var bill: int = 4 * FireSystem.LATE_DAYS * FireSystem.LATE_BILL_PER_TILE_DAY
	var before: int = world.funds
	world.fires._record(world, incident, "saved")
	check.call(world.funds == before - bill and world.budget.pending_fire_damage == bill, "Late fire damage is paid once and recorded")
	world.budget.step_month(world)
	check.call(world.budget.last_fire_damage == bill and world.budget.pending_fire_damage == 0, "Fire damage is included in the settled monthly ledger")
	check.call(world.funds - before == world.budget.last_net, "Monthly net reconciles with fire cash already paid")
	world.budget.step_month(world)
	check.call(world.budget.last_fire_damage == 0, "The next month does not repeat the bill")
	world.cheats.unlimited_money = true
	before = world.funds
	world.fires._record(world, incident, "saved")
	check.call(world.funds == before and world.budget.pending_fire_damage == 0 and int(world.fires.incidents.back()["bill"]) == 0, "Unlimited money does not pay or record fire damage expense")
