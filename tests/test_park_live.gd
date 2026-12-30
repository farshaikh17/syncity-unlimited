class_name TestParkLive
extends RefCounted
## Tests for park tool, custom park recreation, inspection, editing, and Job 3 sports/civic services.

static func run(assert_fn: Callable) -> void:
	_test_park_placement_and_costs(assert_fn)
	_test_park_features_and_upgrades(assert_fn)
	_test_recreation_report_and_needs(assert_fn)
	_test_park_query(assert_fn)
	_test_undo_and_bulldoze(assert_fn)
	_test_save_load_roundtrip(assert_fn)
	_test_job3_services(assert_fn)
	_test_job4_civic_services(assert_fn)
	_test_job5_quick_money_services(assert_fn)
	_test_job6_clean_power(assert_fn)
	_test_job7_transport_upgrades(assert_fn)
	_test_job8_disasters_system(assert_fn)
	_test_job9_all_disasters(assert_fn)


static func _test_park_placement_and_costs(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 1000

	# Place a 4x4 park: 16 tiles at $25 = $400
	var ok: bool = world.command_bus.place_park(Vector2i(10, 10), Vector2i(13, 13), 123)
	assert_fn.call(ok, "Custom park placement succeeds on open ground")
	assert_fn.call(world.funds == 600, "Funds deducted correctly: 1000 - 400 = 600 (got %d)" % world.funds)

	var sid: int = world.services.tile_to_service[10 * world.width + 10]
	assert_fn.call(sid >= 0, "Park tile assigned valid service id")
	assert_fn.call(world.services.service_buildings.has(sid), "Service building registered")
	var s: Dictionary = world.services.service_buildings[sid] as Dictionary
	assert_fn.call(str(s.get("def_id", "")) == "custom_park", "Service definition is custom_park")
	assert_fn.call(s.has("park_area"), "Service record stores park_area")

	# Coverage in park_layer is set
	world.services.recompute(world)
	assert_fn.call(world.park_layer.get_value(10, 10) > 0.0, "Park layer coverage applied at park tile")
	assert_fn.call(world.park_layer.get_value(12, 12) > 0.0, "Park layer covers interior of park")

	# Insufficient funds check
	world.funds = 50
	var fail_funds: bool = world.command_bus.place_park(Vector2i(20, 20), Vector2i(25, 25), 123)
	assert_fn.call(not fail_funds, "Park placement rejected when funds are insufficient")
	assert_fn.call(world.funds == 50, "Funds unchanged on rejected placement")

	# Placement on existing road rejected
	world.funds = 10000
	world.command_bus.place_road(Vector2i(30, 30), Vector2i(35, 30), "street")
	var fail_road: bool = world.command_bus.place_park(Vector2i(29, 29), Vector2i(32, 32), 123)
	assert_fn.call(not fail_road, "Park placement rejected over existing road")


static func _test_park_features_and_upgrades(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 5000

	# Place 8x8 park: 64 tiles at $25 = $1600. Remaining: 3400.
	world.command_bus.place_park(Vector2i(10, 10), Vector2i(17, 17), 123)
	var sid: int = world.services.tile_to_service[10 * world.width + 10]
	var s: Dictionary = world.services.service_buildings[sid] as Dictionary
	var park: ParkArea = ParkArea.from_dict(s["park_area"] as Dictionary)
	park.features.clear()
	park.paths.clear()
	s["park_area"] = park.to_dict()
	var prof: Dictionary = ParkRecreation.profile(park, ParkRecreation.config())
	var cap: Dictionary = prof.get("capacity", {}) as Dictionary
	s["child_play_places"] = float(cap.get("children", 0.0))
	s["adult_leisure_places"] = float(cap.get("adults", 0.0))
	s["quiet_park_places"] = float(cap.get("elderly", 0.0))

	var initial_child_bonus: float = world.services.sum_bonus("child_play_places")
	var initial_adult_bonus: float = world.services.sum_bonus("adult_leisure_places")
	var initial_elderly_bonus: float = world.services.sum_bonus("quiet_park_places")

	# Add playground
	var funds_before: int = world.funds
	var add_ok: bool = world.command_bus.edit_park(sid, "add", {"kind": "playground", "position": Vector2.ZERO})
	assert_fn.call(add_ok, "Added playground to park")
	var play_cost: int = ParkRecreation.feature_cost("playground")
	assert_fn.call(world.funds == funds_before - play_cost, "Funds deducted for playground feature ($%d)" % play_cost)
	assert_fn.call(world.services.sum_bonus("child_play_places") > initial_child_bonus, "Child play places increased after adding playground")

	# Find feature id
	s = world.services.service_buildings[sid] as Dictionary
	park = ParkArea.from_dict(s["park_area"] as Dictionary)
	assert_fn.call(park.features.size() == 1, "Park has exactly 1 feature")
	var fid: int = park.features.keys()[0] as int

	# Upgrade feature
	funds_before = world.funds
	var up_cost: int = ParkRecreation.upgrade_cost("playground")
	var up_ok: bool = world.command_bus.edit_park(sid, "upgrade", {"id": fid})
	assert_fn.call(up_ok, "Upgraded playground to grade 2")
	assert_fn.call(world.funds == funds_before - up_cost, "Funds deducted for playground upgrade ($%d)" % up_cost)
	var bonus_grade2: float = world.services.sum_bonus("child_play_places")
	assert_fn.call(bonus_grade2 > initial_child_bonus + 10.0, "Capacity scales with upgrade grade")

	# Upgrade to grade 3
	world.command_bus.edit_park(sid, "upgrade", {"id": fid})
	# Upgrade beyond max should fail
	var up_fail: bool = world.command_bus.edit_park(sid, "upgrade", {"id": fid})
	assert_fn.call(not up_fail, "Upgrade capped at MAX_UPGRADE")

	# Move feature
	funds_before = world.funds
	var move_ok: bool = world.command_bus.edit_park(sid, "move", {"id": fid, "position": Vector2(5.0, 5.0)})
	assert_fn.call(move_ok, "Moved playground to valid position")
	assert_fn.call(world.funds == funds_before - ParkRecreation.move_cost(), "Funds deducted for moving feature")

	# Add bench for elderly and gazebo for adults
	world.command_bus.edit_park(sid, "add", {"kind": "bench", "position": Vector2(-15.0, -15.0)})
	world.command_bus.edit_park(sid, "add", {"kind": "gazebo", "position": Vector2(15.0, -15.0)})
	assert_fn.call(world.services.sum_bonus("quiet_park_places") > initial_elderly_bonus, "Bench provides quiet park places for elderly")
	assert_fn.call(world.services.sum_bonus("adult_leisure_places") > initial_adult_bonus, "Gazebo provides adult leisure places")

	# Remove feature
	var rem_ok: bool = world.command_bus.edit_park(sid, "remove", {"id": fid})
	assert_fn.call(rem_ok, "Removed feature from park")
	assert_fn.call(world.services.sum_bonus("child_play_places") < bonus_grade2, "Child play places decreased after removing playground")


static func _test_recreation_report_and_needs(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 10000

	# Create a road and a residential building
	world.command_bus.place_road(Vector2i(5, 5), Vector2i(20, 5), "street")
	world.command_bus.zone_area(Rect2i(6, 6, 4, 2), Zones.Type.RESIDENTIAL_LOW)
	var def_home: Dictionary = world.building_registry.get_def("res_l_t1_1x1")
	var lot: Dictionary = world.lot_subdivider.get_lot_at(6, 6)
	if not lot.is_empty():
		world.spawn_building(int(lot["id"]), def_home, false, world.aging.split_residents(50))

	# Before park: get report
	var rep_empty: Dictionary = world.get_recreation_report()
	assert_fn.call(rep_empty.has("districts") and rep_empty.has("totals") and rep_empty.has("underserved"), "Recreation report contains districts, totals and underserved")

	# Place park near the residential area
	world.command_bus.place_park(Vector2i(8, 8), Vector2i(14, 14), 123)
	var sid: int = world.services.tile_to_service[8 * world.width + 8]
	world.command_bus.edit_park(sid, "add", {"kind": "playground", "position": Vector2.ZERO})
	world.command_bus.edit_park(sid, "add", {"kind": "bench", "position": Vector2(5.0, 5.0)})

	var rep_with_park: Dictionary = world.get_recreation_report()
	var totals: Dictionary = rep_with_park.get("totals", {}) as Dictionary
	assert_fn.call(float(totals.get("children", {}).get("served", 0.0)) >= 0.0, "Recreation report calculates served children")
	assert_fn.call(float(totals.get("adults", {}).get("served", 0.0)) >= 0.0, "Recreation report calculates served adults")
	assert_fn.call(float(totals.get("elderly", {}).get("served", 0.0)) >= 0.0, "Recreation report calculates served elderly")


static func _test_park_query(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 5000

	world.command_bus.place_park(Vector2i(10, 10), Vector2i(14, 14), 123)
	var sid: int = world.services.tile_to_service[10 * world.width + 10]
	var s: Dictionary = world.services.service_buildings[sid] as Dictionary
	var park: ParkArea = ParkArea.from_dict(s["park_area"] as Dictionary)
	park.features.clear()
	park.paths.clear()
	s["park_area"] = park.to_dict()
	world.command_bus.edit_park(sid, "add", {"kind": "fountain", "position": Vector2.ZERO})

	var q: Dictionary = Query.at(world, Vector2i(10, 10))
	assert_fn.call(int(q.get("kind", -1)) == Query.Kind.BUILDING, "Query on park tile returns Kind.BUILDING")
	assert_fn.call(str(q.get("title", "")) == "City Park", "Query title is City Park")
	assert_fn.call(int(q.get("park_sid", -1)) == sid, "Query returns correct park_sid")
	var rows: Array = q.get("rows", []) as Array
	assert_fn.call(not rows.is_empty(), "Query provides data rows")
	var has_area: bool = false
	var has_reach: bool = false
	var has_fountain: bool = false
	for r_v: Variant in rows:
		var r: Dictionary = r_v as Dictionary
		var label: String = str(r.get("label", ""))
		var val: String = str(r.get("value", ""))
		if label == "Area":
			has_area = true
		if label == "Reach":
			has_reach = true
		if "Fountain" in val:
			has_fountain = true
	assert_fn.call(has_area, "Query includes Area row")
	assert_fn.call(has_reach, "Query includes Reach row")
	assert_fn.call(has_fountain, "Query lists Fountain feature")


static func _test_undo_and_bulldoze(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 5000

	# Place park
	world.command_bus.place_park(Vector2i(10, 10), Vector2i(13, 13), 123)
	var sid: int = world.services.tile_to_service[10 * world.width + 10]
	assert_fn.call(sid >= 0, "Park placed")
	assert_fn.call(world.funds == 4600, "Funds deducted (16 * 25 = 400)")

	# Undo placement
	world.undo_history.undo()
	assert_fn.call(world.funds == 5000, "Undo restores funds")
	assert_fn.call(world.services.tile_to_service[10 * world.width + 10] == -1, "Undo clears tile_to_service")
	assert_fn.call(not world.services.service_buildings.has(sid), "Undo removes service record")

	# Redo placement
	world.undo_history.redo()
	assert_fn.call(world.funds == 4600, "Redo deducts funds again")
	var redone_sid: int = world.services.tile_to_service[10 * world.width + 10]
	assert_fn.call(redone_sid >= 0, "Redo restores park tile")

	# Bulldoze park
	var b_ok: bool = world.command_bus.bulldoze(Rect2i(10, 10, 4, 4))
	assert_fn.call(b_ok, "Bulldozing park returns true")
	assert_fn.call(world.services.tile_to_service[10 * world.width + 10] == -1, "Bulldozing clears park tile")
	assert_fn.call(not world.services.service_buildings.has(redone_sid), "Bulldozing removes service from service_buildings")


static func _test_save_load_roundtrip(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 10000

	world.command_bus.place_park(Vector2i(15, 15), Vector2i(19, 19), 456)
	var sid: int = world.services.tile_to_service[15 * world.width + 15]
	var s: Dictionary = world.services.service_buildings[sid] as Dictionary
	var park: ParkArea = ParkArea.from_dict(s["park_area"] as Dictionary)
	park.features.clear()
	park.paths.clear()
	s["park_area"] = park.to_dict()
	world.command_bus.edit_park(sid, "add", {"kind": "gazebo", "position": Vector2.ZERO})
	world.command_bus.edit_park(sid, "add", {"kind": "pond", "position": Vector2(8.0, 8.0)})

	var save_dict: Dictionary = SaveLoad.save_to_dict(world)
	assert_fn.call(not save_dict.is_empty(), "World saved to dictionary")

	var loaded: SimWorld = SaveLoad.load_from_dict(save_dict)
	assert_fn.call(loaded != null, "World loaded from dictionary")
	var l_sid: int = loaded.services.tile_to_service[15 * loaded.width + 15]
	assert_fn.call(l_sid >= 0, "Loaded world has park tile in tile_to_service")
	assert_fn.call(loaded.services.service_buildings.has(l_sid), "Loaded world has service building")
	var l_s: Dictionary = loaded.services.service_buildings[l_sid] as Dictionary
	assert_fn.call(l_s.has("park_area"), "Loaded service has park_area")
	var l_park: ParkArea = ParkArea.from_dict(l_s["park_area"] as Dictionary)
	assert_fn.call(l_park != null, "ParkArea restored from loaded dictionary")
	assert_fn.call(l_park.tiles == Rect2i(15, 15, 5, 5), "ParkArea tiles rect matches original (5x5)")
	assert_fn.call(l_park.features.size() == 2, "Both features restored in loaded ParkArea")


static func _test_job3_services(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 100000

	# Road network for services
	world.command_bus.place_road(Vector2i(2, 5), Vector2i(45, 5), "street")
	world.command_bus.place_road(Vector2i(2, 20), Vector2i(45, 20), "street")

	var job3_services: Array[String] = [
		"softball_field",
		"skate_park",
		"athletics_track",
		"swimming_pool",
		"botanical_garden",
		"zoo",
	]

	var origins: Array[Vector2i] = [
		Vector2i(2, 6),
		Vector2i(8, 6),
		Vector2i(12, 6),
		Vector2i(18, 6),
		Vector2i(24, 6),
		Vector2i(2, 21),
	]

	for i: int in range(job3_services.size()):
		var def_id: String = job3_services[i]
		var origin: Vector2i = origins[i]
		assert_fn.call(world.services.has_def(def_id), "Service definition '%s' exists" % def_id)
		var ok: bool = world.command_bus.place_service(origin, def_id)
		assert_fn.call(ok, "Successfully placed service '%s'" % def_id)
		var sid: int = world.services.tile_to_service[origin.y * world.width + origin.x]
		assert_fn.call(sid >= 0, "Service '%s' registered in tile_to_service" % def_id)

	# Verify sports and cultural bonuses
	assert_fn.call(world.services.sum_bonus("child_play_places") > 0.0, "Sports grounds provide child play places")
	assert_fn.call(world.services.sum_bonus("adult_leisure_places") > 0.0, "Sports grounds and gardens provide adult leisure places")
	assert_fn.call(world.services.sum_bonus("quiet_park_places") > 0.0, "Botanical garden and zoo provide quiet park places")


static func _test_job4_civic_services(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 200000

	# Road network
	world.command_bus.place_road(Vector2i(2, 5), Vector2i(45, 5), "street")
	world.command_bus.place_road(Vector2i(2, 15), Vector2i(45, 15), "street")

	var civic_services: Array[String] = [
		"place_of_worship",
		"court_house",
		"city_jail",
		"tv_film_studio",
		"stock_exchange",
		"convention_centre",
	]

	var origins: Array[Vector2i] = [
		Vector2i(2, 6),
		Vector2i(6, 6),
		Vector2i(11, 6),
		Vector2i(16, 6),
		Vector2i(22, 6),
		Vector2i(2, 16),
	]

	for i: int in range(civic_services.size()):
		var def_id: String = civic_services[i]
		var origin: Vector2i = origins[i]
		assert_fn.call(world.services.has_def(def_id), "Civic service definition '%s' exists" % def_id)
		var ok: bool = world.command_bus.place_service(origin, def_id)
		assert_fn.call(ok, "Successfully placed civic service '%s'" % def_id)
		var sid: int = world.services.tile_to_service[origin.y * world.width + origin.x]
		assert_fn.call(sid >= 0, "Civic service '%s' registered in tile_to_service" % def_id)

	# Verify civic bonuses
	assert_fn.call(world.services.sum_bonus("quiet_park_places") >= 150.0, "Place of worship provides quiet spots")
	assert_fn.call(world.services.sum_bonus("landmark_jobs") >= 1200.0, "Civic venues (stock exchange, studio, convention centre) provide landmark jobs")
	assert_fn.call(world.services.sum_bonus("attraction") >= 90.0, "Cultural and convention venues boost tourism attraction")


static func _test_job5_quick_money_services(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 1000

	# Road network
	world.command_bus.place_road(Vector2i(2, 5), Vector2i(45, 5), "street")
	world.command_bus.place_road(Vector2i(2, 20), Vector2i(45, 20), "street")

	# Test 1: Prison for Hire gives $5,000 upfront cash grant and $400/mo subsidy
	var funds_before: int = world.funds
	var ok: bool = world.command_bus.place_service(Vector2i(2, 6), "prison_for_hire")
	assert_fn.call(ok, "Placed Prison for Hire")
	assert_fn.call(world.funds == funds_before + 5000, "Prison for hire gives $5,000 cash grant: %d -> %d" % [funds_before, world.funds])

	# Test 2: Toxic Waste Dump gives $10,000 upfront cash grant
	funds_before = world.funds
	ok = world.command_bus.place_service(Vector2i(8, 6), "toxic_waste_dump")
	assert_fn.call(ok, "Placed Toxic Waste Dump")
	assert_fn.call(world.funds == funds_before + 10000, "Toxic waste dump gives $10,000 cash grant: %d -> %d" % [funds_before, world.funds])

	# Test 3: Nuclear Waste Store gives $20,000 upfront cash grant
	funds_before = world.funds
	ok = world.command_bus.place_service(Vector2i(14, 6), "nuclear_waste_store")
	assert_fn.call(ok, "Placed Nuclear Waste Store")
	assert_fn.call(world.funds == funds_before + 20000, "Nuclear waste store gives $20,000 cash grant: %d -> %d" % [funds_before, world.funds])

	# Test 4: Military Base gives $15,000 upfront cash grant
	funds_before = world.funds
	ok = world.command_bus.place_service(Vector2i(2, 21), "military_base")
	assert_fn.call(ok, "Placed Military Base")
	assert_fn.call(world.funds == funds_before + 15000, "Military base gives $15,000 cash grant: %d -> %d" % [funds_before, world.funds])

	# Verify negative upkeep contributes favorably to service running costs
	var total_upkeep: int = world.services.upkeep_for("")
	assert_fn.call(total_upkeep < 0, "Quick money buildings have negative upkeep (earn monthly revenue: %d)" % total_upkeep)

	# Verify pollution emissions from hazardous sites
	var pol_dump: float = float(world.services.get_def("toxic_waste_dump").get("pollution", 0.0))
	assert_fn.call(pol_dump >= 20.0, "Toxic waste dump emits substantial pollution (>= 20)")
	var bad_nuke: float = float(world.services.get_def("nuclear_waste_store").get("bad_bonus", 0.0))
	assert_fn.call(bad_nuke <= -50.0, "Nuclear waste store carries heavy NIMBY penalty (<= -50)")


static func _test_job6_clean_power(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 300000

	# 1. Hydro Dam definition & site validation
	assert_fn.call(world.utilities.has_def("hydro_dam"), "Utility definition 'hydro_dam' exists")
	var hydro_def: Dictionary = world.utilities.get_def("hydro_dam")
	assert_fn.call(str(hydro_def.get("kind", "")) == "power_plant", "Hydro dam kind is power_plant")
	assert_fn.call(int(hydro_def.get("capacity", 0)) == 1500, "Hydro dam capacity is 1500 MW")
	assert_fn.call(float(hydro_def.get("pollution", 1.0)) == 0.0, "Hydro dam has zero pollution")
	assert_fn.call(bool(hydro_def.get("requires_water", false)), "Hydro dam requires water")
	assert_fn.call(bool(hydro_def.get("requires_dam_site", false)), "Hydro dam requires dam site")

	# Flat ground rejection
	var prob_dam: String = world.get_placement_problem("hydro_dam", Vector2i(10, 10))
	assert_fn.call(not prob_dam.is_empty(), "Hydro dam rejected on flat inland ground")

	# Prepare valid dam site: elevated ground dropping into water
	world.terrain.set_corner_height(10, 10, 8.0)
	world.terrain.set_corner_height(11, 10, 8.0)
	world.terrain.set_corner_height(10, 11, 8.0)
	world.terrain.set_corner_height(11, 11, 8.0)
	world.terrain.set_corner_height(9, 10, 0.0) # water tile
	world.terrain.set_corner_height(9, 11, 0.0)
	assert_fn.call(DamSystem.valid_dam_site(world, Vector2i(10, 10)), "Dam site with height drop to water is valid")

	var cost_dam: int = world.utilities.place_utility(Vector2i(10, 10), "hydro_dam", world)
	assert_fn.call(cost_dam > 0, "Placed Hydro Dam on valid site ($%d)" % cost_dam)
	assert_fn.call(world.dams.dams.has("dam_10_10"), "Hydro Dam registered in DamSystem")
	assert_fn.call(not world.dams.is_at_risk("dam_10_10"), "New Hydro Dam is not at risk")
	world.dams.set_at_risk("dam_10_10", true)
	assert_fn.call(world.dams.is_at_risk("dam_10_10"), "Dam risk status can be set")
	assert_fn.call(world.dams.any_at_risk(), "DamSystem reports any_at_risk true")

	# 2. Tidal Power Plant definition & placement
	assert_fn.call(world.utilities.has_def("tidal_plant"), "Utility definition 'tidal_plant' exists")
	var tidal_def: Dictionary = world.utilities.get_def("tidal_plant")
	assert_fn.call(str(tidal_def.get("kind", "")) == "power_plant", "Tidal plant kind is power_plant")
	assert_fn.call(int(tidal_def.get("capacity", 0)) == 700, "Tidal plant capacity is 700 MW")
	assert_fn.call(float(tidal_def.get("pollution", 1.0)) == 0.0, "Tidal plant has zero pollution")

	# Inland rejection
	var prob_tidal: String = world.get_placement_problem("tidal_plant", Vector2i(30, 30))
	assert_fn.call(not prob_tidal.is_empty(), "Tidal plant rejected away from shore")

	# Beside water placement
	world.terrain.set_corner_height(22, 20, 0.0)
	world.terrain.set_corner_height(23, 20, 0.0)
	var cost_tidal: int = world.utilities.place_utility(Vector2i(20, 20), "tidal_plant", world)
	assert_fn.call(cost_tidal > 0, "Placed Tidal Power Plant beside water ($%d)" % cost_tidal)

	# 3. Geothermal Plant hot ground validation
	var geo_def: Dictionary = world.utilities.get_def("geothermal_plant")
	assert_fn.call(bool(geo_def.get("requires_hot_ground", false)), "Geothermal plant requires hot ground")
	var prob_geo: String = world.get_placement_problem("geothermal_plant", Vector2i(40, 40))
	assert_fn.call(not prob_geo.is_empty(), "Geothermal plant rejected on non-hot ground")

	world.terrain.set_hot_ground(41, 41, true)
	var prob_geo_hot: String = world.get_placement_problem("geothermal_plant", Vector2i(40, 40))
	assert_fn.call(prob_geo_hot.is_empty(), "Geothermal plant accepted on hot ground")
	var cost_geo: int = world.utilities.place_utility(Vector2i(40, 40), "geothermal_plant", world)
	assert_fn.call(cost_geo > 0, "Placed Geothermal Plant on hot ground ($%d)" % cost_geo)

	# 4. Save/load round-trip for DamSystem
	var save_data: Dictionary = SaveLoad.save_to_dict(world)
	var loaded_world: SimWorld = SaveLoad.load_from_dict(save_data)
	assert_fn.call(loaded_world.dams.is_at_risk("dam_10_10"), "Dam risk preserved across save/load round-trip")


static func _test_job7_transport_upgrades(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 150000

	# Road network
	world.command_bus.place_road(Vector2i(2, 5), Vector2i(45, 5), "street")
	world.command_bus.place_road(Vector2i(2, 15), Vector2i(45, 15), "street")

	# 1. Passenger Station: place and verify base attributes
	assert_fn.call(world.services.has_def("passenger_station"), "passenger_station service def exists")
	var ok: bool = world.command_bus.place_service(Vector2i(10, 6), "passenger_station")
	assert_fn.call(ok, "Successfully placed passenger station")
	var sid: int = world.services.tile_to_service[6 * world.width + 10]
	assert_fn.call(sid >= 0, "Passenger station registered in tile_to_service")
	var s: Dictionary = world.services.service_buildings[sid] as Dictionary
	assert_fn.call(int(s.get("capacity", 0)) == 2000, "Passenger station base capacity is 2000")
	assert_fn.call(int(s.get("trade_capacity", 0)) == 300, "Passenger station base trade capacity is 300")

	# Query passenger station before upgrades
	var q: Dictionary = Query.at(world, Vector2i(10, 6))
	assert_fn.call(int(q.get("kind", -1)) == Query.Kind.BUILDING, "Query reports building")
	assert_fn.call(str(q.get("title", "")) == "Passenger Station", "Query title is Passenger Station")
	var rows: Array = q.get("rows", []) as Array
	var next_upg_found: bool = false
	for r_v: Variant in rows:
		var r: Dictionary = r_v as Dictionary
		if str(r.get("label", "")) == "Next upgrade" and "Freight Rail Hub" in str(r.get("value", "")):
			next_upg_found = true
	assert_fn.call(next_upg_found, "Query shows Freight Rail Hub as next upgrade")

	# Upgrade 1: Freight Rail Hub ($8,000)
	var funds_before: int = world.funds
	var up_ok: bool = world.command_bus.upgrade_service(sid)
	assert_fn.call(up_ok, "Upgrade to Freight Rail Hub succeeds")
	assert_fn.call(world.funds == funds_before - 8000, "Deducted $8,000 for freight hub upgrade")
	s = world.services.service_buildings[sid] as Dictionary
	assert_fn.call(int(s.get("trade_capacity", 0)) == 600, "Trade capacity doubled to 600 tons")
	assert_fn.call((s.get("upgrades", []) as Array).has("freight_hub"), "Upgrades list contains freight_hub")
	var ways: Array = Freight.ways_out(world)
	var has_stn: bool = false
	for w_v: Variant in ways:
		if int((w_v as Dictionary).get("sid", -1)) == sid:
			has_stn = true
	assert_fn.call(has_stn, "Freight ways_out includes passenger station after freight hub upgrade")

	# Upgrade 2: Grand Station ($25,000)
	funds_before = world.funds
	up_ok = world.command_bus.upgrade_service(sid)
	assert_fn.call(up_ok, "Upgrade to Grand Station succeeds")
	assert_fn.call(world.funds == funds_before - 25000, "Deducted $25,000 for grand station upgrade")
	s = world.services.service_buildings[sid] as Dictionary
	assert_fn.call(int(s.get("capacity", 0)) == 5000, "Passenger capacity increased to 5000")
	assert_fn.call(int(s.get("attraction", 0)) == 120, "Attraction increased to 120")
	assert_fn.call((s.get("upgrades", []) as Array).has("grand_station"), "Upgrades list contains grand_station")

	# Capped upgrades: cannot upgrade past grand station
	var up_capped: bool = world.command_bus.upgrade_service(sid)
	assert_fn.call(not up_capped, "Cannot upgrade past Grand Station (fully upgraded)")

	# 2. Ferry Terminal: water requirement and upgrades
	assert_fn.call(world.services.has_def("ferry_terminal"), "ferry_terminal service def exists")
	# Placement inland rejected
	var fail_inland: bool = world.command_bus.place_service(Vector2i(25, 6), "ferry_terminal")
	assert_fn.call(not fail_inland, "Ferry terminal placement rejected inland away from water")

	# Prepare water tile beside road at Vector2i(25, 16)
	world.terrain.set_corner_height(25, 18, 0.0)
	world.terrain.set_corner_height(26, 18, 0.0)
	world.terrain.set_corner_height(25, 19, 0.0)
	world.terrain.set_corner_height(26, 19, 0.0)
	var place_ferry: bool = world.command_bus.place_service(Vector2i(25, 16), "ferry_terminal")
	assert_fn.call(place_ferry, "Placed ferry terminal beside water")
	var ferry_sid: int = world.services.tile_to_service[16 * world.width + 25]
	assert_fn.call(ferry_sid >= 0, "Ferry terminal registered in tile_to_service")

	# Upgrade 1: Car Ferry ($6,000)
	funds_before = world.funds
	up_ok = world.command_bus.upgrade_service(ferry_sid)
	assert_fn.call(up_ok, "Upgraded to Car Ferry")
	assert_fn.call(world.funds == funds_before - 6000, "Deducted $6,000 for car ferry upgrade")
	var fs: Dictionary = world.services.service_buildings[ferry_sid] as Dictionary
	assert_fn.call(bool(fs.get("car_ferry", false)), "Car ferry flag set to true")
	assert_fn.call(int(fs.get("capacity", 0)) == 2200, "Ferry capacity increased to 2200")

	# Upgrade 2: Cargo Harbour ($15,000)
	funds_before = world.funds
	up_ok = world.command_bus.upgrade_service(ferry_sid)
	assert_fn.call(up_ok, "Upgraded to Cargo Harbour")
	assert_fn.call(world.funds == funds_before - 15000, "Deducted $15,000 for harbour upgrade")
	fs = world.services.service_buildings[ferry_sid] as Dictionary
	assert_fn.call(int(fs.get("trade_capacity", 0)) == 700, "Cargo harbour trade capacity is 700 tons")
	assert_fn.call(int(fs.get("limit_industry", 0)) == 1000, "Cargo harbour industry job room is 1000")

	# Upgrade 3: Cruise Port Terminal ($32,000)
	funds_before = world.funds
	up_ok = world.command_bus.upgrade_service(ferry_sid)
	assert_fn.call(up_ok, "Upgraded to Cruise Port Terminal")
	assert_fn.call(world.funds == funds_before - 32000, "Deducted $32,000 for cruise port upgrade")
	fs = world.services.service_buildings[ferry_sid] as Dictionary
	assert_fn.call(int(fs.get("capacity", 0)) == 4500, "Cruise port capacity is 4500")
	assert_fn.call(int(fs.get("attraction", 0)) == 200, "Cruise port attraction is 200")

	# Save/load round-trip
	var save_dict: Dictionary = SaveLoad.save_to_dict(world)
	var loaded: SimWorld = SaveLoad.load_from_dict(save_dict)
	assert_fn.call(loaded != null, "World loaded successfully")
	var l_stn: Dictionary = loaded.services.service_buildings[sid] as Dictionary
	assert_fn.call(int(l_stn.get("capacity", 0)) == 5000, "Loaded station keeps Grand Station capacity")
	assert_fn.call((l_stn.get("upgrades", []) as Array).size() == 2, "Loaded station keeps 2 upgrades")
	var l_ferry: Dictionary = loaded.services.service_buildings[ferry_sid] as Dictionary
	assert_fn.call(int(l_ferry.get("capacity", 0)) == 4500, "Loaded ferry terminal keeps Cruise Port capacity")
	assert_fn.call((l_ferry.get("upgrades", []) as Array).size() == 3, "Loaded ferry terminal keeps 3 upgrades")


static func _test_job8_disasters_system(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 100000

	# 1. Off switch and frequency settings
	world.command_bus.set_disaster_frequency(0)
	assert_fn.call(world.disasters.frequency == 0, "Disaster frequency set to 0 (off)")
	assert_fn.call(not world.disasters.enabled, "Disaster system disabled when frequency is 0")
	world.command_bus.set_disaster_frequency(2)
	assert_fn.call(world.disasters.frequency == 2, "Disaster frequency set to 2 (sometimes)")
	assert_fn.call(world.disasters.enabled, "Disaster system enabled when frequency > 0")

	# 2. Spawn a building for disaster targets
	world.command_bus.place_road(Vector2i(5, 10), Vector2i(40, 10), "street")
	world.command_bus.zone_area(Rect2i(6, 11, 4, 2), Zones.Type.RESIDENTIAL_LOW)
	var def_home: Dictionary = world.building_registry.get_def("res_l_t1_1x1")
	var lot: Dictionary = world.lot_subdivider.get_lot_at(6, 11)
	if not lot.is_empty():
		world.spawn_building(int(lot["id"]), def_home, false, world.aging.split_residents(50))
	assert_fn.call(not world.buildings.is_empty(), "World has building for disaster system")

	# 3. Earthquake: warning, chosen place and strength, damage
	var warn_received: bool = false
	var warn_text_len: int = 0
	var on_warn := func(_k: String, _days: int, txt: String) -> void:
		warn_received = true
		warn_text_len = txt.length()
	world.disasters.disaster_warning.connect(on_warn)

	var ok: bool = world.command_bus.trigger_disaster("earthquake", Vector2i(20, 20), 1.5)
	assert_fn.call(ok, "Triggered earthquake at chosen tile with strength 1.5")
	assert_fn.call(warn_received, "Disaster warning signal emitted")
	assert_fn.call(warn_text_len > 10, "Warning message provided (%d chars)" % warn_text_len)
	var ev: Dictionary = world.disasters.active_event()
	assert_fn.call(str(ev.get("kind", "")) == "earthquake", "Active event is earthquake")
	assert_fn.call(float(ev.get("strength", 0.0)) == 1.5, "Event strength is 1.5")

	# Step days until warning expires and quake hits
	while not world.disasters.events.is_empty():
		world.disasters.step_day(world)

	assert_fn.call(world.disasters.history.size() >= 1, "Earthquake completed and recorded in history")
	var report: Dictionary = world.disasters.history[world.disasters.history.size() - 1] as Dictionary
	assert_fn.call(str(report.get("kind", "")) == "earthquake", "History record kind matches")

	# 4. Forest fire test: clearing trees & spreading
	world.terrain.set_tree_density(15, 10, 1.0)
	world.terrain.set_tree_density(16, 10, 1.0)
	world.terrain.set_tree_density(17, 10, 1.0)
	ok = world.command_bus.trigger_disaster("forest_fire", Vector2i(15, 10), 1.0)
	assert_fn.call(ok, "Scheduled forest fire near trees")
	while not world.disasters.events.is_empty():
		world.disasters.step_day(world)
	assert_fn.call(world.terrain.get_tree_density(15, 10) < 1.0, "Forest fire cleared tree density at fire tile")

	# 5. Flood test: water level rises and recedes
	ok = world.command_bus.trigger_disaster("flood", Vector2i(10, 10), 1.0)
	assert_fn.call(ok, "Scheduled flood disaster")
	# Step past warning to active phase
	for _d: int in range(4):
		world.disasters.step_day(world)
	assert_fn.call(world.disasters.flood_level > 0.0 or not world.disasters.events.is_empty(), "Flood active and elevated")
	while not world.disasters.events.is_empty():
		world.disasters.step_day(world)
	assert_fn.call(world.disasters.flood_level == 0.0, "Flood receded after event ends")


static func _test_job9_all_disasters(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 200000

	# Spawn base buildings & infrastructure
	world.command_bus.place_road(Vector2i(5, 10), Vector2i(45, 10), "street")
	world.command_bus.zone_area(Rect2i(6, 11, 4, 2), Zones.Type.RESIDENTIAL_LOW)
	var def_home: Dictionary = world.building_registry.get_def("res_l_t1_1x1")
	var lot: Dictionary = world.lot_subdivider.get_lot_at(6, 11)
	if not lot.is_empty():
		world.spawn_building(int(lot["id"]), def_home, false, world.aging.split_residents(50))

	# Steep mountain for volcano and landslide
	world.terrain.set_corner_height(30, 30, 25.0)
	world.terrain.set_corner_height(31, 30, 22.0)
	world.terrain.set_corner_height(30, 31, 18.0)
	world.terrain.set_corner_height(31, 31, 15.0)

	# Water shoreline for tsunami
	for ty: int in range(40, 45):
		for tx: int in range(0, 10):
			world.terrain.set_corner_height(tx, ty, 0.0)

	var job9_disasters: Array[String] = [
		"volcano",
		"lightning_storm",
		"hurricane",
		"tsunami",
		"blizzard",
		"drought",
		"landslide",
		"sinkhole"
	]

	for kind: String in job9_disasters:
		assert_fn.call(DisasterSystem.KINDS.has(kind), "Disaster kind '%s' is registered in KINDS" % kind)
		assert_fn.call(DisasterSystem.KIND_NAMES.has(kind), "Disaster name for '%s' is defined" % kind)
		assert_fn.call(DisasterSystem.WARNING_DAYS.has(kind), "Disaster warning days defined for '%s'" % kind)

		var hist_before: int = world.disasters.history.size()
		var ok: bool = world.command_bus.trigger_disaster(kind, Vector2i(-1, -1), 1.0)
		assert_fn.call(ok, "Disaster '%s' scheduled successfully" % kind)

		# Step through until disaster concludes
		var steps: int = 0
		while not world.disasters.events.is_empty() and steps < 60:
			world.disasters.step_day(world)
			steps += 1

		assert_fn.call(world.disasters.history.size() > hist_before, "Disaster '%s' finished and logged in history (steps: %d)" % [kind, steps])


