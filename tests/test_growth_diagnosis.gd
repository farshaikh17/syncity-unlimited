extends RefCounted


static func run(check: Callable) -> void:
	_test_three_tiles(check)
	var w: SimWorld = SimWorld.new(42,32,32)
	w.terrain.heights.fill(12.0)
	w.milestones.unlock_all()
	var tile := Vector2i(9,11)
	check.call(str(GrowthDiagnosis.at(w,tile)["code"]) == "unzoned", "Empty land says to zone beside a road")
	w.command_bus.place_road(Vector2i(4,10),Vector2i(25,10),"street")
	w.command_bus.zone_area(Rect2i(9,11,2,2),Zones.Type.RESIDENTIAL_MEDIUM)
	var lot: Dictionary = w.lot_subdivider.get_lot_at(tile.x,tile.y)
	check.call(GrowthSystem.site_blocker(w,lot) == "power" and str(GrowthDiagnosis.at(w,tile)["code"]) == "power", "The diagnosis uses the same no-power gate as growth")
	var tool := ToolController.new()
	var panel := BuildingInfoPanel.new()
	panel.setup(w,tool)
	tool.tile_clicked.emit(tile)
	check.call(panel.get_window_control().visible and panel._growth_box.visible and panel._growth_reason.text.contains("no power") and panel._growth_action.text.contains("power plant"), "The actual tile-click signal shows the primary reason and remedy")
	w.cheats.set_flag(w,"unlimited_power",true)
	tool.tile_clicked.emit(tile)
	check.call(GrowthSystem.site_blocker(w,lot) == "water" and panel._growth_reason.text.contains("water"), "Fixing power reveals the next real gate")
	w.cheats.set_flag(w,"unlimited_water",true)
	w.demand_model.force_high = false
	w.demand_model.demand_by_cat_tier[Zones.Category.RESIDENTIAL] = [0.0,0.0,0.0]
	w.demand_model.held_back = ["homes"] as Array[String]
	check.call(str(GrowthDiagnosis.at(w,tile)["code"]) == "limit", "Actual published growth limit supplies its own remedy")
	w.demand_model.held_back.clear()
	check.call(str(GrowthDiagnosis.at(w,tile)["code"]) == "demand", "No demand is distinguished from a growth cap")
	w.demand_model.demand_by_cat_tier[Zones.Category.RESIDENTIAL] = [100.0,0.0,0.0]
	w.desirability_r_layer.set_value(tile.x,tile.y,0.0)
	check.call(str(GrowthDiagnosis.at(w,tile)["code"]) == "desirability", "Low desirability is diagnosed from the real growth threshold")
	w.civics.garbage_stress = 1.0
	check.call(str(GrowthDiagnosis.at(w,tile)["action"]).contains("garbage collection"), "Garbage remains an actionable growth diagnosis after renaming the visible factor")
	w.civics.garbage_stress = 0.0
	w.desirability_r_layer.set_value(tile.x,tile.y,255.0)
	w.utilities.growth_room["power"] = 0
	check.call(str(GrowthDiagnosis.at(w,tile)["code"]) == "capacity", "Connected but lacking spare capacity is distinct from no connection")
	w.utilities.growth_room["power"] = 100000
	w.utilities.growth_room["water"] = 100000
	var rng_before: int = w.rng.state
	var waits_before: Array = w.utilities.growth_waits.duplicate()
	var state_before: String = w.state_hash()
	var answer: Dictionary = GrowthDiagnosis.at(w,tile)
	check.call(not answer.is_empty() and w.rng.state == rng_before and w.utilities.growth_waits == waits_before and w.state_hash() == state_before, "Inspecting never mutates simulation, consumes randomness or changes growth waits")
	var bid: int = w.spawn_building(int(lot["id"]),w.building_registry.get_def("res_m_t1_1x1"),false)
	var b: Dictionary = w.buildings[bid]
	b["has_power"] = false
	b["has_water"] = false
	b["abandoned"] = true
	tool.tile_clicked.emit(tile)
	check.call(panel._growth_reason.text.contains("no power") and panel._problem_label.text.begins_with("Abandoned"), "Worn-out home shows main cause first and retains existing detailed verdict")
	b["has_power"] = true
	b["has_water"] = true
	b["abandoned"] = false
	b["unemployed_ratio"] = 0.9
	check.call(str(GrowthDiagnosis.at(w,tile)["code"]) == "jobs", "Unreachable jobs give the player a practical action")
	b["unemployed_ratio"] = 0.0
	b["abandoned"] = true
	check.call(str(GrowthDiagnosis.at(w,tile)["code"]) == "recovering", "An abandoned building with resolved causes explains recovery timing")
	for cat: int in [Zones.Category.COMMERCIAL, Zones.Category.INDUSTRIAL]:
		var at := Vector2i(15 if cat == Zones.Category.COMMERCIAL else 20,11)
		w.command_bus.zone_area(Rect2i(at,Vector2i(2,2)),Zones.Type.COMMERCIAL_LOW if cat == Zones.Category.COMMERCIAL else Zones.Type.INDUSTRIAL_LOW)
		var other_lot: Dictionary = w.lot_subdivider.get_lot_at(at.x,at.y)
		var id: int = w.spawn_building(int(other_lot["id"]),w.building_registry.get_def("com_l_t1_2x2" if cat == Zones.Category.COMMERCIAL else "ind_l_t1_2x2"),false)
		w.buildings[id]["has_power"] = true
		w.goods.cut_off[id] = true
		tool.tile_clicked.emit(at)
		check.call(panel._growth_reason.text.contains("Deliveries") and panel._growth_action.text.contains("Connect"), "Shops and factories show a real delivery blocker")
	tool.tile_clicked.emit(Vector2i(9,10))
	check.call(not panel._growth_box.visible, "Road query retains its own controls without a growth heading")
	panel.free()
	tool.reach_ring.free()
	tool.free()

## Reproduce both orientations of the owner's 3-tile residential strip using
## normal zoning, utility, and monthly simulation commands (no growth cheat).
static func _test_three_tiles(check: Callable) -> void:
	for along: bool in [true, false]:
		var w: SimWorld = SimWorld.new(42, 64, 64)
		w.terrain.heights.fill(2.0)
		w.milestones.unlock_all()
		w.funds = 5000000
		w.command_bus.place_road(Vector2i(5, 10), Vector2i(30, 10), "street")
		w.command_bus.place_service(Vector2i(5, 7), "gas_plant")
		w.command_bus.place_service(Vector2i(8, 7), "water_tower")
		w.command_bus.zone_area(Rect2i(10, 11, 3 if along else 1, 1 if along else 3), Zones.Type.RESIDENTIAL_LOW)
		check.call(w.lot_subdivider.lots.size() == (2 if along else 1), "Three tiles form plots by road frontage, not by tile count")
		w.tick(30)
		check.call(w.buildings.size() == (2 if along else 1), "A tiny zoning (up to four plots) fills in the first month, so three tiles are never left with one home (fault 4)")
		w.tick(30)
		check.call(w.buildings.size() == (2 if along else 1), "Both frontage plots grow in two months; the deep strip has one plot")
		var spare: Vector2i = Vector2i(11, 11) if along else Vector2i(10, 12)
		var q: Dictionary = Query.at(w, spare)
		var growth: Dictionary = q["growth"]
		check.call(q["title"] == "Occupied plot" and q["verdict_ok"] and growth["code"] == "occupied_plot", "The unused footprint is reported as part of the existing property, not waiting for a second home")
		if not along:
			q = Query.at(w, Vector2i(10, 13))
			check.call(q["title"] == "Plot yard" and q["verdict_ok"] and q["growth"]["code"] == "yard", "The third tile behind the frontage is correctly reported as a yard")
		var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(w))
		check.call(Query.at(loaded, spare)["growth"]["code"] == "occupied_plot", "Reserved property footprint remains correct after save and load")
