class_name TestGrowthBalance
extends RefCounted
## A small town without services stays alive for years, buildings are not rebuilt for nothing, jobs nobody can reach don't draw more
## people, and a big city pays for its staff.


static func run(assert_fn: Callable) -> void:
	_test_plain_town_holds(assert_fn)
	_test_dense_industry_and_parks(assert_fn)
	_test_stranded_workers(assert_fn)
	_test_staff_cost(assert_fn)


static func _town() -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 128, 128)
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	for y: int in [40, 49, 58, 67]:
		world.command_bus.place_road(Vector2i(30, y), Vector2i(80, y), "street")
	for x: int in [30, 55, 80]:
		world.command_bus.place_road(Vector2i(x, 40), Vector2i(x, 67), "street")
	world.command_bus.zone_area(Rect2i(31, 41, 49, 8), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(31, 50, 49, 8), Zones.Type.COMMERCIAL_LOW)
	world.command_bus.zone_area(Rect2i(31, 59, 49, 8), Zones.Type.INDUSTRIAL_LOW)
	world.command_bus.place_service(Vector2i(26, 66), "coal_plant")
	world.command_bus.place_service(Vector2i(28, 41), "water_tower")
	world.command_bus.place_service(Vector2i(28, 44), "water_tower")
	return world


static func _test_plain_town_holds(assert_fn: Callable) -> void:
	var world: SimWorld = _town()
	var peak: int = 0
	var lowest_after: int = 1 << 30
	var at_year: Dictionary = {}
	var pointless: int = 0
	var burned: Dictionary = {}
	world.fires.fire_ended.connect(func(bid: int, saved: bool) -> void:
		if not saved:
			burned[bid] = true)
	for month: int in range(1, 73):
		var before: Dictionary = {}
		for l_v: Variant in world.lot_subdivider.lots.values():
			var l: Dictionary = l_v as Dictionary
			if world.buildings.has(int(l["building_id"])):
				var b: Dictionary = world.buildings[int(l["building_id"])] as Dictionary
				before[int(l["id"])] = [int(b["id"]), int(b["stage"]), int(b["tier"]), int(b["density"]), bool(b.get("abandoned", false))]
		world.tick(30)
		for lid_v: Variant in before.keys():
			var l2: Dictionary = world.lot_subdivider.lots.get(lid_v, {}) as Dictionary
			var old: Array = before[lid_v] as Array
			if l2.is_empty() or int(l2["building_id"]) == int(old[0]) or not world.buildings.has(int(l2["building_id"])) or bool(old[4]) or burned.has(int(old[0])):
				continue
			var now: Dictionary = world.buildings[int(l2["building_id"])] as Dictionary
			if int(now["stage"]) <= int(old[1]) and int(now["tier"]) <= int(old[2]) and int(now["density"]) <= int(old[3]):
				pointless += 1
		var pop: int = world.demand_model.pop_total
		peak = maxi(peak, pop)
		if month > 24:
			lowest_after = mini(lowest_after, pop)
		if month % 12 == 0:
			at_year[month / 12] = pop
	assert_fn.call(peak > 100, "The plain town fills up (%d people at its best)" % peak)
	assert_fn.call(float(lowest_after) >= float(peak) * 0.7, "A town without services levels off and doesn't empty (lowest %d of %d)" % [lowest_after, peak])
	assert_fn.call(float(at_year[6]) >= float(at_year[3]) * 0.9, "It doesn't shrink year after year (%s)" % str(at_year))
	assert_fn.call(pointless == 0, "No building is replaced by the same or a lesser one (%d)" % pointless)


static func _test_dense_industry_and_parks(assert_fn: Callable) -> void:
	var world: SimWorld = _town()
	world.milestones.enforce_unlocks = false
	world.command_bus.zone_area(Rect2i(31, 59, 49, 8), Zones.Type.INDUSTRIAL_HIGH)
	for month: int in range(30):
		world.tick(30)
	var dense: int = 0
	for b_v: Variant in world.buildings.values():
		if int((b_v as Dictionary)["zone_cat"]) == Zones.Category.INDUSTRIAL and int((b_v as Dictionary)["density"]) >= 2:
			dense += 1
	assert_fn.call(dense > 0, "Large factories come to dense industry land (%d)" % dense)
	var spot: Vector2i = Vector2i(40, 57)
	var twin: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	for x: int in range(38, 43):
		twin.command_bus.bulldoze(Rect2i(x, 57, 1, 1))
		twin.command_bus.place_service(Vector2i(x, 57), "park")
	for w: SimWorld in [world, twin]:
		w.tick(60)
	var dirty: float = world.pollution_air_layer.get_value(spot.x, spot.y)
	var clean: float = twin.pollution_air_layer.get_value(spot.x, spot.y)
	assert_fn.call(dirty > 0.0 and clean < dirty, "Parks clean the air around them (%.1f with, %.1f without)" % [clean, dirty])


static func _test_stranded_workers(assert_fn: Callable) -> void:
	var world: SimWorld = _town()
	world.tick(360)
	var before: float = world.demand_model.raw_r
	world.demand_model.stranded_workers = 200
	world.demand_model.recompute(world.buildings, world.tuning)
	assert_fn.call(world.demand_model.raw_r < before, "Jobs nobody can reach don't draw newcomers (%.0f, was %.0f)" % [world.demand_model.raw_r, before])


static func _test_staff_cost(assert_fn: Callable) -> void:
	var cfg: Dictionary = SimWorld.new(1, 32, 32).tuning["economy"] as Dictionary
	assert_fn.call(BudgetSystem.staff_cost(1000, cfg) == 0, "A town pays no city staff")
	assert_fn.call(BudgetSystem.staff_cost(20000, cfg) > BudgetSystem.staff_cost(5000, cfg) * 3, "City staff costs grow with the city")
	var real: Dictionary = SimWorld.new().tuning.get("economy", {}) as Dictionary
	var in_town: int = BudgetSystem.staff_cost(11000, real) - BudgetSystem.staff_cost(10000, real)
	var in_city: int = BudgetSystem.staff_cost(51000, real) - BudgetSystem.staff_cost(50000, real)
	assert_fn.call(in_city > in_town, "A thousand more people cost a very big city more staff than a town (%d against %d)" % [in_city, in_town])
