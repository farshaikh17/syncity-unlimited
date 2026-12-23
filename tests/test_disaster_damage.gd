class_name TestDisasterDamage
extends RefCounted
## Disasters break roads, plants and public buildings, cost money, never pay out, and crews put everything back.


static func run(assert_fn: Callable) -> void:
	_test_meteor(assert_fn)
	_test_plant(assert_fn)
	_test_never_a_gift(assert_fn)
	_test_road_beside_a_hole(assert_fn)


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
