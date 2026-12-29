class_name TestDisasterDamage
extends RefCounted
## Disasters break roads, plants and public buildings, cost money, never pay out, and crews put everything back.


static func run(assert_fn: Callable) -> void:
	_test_meteor(assert_fn)
	_test_plant(assert_fn)
	_test_never_a_gift(assert_fn)
	_test_road_beside_a_hole(assert_fn)
	_test_custom_disasters(assert_fn)


static func _town() -> SimWorld:
	var world: SimWorld = TestGrowthBalance._town()
	world.tick(30 * 12)
	return world


static func _test_meteor(assert_fn: Callable) -> void:
	var world: SimWorld = _town()
	var roads: int = world.road_graph.road_tiles.size()
	var lots: int = world.lot_subdivider.lots.size()
	var d: DisasterSystem = world.wide.disasters
	d.schedule(world, "meteor", Vector2i(45, 49))
	world.tick(3)
	var gone: int = roads - world.road_graph.road_tiles.size()
	assert_fn.call(gone >= 5 and d.repairs.count("road") == gone, "A meteor breaks the roads it hits (%d pieces)" % gone)
	var view: DisasterView = DisasterView.new()
	view.setup(world, null)
	assert_fn.call(view._update_holes(d).size() == gone, "Every broken road shows a hole")
	var again: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	assert_fn.call(again.wide.disasters.repairs.jobs.size() == d.repairs.jobs.size(), "Repair work is saved with the city")
	for w: SimWorld in [world, again] as Array[SimWorld]:
		w.tick(40)
	assert_fn.call(view._update_holes(d).is_empty(), "A mended road shows no hole")
	view.free()
	assert_fn.call(world.road_graph.road_tiles.size() == roads and d.repairs.jobs.is_empty(), "Crews put every road piece back")
	assert_fn.call(world.lot_subdivider.lots.size() >= lots * 9 / 10, "The plots along the road are still there (%d of %d)" % [world.lot_subdivider.lots.size(), lots])
	assert_fn.call(again.state_hash() == world.state_hash(), "A city loaded in the middle of the repairs carries on the same")


static func _test_plant(assert_fn: Callable) -> void:
	var world: SimWorld = _town()
	var crews: RepairCrews = world.wide.disasters.repairs
	assert_fn.call(crews.break_building(world, Vector2i(26, 66), 10, 0.4), "A power plant can break")
	assert_fn.call(not crews.break_building(world, Vector2i(27, 67), 10, 0.4), "It breaks only once")
	assert_fn.call(int(world.utilities.get_balance(world, "power_plant")["supply"]) == 0, "A broken plant makes no power")
	var cost: int = crews.total_cost()
	var funds: int = world.funds
	for i: int in range(10):
		crews.step_day(world)
	assert_fn.call(int(world.utilities.get_balance(world, "power_plant")["supply"]) > 0 and cost > 0 and world.funds == funds - cost, "The crew repairs it and the city pays ($%d)" % cost)


static func _test_never_a_gift(assert_fn: Callable) -> void:
	for kind: String in ["tornado", "earthquake", "meteor"]:
		var world: SimWorld = _town()
		world.funds = 3000
		var report: Dictionary = {}
		world.wide.disasters.disaster_ended.connect(func(_k: String, r: Dictionary) -> void: report.merge(r))
		var before: int = 0
		world.wide.disasters.schedule(world, kind, Vector2i(45, 49))
		while report.is_empty():
			before = world.funds
			world.tick(1)
		assert_fn.call(int(report["relief"]) <= int(report["cost"]) and world.funds >= -1500, "%s: the help is never more than the bill, and the bill alone does not ruin a small city ($%d, was $%d)" % [kind, world.funds, before])


static func _test_road_beside_a_hole(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(9, 96, 96)
	world.terrain.heights.fill(2.0)
	world.funds = 1.0e9
	world.command_bus.place_road(Vector2i(10, 40), Vector2i(30, 40), "street")
	var roads: RoadMeshBuilder = RoadMeshBuilder.new()
	roads.setup(world)
	var hole: Vector2i = Vector2i(20, 40)
	var broke: bool = world.wide.disasters.repairs.break_road(world, hole, 5)
	RepairCrews.roads_changed(world, [hole] as Array[Vector2i])
	var beside: Vector2i = Vector2i(19, 40)
	assert_fn.call(world.wide.disasters.repairs.is_hole(world, hole) and not world.wide.disasters.repairs.is_hole(world, beside), "The hole is known, so no garden grows in it")
	assert_fn.call(broke and roads._broken_arms(beside, world.road_graph.get_neighbor_mask(beside)) == {1: "street"}, "The road beside a hole is drawn right up to it")
	assert_fn.call(roads._broken_arms(Vector2i(10, 40), world.road_graph.get_neighbor_mask(Vector2i(10, 40))).is_empty(), "A real dead end keeps its turning circle")
	world.tick(30)
	assert_fn.call(world.road_graph.has_road(hole) and roads._broken.is_empty(), "After the repair the road is whole again")
	roads.free()

static func _choice_world() -> SimWorld:
	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.terrain.heights.fill(12.0)
	world.milestones.enforce_unlocks = false
	world.funds = 1000000
	world.command_bus.place_road(Vector2i(3, 20), Vector2i(55, 20), "street")
	for x: int in [10, 18, 42]:
		var land: Vector2i = Vector2i(x, 21)
		world.command_bus.zone_area(Rect2i(land, Vector2i(2, 2)), Zones.Type.RESIDENTIAL_LOW)
		var lot: Dictionary = world.lot_subdivider.get_lot_at(land.x, land.y)
		if not lot.is_empty():
			world.spawn_building(int(lot["id"]), world.building_registry.get_def("res_l_t1_2x2"), false)
	return world


static func _test_custom_disasters(check: Callable) -> void:
	var center: Vector2i = Vector2i(32, 40)
	var probe: Vector2i = center + Vector2i(5, 0)
	for size: int in [2, 8]:
		var w: SimWorld = SimWorld.new(42, 64, 64)
		w.terrain.heights.fill(12.0)
		check.call(w.command_bus.schedule_disaster("meteor", center, size), "A chosen meteor can land on empty land")
		check.call(w.wide.disasters.active_event()["target"] == center and int(w.wide.disasters.active_event()["radius"]) == size, "Meteor retains selected position and radius")
		var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(w))
		check.call(int(loaded.wide.disasters.active_event()["radius"]) == size, "Meteor radius survives saving during warning")
		loaded.wide.disasters.step_day(loaded)
		loaded.wide.disasters.step_day(loaded)
		check.call((loaded.terrain.get_corner_height(probe.x, probe.y) < 12.0) == (size == 8), "Meteor crater follows radius %d" % size)
	for size: int in [2, 12]:
		var w: SimWorld = _choice_world()
		check.call(w.buildings.size() == 3, "Three actual houses for initial fire test")
		check.call(w.command_bus.schedule_disaster("fire", Vector2i(10, 21), size), "A chosen initial fire starts")
		check.call(w.fires.burning.size() == (1 if size == 2 else 2), "Fire radius %d controls which houses ignite initially" % size)
	var q: SimWorld = _choice_world()
	var tools: WorldTools = WorldTools.new()
	tools.setup(q, null)
	var panel: WorldPanel = WorldPanel.new()
	var districts: DistrictView = DistrictView.new()
	var weather: WeatherView = WeatherView.new()
	panel.setup(q, tools, districts, weather)
	panel.show_page("Disasters")
	check.call(panel._page_title.text == "Disasters", "Disasters has a named World page")
	var box: VBoxContainer = panel._tab_boxes["Disasters"]
	var choices: Array[Node] = box.find_children("*", "OptionButton", true, false)
	var picker: OptionButton = choices[1] as OptionButton
	picker.item_selected.emit(DisasterSystem.KINDS.find("earthquake"))
	var sliders: Array[Node] = box.find_children("*", "HSlider", true, false)
	check.call(sliders.size() == 2, "Earthquake displays radius and strength sliders")
	(sliders[0] as HSlider).value_changed.emit(3.0)
	(sliders[1] as HSlider).value_changed.emit(8.0)
	var choose: Button
	for node: Node in box.find_children("*", "Button", true, false):
		if (node as Button).text == "Choose place on map":
			choose = node as Button
			break
	check.call(choose != null, "Disaster target choice is plainly labelled")
	choose.pressed.emit()
	check.call(tools.kind == WorldTools.Kind.DISASTER and tools.disaster_radius == 3 and is_equal_approx(tools.disaster_magnitude, 8.0), "Real choose-place button sends the selected size and strength")
	tools.set_none()
	check.call(q.wide.disasters.events.is_empty(), "Cancelling the target tool starts nothing")
	choose.pressed.emit()
	tools._hover = Vector2i(10, 21)
	tools._drag_start = tools._hover
	check.call(tools._preview_tiles().size() == 29, "The selected radius is a circular map highlight")
	tools._finish_drag()
	var event: Dictionary = q.wide.disasters.active_event()
	check.call(event["target"] == Vector2i(10, 21) and int(event["radius"]) == 3 and float(event["magnitude"]) == 8.0, "Targeting schedules the selected earthquake")
	check.call(not tools.is_active(), "A disaster target is one-shot, not a repeated brush")
	check.call(not q.command_bus.schedule_disaster("meteor", center, 2), "Cannot stack another practice disaster during the warning")
	q.wide.disasters.step_day(q)
	for bid: int in q.buildings:
		var b: Dictionary = q.buildings[bid]
		if (b["origin"] as Vector2i).x >= 18:
			check.call(not bool(b["abandoned"]) and not q.fires.burning.has(bid), "Earthquake cannot damage or ignite a distant house")
	check.call(q.buildings.values().filter(func(b: Dictionary) -> bool: return (b["origin"] as Vector2i).x >= 18).size() == 2, "Both houses outside the earthquake radius survive")
	panel.free()
	weather.free()
	districts.free()
	tools.free()
