class_name TestHospitalGrowthLive
extends RefCounted
## Tests for Job 6: Hospital growth (more patients, more wings, more ambulances).


static func run(assert_fn: Callable) -> void:
	MegaProjects.instant_build = true
	_test_hospital_registration_and_initial_state(assert_fn)
	_test_more_wings_and_extensions(assert_fn)
	_test_more_patients_and_monthly_service(assert_fn)
	_test_hospital_upgrade_and_growth(assert_fn)
	_test_more_ambulances_in_emergency_view(assert_fn)
	_test_inspection_and_query(assert_fn)
	_test_save_load_roundtrip_and_legacy_compatibility(assert_fn)


static func _test_hospital_registration_and_initial_state(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(42, 64, 64)
	w.milestones.unlock_all()
	w.funds = 100000
	var bus: CommandBus = w.command_bus
	bus.place_road(Vector2i(10, 20), Vector2i(25, 20), "road")
	var placed: bool = bus.place_service(Vector2i(12, 17), "hospital")
	assert_fn.call(placed, "Hospital placed beside road")

	var sid: int = w.services.tile_to_service[17 * 64 + 12]
	assert_fn.call(sid > 0, "Hospital sid found on tile")
	assert_fn.call(w.hospital_growth.has_hospital(sid), "Hospital registered in HospitalGrowthSystem")

	var h: HospitalGrowth = w.hospital_growth.get_hospital(sid)
	assert_fn.call(h != null, "HospitalGrowth instance retrieved")
	assert_fn.call(h.level() == 1, "Hospital starts at Level 1")
	assert_fn.call(h.name() == "Community Hospital", "Hospital level 1 is Community Hospital")
	assert_fn.call(h.effective_capacity() == 1000, "Hospital level 1 capacity is 1,000")
	assert_fn.call(h.ambulances_capacity() == 1, "Hospital level 1 starts with 1 ambulance")
	assert_fn.call(h.wings_count() == 1, "Hospital level 1 starts with 1 clinical wing")
	assert_fn.call(h.wings()[0]["name"] == "Outpatient & Urgent Care", "Level 1 wing is Outpatient & Urgent Care")
	assert_fn.call(h.hospital_places() >= 750, "Hospital level 1 provides at least 750 places")


static func _test_more_wings_and_extensions(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(42, 64, 64)
	w.milestones.unlock_all()
	w.funds = 100000
	var bus: CommandBus = w.command_bus
	bus.place_road(Vector2i(10, 20), Vector2i(25, 20), "road")
	bus.place_service(Vector2i(12, 17), "hospital")
	var sid: int = w.services.tile_to_service[17 * 64 + 12]
	var h: HospitalGrowth = w.hospital_growth.get_hospital(sid)

	var base_cap: int = h.effective_capacity()
	var base_amb: int = h.ambulances_capacity()
	var base_rad: float = h.coverage_radius()
	var base_wings: int = h.wings_count()

	# Extend with an Extra Ward
	var ext_ok: bool = bus.extend(Vector2i(12, 17), "ward")
	assert_fn.call(ext_ok, "Ward extension added to hospital")
	w.hospital_growth.step_month(w)

	assert_fn.call(h.effective_capacity() > base_cap, "Ward wing increases patient capacity (from %d to %d)" % [base_cap, h.effective_capacity()])
	assert_fn.call(h.wings_count() == base_wings + 1, "Wings count increased by 1 for ward")

	# Extend with an Ambulance Bay
	var bay_ok: bool = bus.extend(Vector2i(12, 17), "ambulance_bay")
	assert_fn.call(bay_ok, "Ambulance Bay extension added to hospital")
	w.hospital_growth.step_month(w)

	assert_fn.call(h.ambulances_capacity() == base_amb + 2, "Ambulance Bay adds +2 ambulances (now %d)" % h.ambulances_capacity())
	assert_fn.call(h.coverage_radius() > base_rad, "Ambulance Bay extends coverage radius")

	# Extend with a Helipad
	var heli_ok: bool = bus.extend(Vector2i(12, 17), "helipad")
	assert_fn.call(heli_ok, "Helipad extension added to hospital")
	w.hospital_growth.step_month(w)

	assert_fn.call(h.ambulances_capacity() == base_amb + 3, "Helipad adds +1 air ambulance (total %d)" % h.ambulances_capacity())
	assert_fn.call(h.wings_count() >= 4, "Total wings includes clinical wing and all modular extensions")


static func _test_more_patients_and_monthly_service(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(42, 64, 64)
	w.milestones.unlock_all()
	w.funds = 100000
	var bus: CommandBus = w.command_bus
	bus.place_road(Vector2i(10, 20), Vector2i(30, 20), "road")
	bus.place_service(Vector2i(12, 17), "hospital")
	var sid: int = w.services.tile_to_service[17 * 64 + 12]
	var h: HospitalGrowth = w.hospital_growth.get_hospital(sid)

	# Populate residential homes near the hospital
	w.buildings[101] = {"id": 101, "origin": Vector2i(16, 18), "size": Vector2i(2, 2), "zone_cat": Zones.Category.RESIDENTIAL, "residents": 500, "abandoned": false}
	w.buildings[102] = {"id": 102, "origin": Vector2i(19, 18), "size": Vector2i(2, 2), "zone_cat": Zones.Category.RESIDENTIAL, "residents": 800, "abandoned": false}
	w.buildings[103] = {"id": 103, "origin": Vector2i(22, 18), "size": Vector2i(2, 2), "zone_cat": Zones.Category.RESIDENTIAL, "residents": 1200, "abandoned": false}
	w.demand_model.pop_total = 2500

	w.hospital_growth.step_month(w)
	var snap: Dictionary = h.get_snapshot()

	assert_fn.call(int(snap["patients_demand"]) > 0, "Hospital calculated monthly patient demand (%d patients)" % int(snap["patients_demand"]))
	assert_fn.call(int(snap["patients_served"]) > 0, "Hospital admitted and served patients (%d served)" % int(snap["patients_served"]))
	assert_fn.call(float(snap["load_ratio"]) > 0.0, "Hospital reports positive load ratio")
	assert_fn.call(int(snap["total_patients_served"]) >= int(snap["patients_served"]), "Lifetime served patients recorded")

	# Test extreme demand causing overflow
	var overflow_res: Dictionary = h.serve_patients(5000)
	assert_fn.call(int(overflow_res["unserved"]) > 0, "Overloaded hospital reports unserved overflow patients")
	assert_fn.call(float(overflow_res["load_ratio"]) > 1.0, "Overloaded hospital reports load ratio > 1.0")


static func _test_hospital_upgrade_and_growth(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(42, 64, 64)
	w.milestones.unlock_all()
	w.funds = 200000
	var bus: CommandBus = w.command_bus
	bus.place_road(Vector2i(10, 20), Vector2i(30, 20), "road")
	bus.place_service(Vector2i(12, 17), "hospital")
	var tile: Vector2i = Vector2i(12, 17)
	var sid: int = w.services.tile_to_service[17 * 64 + 12]
	var h: HospitalGrowth = w.hospital_growth.get_hospital(sid)

	assert_fn.call(h.level() == 1, "Starts at level 1")
	var can_up: Dictionary = w.hospital_growth.can_upgrade(sid, w)
	assert_fn.call(bool(can_up["ok"]), "Hospital can upgrade to level 2")

	# Start upgrade to Level 2
	var up_ok: bool = bus.upgrade_hospital(tile)
	assert_fn.call(up_ok, "CommandBus upgrade_hospital dispatched successfully")
	assert_fn.call(h.is_upgrading(), "Hospital is now upgrading")
	assert_fn.call(h.target_level() == 2, "Target level is 2")

	# Step months to complete construction
	while h.is_upgrading():
		w.hospital_growth.step_month(w)

	assert_fn.call(h.level() == 2, "Hospital upgraded to Level 2")
	assert_fn.call(h.name() == "District Hospital", "Level 2 name is District Hospital")
	assert_fn.call(h.effective_capacity() == 2500, "Level 2 capacity increased to 2,500")
	assert_fn.call(h.ambulances_capacity() == 2, "Level 2 has 2 ambulances")
	assert_fn.call(h.wings_count() == 2, "Level 2 has 2 clinical wings")
	assert_fn.call(h.wings()[1]["name"] == "Surgical Wing", "Level 2 unlocked Surgical Wing")

	# Progressively upgrade to Level 5 (Grand City Hospital)
	for lvl: int in [3, 4, 5]:
		var up_next: bool = bus.upgrade_hospital(tile)
		assert_fn.call(up_next, "Upgrade to level %d starts" % lvl)
		while h.is_upgrading():
			w.hospital_growth.step_month(w)

	assert_fn.call(h.level() == 5, "Hospital reached maximum Level 5")
	assert_fn.call(h.name() == "Grand City Hospital", "Level 5 is Grand City Hospital")
	assert_fn.call(h.effective_capacity() == 10000, "Level 5 capacity is 10,000 patients")
	assert_fn.call(h.ambulances_capacity() == 6, "Level 5 ambulance fleet scaled to 6 ambulances")
	assert_fn.call(h.wings_count() == 5, "Level 5 has 5 clinical wings")
	assert_fn.call(h.hospital_places() >= 8000, "Level 5 provides 8,000+ hospital places")


static func _test_more_ambulances_in_emergency_view(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(42, 64, 64)
	w.milestones.unlock_all()
	w.funds = 100000
	var bus: CommandBus = w.command_bus
	bus.place_road(Vector2i(10, 20), Vector2i(40, 20), "road")
	bus.place_service(Vector2i(12, 17), "hospital")
	var tile: Vector2i = Vector2i(12, 17)
	var sid: int = w.services.tile_to_service[17 * 64 + 12]
	var h: HospitalGrowth = w.hospital_growth.get_hospital(sid)

	# Upgrade to level 3 so hospital has 3 ambulances
	bus.upgrade_hospital(tile)
	while h.is_upgrading():
		w.hospital_growth.step_month(w)
	bus.upgrade_hospital(tile)
	while h.is_upgrading():
		w.hospital_growth.step_month(w)
	assert_fn.call(h.ambulances_capacity() == 3, "Hospital has 3 ambulances at level 3")

	# Add multiple homes and accidents along road
	w.buildings[201] = {"id": 201, "origin": Vector2i(20, 18), "size": Vector2i(2, 2), "zone_cat": Zones.Category.RESIDENTIAL, "residents": 400}
	w.buildings[202] = {"id": 202, "origin": Vector2i(30, 18), "size": Vector2i(2, 2), "zone_cat": Zones.Category.RESIDENTIAL, "residents": 600}
	w.road_wear.accidents[Vector2i(25, 20)] = 8 # Bad accident needing health ambulance
	w.road_wear.accidents[Vector2i(35, 20)] = 9 # Second bad accident

	var view: EmergencyView = EmergencyView.new()
	view.setup(w)

	# Step emergency view to dispatch vehicles
	for i: int in range(15):
		view._process(1.1)

	var health_units: int = 0
	for k_v: Variant in view.units.keys():
		var k: String = str(k_v)
		if k.begins_with("crash:health:") or k.begins_with("health:"):
			health_units += 1

	assert_fn.call(health_units >= 2, "Multiple ambulances dispatched simultaneously from hospital (%d active)" % health_units)
	view.free()


static func _test_inspection_and_query(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(42, 64, 64)
	w.milestones.unlock_all()
	w.funds = 100000
	var bus: CommandBus = w.command_bus
	bus.place_road(Vector2i(10, 20), Vector2i(25, 20), "road")
	bus.place_service(Vector2i(12, 17), "hospital")
	var tile: Vector2i = Vector2i(12, 17)

	var insp: Dictionary = w.get_hospital_inspection(tile)
	assert_fn.call(not insp.is_empty(), "get_hospital_inspection returns data")
	assert_fn.call(int(insp["level"]) == 1, "Inspection level is 1")
	assert_fn.call(str(insp["name"]) == "Community Hospital", "Inspection name matches level")
	assert_fn.call(int(insp["capacity"]) == 1000, "Inspection reports 1000 capacity")
	assert_fn.call(int(insp["ambulances_capacity"]) == 1, "Inspection reports 1 ambulance")
	assert_fn.call((insp["wings"] as Array).size() == 1, "Inspection lists clinical wings")
	assert_fn.call(insp.has("next_upgrade"), "Inspection includes next upgrade details")


static func _test_save_load_roundtrip_and_legacy_compatibility(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(42, 64, 64)
	w.milestones.unlock_all()
	w.funds = 100000
	var bus: CommandBus = w.command_bus
	bus.place_road(Vector2i(10, 20), Vector2i(25, 20), "road")
	bus.place_service(Vector2i(12, 17), "hospital")
	var tile: Vector2i = Vector2i(12, 17)
	var sid: int = w.services.tile_to_service[17 * 64 + 12]
	var h: HospitalGrowth = w.hospital_growth.get_hospital(sid)

	# Upgrade to level 2
	bus.upgrade_hospital(tile)
	while h.is_upgrading():
		w.hospital_growth.step_month(w)
	h.serve_patients(1800)

	# Serialize hospital_growth
	var saved_data: Dictionary = w.hospital_growth.to_dict()
	var restored_sys: HospitalGrowthSystem = HospitalGrowthSystem.from_dict(saved_data, w)

	assert_fn.call(restored_sys.has_hospital(sid), "Restored system has hospital sid")
	var restored_h: HospitalGrowth = restored_sys.get_hospital(sid)
	assert_fn.call(restored_h.level() == 2, "Restored hospital preserved Level 2")
	assert_fn.call(restored_h.effective_capacity() == 2500, "Restored hospital preserved capacity")
	assert_fn.call(restored_h.ambulances_capacity() == 2, "Restored hospital preserved 2 ambulances")

	# Legacy compatibility: simulate older save where hospital_growth dictionary is absent
	var legacy_sys: HospitalGrowthSystem = HospitalGrowthSystem.new()
	legacy_sys.restore_from_services(w.services, w)
	assert_fn.call(legacy_sys.has_hospital(sid), "Legacy restore cleanly creates HospitalGrowth from existing services")
	assert_fn.call(legacy_sys.get_hospital(sid).level() >= 1, "Legacy hospital initialized to valid operational level")
