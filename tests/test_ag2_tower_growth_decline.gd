class_name TestAg2TowerGrowthDecline
extends RefCounted
## Verification tests for Job 16:
## City grows by itself into towers where land value, demand and transport allow;
## decline and abandonment where they do not.


static func run(assert_fn: Callable) -> void:
	_test_tower_growth_and_query_blockers(assert_fn)
	_test_tower_decline_and_filtering_down(assert_fn)
	_test_tower_abandonment_after_strain(assert_fn)
	_test_tower_recovery_when_transport_restored(assert_fn)
	_test_tower_decline_on_low_land_value(assert_fn)
	_test_save_load_preserves_tower_decline_state(assert_fn)
	_test_towers_from_old_saves_stay(assert_fn)


static func _test_tower_growth_and_query_blockers(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.milestones.unlock_all()
	world.milestones.enforce_unlocks = false
	world.terrain.heights.fill(2.0)
	world.funds = 1000000

	# Place two high density zones:
	# 1. On an avenue (can carry towers)
	# 2. On a plain street without transit (cannot carry towers)
	world.command_bus.place_road(Vector2i(4, 20), Vector2i(40, 20), "avenue")
	world.command_bus.place_road(Vector2i(4, 35), Vector2i(40, 35), "street")
	world.command_bus.place_service(Vector2i(4, 22), "wind_turbine")
	world.command_bus.place_service(Vector2i(8, 22), "water_tower")
	world.command_bus.place_service(Vector2i(4, 37), "wind_turbine")
	world.command_bus.place_service(Vector2i(8, 37), "water_tower")

	world.command_bus.zone_area(Rect2i(10, 16, 4, 4), Zones.Type.RESIDENTIAL_HIGH)
	world.command_bus.zone_area(Rect2i(10, 31, 4, 4), Zones.Type.RESIDENTIAL_HIGH)
	world.utilities.recompute(world)

	var lot_ave: Dictionary = world.lot_subdivider.get_lot_at(10, 19)
	var lot_str: Dictionary = world.lot_subdivider.get_lot_at(10, 34)
	assert_fn.call(not lot_ave.is_empty() and not lot_str.is_empty(), "Lots subdivided for high-density zones")

	var carry_ave: int = TransportCarry.max_density(world, lot_ave)
	var carry_str: int = TransportCarry.max_density(world, lot_str)
	assert_fn.call(carry_ave == 3, "Avenue carries high density towers (density 3)")
	assert_fn.call(carry_str == 2, "Plain street carries medium density only (density 2)")

	# Query on plain street lot should explain why towers cannot grow
	var q_str: Dictionary = Query.land(world, Vector2i(10, 34))
	var verdict_str: String = str(q_str.get("verdict", ""))
	assert_fn.call(verdict_str.contains("Cannot grow into towers: needs an avenue or a transit stop nearby"),
		"Query on street explains tower transport limit: %s" % verdict_str)

	# Now set up high desirability and strong demand
	for y: int in range(world.height):
		for x: int in range(world.width):
			world.desirability_r_layer.set_value(x, y, 180.0)
	world.demand_model.recompute(world.buildings, world.tuning)
	world.demand_model.demand_by_cat_tier[Zones.Category.RESIDENTIAL] = [50.0, 50.0, 50.0]

	# Allow growth
	for month: int in range(12):
		GrowthSystem.grow_month(world)

	# Find buildings
	var ave_b: Dictionary = {}
	var str_b: Dictionary = {}
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		var orig: Vector2i = b["origin"] as Vector2i
		if orig.y < 25:
			ave_b = b
		else:
			str_b = b

	assert_fn.call(not ave_b.is_empty(), "Building grew on avenue")
	assert_fn.call(int(ave_b.get("density", 1)) == 3, "Building on avenue grew into a tower (density 3)")
	if not str_b.is_empty():
		assert_fn.call(int(str_b.get("density", 1)) <= 2, "Building on plain street capped at density <= 2")


static func _test_tower_decline_and_filtering_down(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(123, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 1000000

	# Avenue with high-density tower
	world.command_bus.place_road(Vector2i(4, 20), Vector2i(30, 20), "avenue")
	world.command_bus.place_service(Vector2i(2, 20), "wind_turbine")
	world.command_bus.place_service(Vector2i(2, 22), "water_tower")
	world.command_bus.zone_area(Rect2i(10, 18, 2, 2), Zones.Type.RESIDENTIAL_HIGH)
	world.utilities.recompute(world)

	var lot: Dictionary = world.lot_subdivider.get_lot_at(10, 18)
	assert_fn.call(not lot.is_empty(), "High density lot exists")

	# Spawn a tier 2 residential tower
	var tower_def: Dictionary = world.building_registry.find_best_match(
		Zones.Category.RESIDENTIAL, 3, 2, Vector2i(2, 2), world.rng, "", 8)
	assert_fn.call(not tower_def.is_empty(), "Tier 2 residential tower def found")

	var bid: int = world.spawn_building(int(lot["id"]), tower_def, false)
	var b: Dictionary = world.buildings[bid] as Dictionary
	b["tier"] = 2
	b["density"] = 3
	b["residents"] = int(tower_def.get("residents", 100))
	b["resident_capacity"] = int(tower_def.get("residents", 100))
	world.utilities.recompute(world)

	# Set high desirability and positive demand
	for y: int in range(world.height):
		for x: int in range(world.width):
			world.desirability_r_layer.set_value(x, y, 160.0)
	world.demand_model.recompute(world.buildings, world.tuning)
	world.demand_model.demand_by_cat_tier[Zones.Category.RESIDENTIAL] = [30.0, 30.0, 30.0]

	# Initially healthy
	GrowthSystem.evaluate_month(world)
	assert_fn.call(not bool(b.get("declining", false)), "Tower is healthy while avenue carries it")

	# Now degrade road to street so transport carry fails
	for x: int in range(4, 31):
		world.road_graph.road_tiles[Vector2i(x, 20)] = "street"
	world.road_graph.rebuild_graph()

	var carried: int = TransportCarry.max_density(world, b)
	assert_fn.call(carried < 3, "Degraded road cannot carry density 3 (%d)" % carried)

	var initial_residents: int = int(b["residents"])
	# Evaluate existing buildings
	GrowthSystem.evaluate_month(world)

	assert_fn.call(bool(b.get("declining", false)), "Tower enters decline when transport cannot carry it")
	assert_fn.call(str(b.get("decline_reason", "")) == "needs_transit", "Decline reason is needs_transit")
	assert_fn.call(int(b.get("tier", 1)) == 1, "Tower filtered down in wealth tier from tier 2 to tier 1")
	assert_fn.call(int(b["residents"]) < initial_residents, "Residents left during decline month (%d < %d)" % [int(b["residents"]), initial_residents])

	# Check Query output
	var q: Dictionary = Query.building(world, b["origin"])
	var rows: Array = q.get("rows", []) as Array
	var found_status: bool = false
	for row_v: Variant in rows:
		var row: Dictionary = row_v as Dictionary
		if str(row.get("label", "")) == "Status":
			assert_fn.call(str(row.get("value", "")) == "In decline", "Query row Status is 'In decline'")
			found_status = true
	assert_fn.call(found_status, "Query contains Status row for declining tower")

	var verdict: String = str(q.get("verdict", ""))
	assert_fn.call(verdict.contains("High-density towers need an avenue or transit stop nearby"),
		"Query verdict explains decline reason: %s" % verdict)


static func _test_tower_abandonment_after_strain(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(456, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 1000000

	world.command_bus.place_road(Vector2i(4, 20), Vector2i(30, 20), "street")
	world.command_bus.place_service(Vector2i(2, 20), "wind_turbine")
	world.command_bus.place_service(Vector2i(2, 22), "water_tower")
	world.command_bus.zone_area(Rect2i(10, 18, 2, 2), Zones.Type.RESIDENTIAL_HIGH)
	world.utilities.recompute(world)

	var lot: Dictionary = world.lot_subdivider.get_lot_at(10, 18)
	var tower_def: Dictionary = world.building_registry.find_best_match(
		Zones.Category.RESIDENTIAL, 3, 1, Vector2i(2, 2), world.rng, "", 8)

	var bid: int = world.spawn_building(int(lot["id"]), tower_def, false)
	var b: Dictionary = world.buildings[bid] as Dictionary
	b["tier"] = 1
	b["density"] = 3
	b["residents"] = 80
	b["resident_capacity"] = 80
	world.utilities.recompute(world)

	# Set good desirability so only transport fails
	for y: int in range(world.height):
		for x: int in range(world.width):
			world.desirability_r_layer.set_value(x, y, 160.0)
	world.demand_model.recompute(world.buildings, world.tuning)
	world.demand_model.demand_by_cat_tier[Zones.Category.RESIDENTIAL] = [30.0, 30.0, 30.0]

	# Month 1 of decline
	GrowthSystem.evaluate_month(world)
	assert_fn.call(bool(b.get("declining", false)) and not bool(b.get("abandoned", false)), "Month 1: declining")

	# Month 2 of decline
	GrowthSystem.evaluate_month(world)
	assert_fn.call(bool(b.get("declining", false)) and not bool(b.get("abandoned", false)), "Month 2: still declining")

	# Month 3 of decline -> Abandonment!
	GrowthSystem.evaluate_month(world)
	assert_fn.call(bool(b.get("abandoned", false)), "Month 3: tower is abandoned after 3 strain months")
	assert_fn.call(not bool(b.get("declining", false)), "Declining cleared once abandoned")
	assert_fn.call(str(b.get("abandon_reason", "")) == "needs_transit", "Abandon reason recorded as needs_transit")
	assert_fn.call(int(b.get("residents", 0)) == 0, "Residents vacated on abandonment")

	# Query verification
	var q: Dictionary = Query.building(world, b["origin"])
	var verdict: String = str(q.get("verdict", ""))
	assert_fn.call(verdict.contains("High-density towers need an avenue or transit stop nearby"),
		"Query verdict explains abandonment reason: %s" % verdict)


static func _test_tower_recovery_when_transport_restored(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(789, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 1000000

	# Street with abandoned tower
	world.command_bus.place_road(Vector2i(4, 20), Vector2i(30, 20), "street")
	world.command_bus.place_service(Vector2i(2, 20), "wind_turbine")
	world.command_bus.place_service(Vector2i(2, 22), "water_tower")
	world.command_bus.zone_area(Rect2i(10, 18, 2, 2), Zones.Type.RESIDENTIAL_HIGH)
	world.command_bus.zone_area(Rect2i(20, 18, 2, 2), Zones.Type.COMMERCIAL_HIGH)
	world.utilities.recompute(world)

	var lot: Dictionary = world.lot_subdivider.get_lot_at(10, 18)
	var tower_def: Dictionary = world.building_registry.find_best_match(
		Zones.Category.RESIDENTIAL, 3, 1, Vector2i(2, 2), world.rng, "", 8)

	var bid: int = world.spawn_building(int(lot["id"]), tower_def, false)
	var b: Dictionary = world.buildings[bid] as Dictionary
	b["tier"] = 1
	b["density"] = 3
	b["residents"] = 0
	b["resident_capacity"] = 80
	b["abandoned"] = true
	b["abandon_reason"] = "needs_transit"
	world.utilities.recompute(world)

	for y: int in range(world.height):
		for x: int in range(world.width):
			world.desirability_r_layer.set_value(x, y, 160.0)
	world.demand_model.recompute(world.buildings, world.tuning)
	world.demand_model.demand_by_cat_tier[Zones.Category.RESIDENTIAL] = [30.0, 30.0, 30.0]

	# Attempt evaluation while road is still street -> must NOT recover
	GrowthSystem.evaluate_month(world)
	assert_fn.call(bool(b.get("abandoned", false)), "Abandoned tower does not recover when transport cannot carry it")

	# Now upgrade to avenue
	for x: int in range(4, 31):
		world.road_graph.road_tiles[Vector2i(x, 20)] = "avenue"
	world.road_graph.rebuild_graph()

	# Month 1 of recovery
	GrowthSystem.evaluate_month(world)
	assert_fn.call(bool(b.get("abandoned", false)), "Tower needs 2 good months to recover (Month 1)")

	# Month 2 of recovery
	GrowthSystem.evaluate_month(world)
	assert_fn.call(not bool(b.get("abandoned", false)), "Tower recovers after 2 good months with restored transport")
	assert_fn.call(int(b.get("residents", 0)) > 0, "Recovered tower has occupants moving back in (%d)" % int(b.get("residents", 0)))
	assert_fn.call(not b.has("abandon_reason"), "Abandon reason cleared upon recovery")


static func _test_tower_decline_on_low_land_value(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(999, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 1000000

	# Tower on avenue with plenty of transport capacity
	world.command_bus.place_road(Vector2i(4, 20), Vector2i(30, 20), "avenue")
	world.command_bus.place_service(Vector2i(2, 20), "wind_turbine")
	world.command_bus.place_service(Vector2i(2, 22), "water_tower")
	world.command_bus.zone_area(Rect2i(10, 18, 2, 2), Zones.Type.RESIDENTIAL_HIGH)
	world.utilities.recompute(world)

	var lot: Dictionary = world.lot_subdivider.get_lot_at(10, 18)
	var tower_def: Dictionary = world.building_registry.find_best_match(
		Zones.Category.RESIDENTIAL, 3, 1, Vector2i(2, 2), world.rng, "", 8)

	var bid: int = world.spawn_building(int(lot["id"]), tower_def, false)
	var b: Dictionary = world.buildings[bid] as Dictionary
	b["tier"] = 1
	b["density"] = 3
	b["residents"] = 80
	b["resident_capacity"] = 80
	world.utilities.recompute(world)

	# Set desirability very low (e.g. heavy pollution / crime / low land value)
	for y: int in range(world.height):
		for x: int in range(world.width):
			world.desirability_r_layer.set_value(x, y, 20.0)
	world.demand_model.recompute(world.buildings, world.tuning)
	world.demand_model.demand_by_cat_tier[Zones.Category.RESIDENTIAL] = [20.0, 20.0, 20.0]

	GrowthSystem.evaluate_month(world)
	assert_fn.call(bool(b.get("declining", false)), "Tower enters decline on low land value")
	assert_fn.call(str(b.get("decline_reason", "")) == "low_land_value", "Decline reason is low_land_value")


static func _test_save_load_preserves_tower_decline_state(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(333, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(20, 10), "avenue")
	world.command_bus.zone_area(Rect2i(6, 8, 2, 2), Zones.Type.RESIDENTIAL_HIGH)
	world.utilities.recompute(world)

	var lot: Dictionary = world.lot_subdivider.get_lot_at(6, 8)
	var tower_def: Dictionary = world.building_registry.find_best_match(
		Zones.Category.RESIDENTIAL, 3, 1, Vector2i(2, 2), world.rng, "", 8)
	var bid: int = world.spawn_building(int(lot["id"]), tower_def, false)
	var b: Dictionary = world.buildings[bid] as Dictionary
	b["declining"] = true
	b["decline_reason"] = "traffic_jammed"
	b["decline_months"] = 2

	var saved: Dictionary = SaveLoad.save_to_dict(world)
	var loaded_world: SimWorld = SaveLoad.load_from_dict(saved)
	assert_fn.call(loaded_world != null, "SaveLoad loads the saved city")

	assert_fn.call(loaded_world.buildings.has(bid), "Loaded world contains building")
	var lb: Dictionary = loaded_world.buildings[bid] as Dictionary
	assert_fn.call(bool(lb.get("declining", false)), "Loaded building retains declining == true")
	assert_fn.call(str(lb.get("decline_reason", "")) == "traffic_jammed", "Loaded building retains decline_reason")
	assert_fn.call(int(lb.get("decline_months", 0)) == 2, "Loaded building retains decline_months")


static func _test_towers_from_old_saves_stay(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(333, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(20, 10), "road")
	world.command_bus.zone_area(Rect2i(6, 8, 2, 2), Zones.Type.RESIDENTIAL_HIGH)
	var lot: Dictionary = world.lot_subdivider.get_lot_at(6, 8)
	var def: Dictionary = world.building_registry.find_best_match(Zones.Category.RESIDENTIAL, 3, 1, Vector2i(2, 2), world.rng, "", 8)
	var bid: int = world.spawn_building(int(lot["id"]), def, false)
	var saved: Dictionary = SaveLoad.save_to_dict(world)
	saved.erase("tower_rules")
	var old_city: SimWorld = SaveLoad.load_from_dict(saved)
	old_city.tick(old_city.ticks_per_month * 4)
	var b: Dictionary = old_city.buildings.get(bid, {})
	assert_fn.call(not b.is_empty() and not b.has("decline_reason") and not b.has("abandon_reason"), "A tower from an older city is not emptied by the new tower rules")
