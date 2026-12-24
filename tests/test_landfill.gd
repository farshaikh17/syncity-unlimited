class_name TestLandfill
extends RefCounted


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.milestones.unlock_all()
	world.terrain.heights.fill(2.0)
	world.funds = 500000
	world.demand_model.pop_total = 2000
	var first: Vector2i = Vector2i(10, 10)
	var second: Vector2i = Vector2i(20, 10)
	assert_fn.call(world.command_bus.place_service(first, "landfill") and world.command_bus.place_service(second, "landfill"),
		"Two landfills can be built")
	var sites: Array[Dictionary] = world.services.active_landfills()
	if sites.size() != 2:
		return
	var old: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	assert_fn.call(old.services.landfill_fraction(old.services.active_landfills()[0]) == 0.0,
		"A save without a fill value opens with an empty landfill")
	world.civics.step_environment(world)
	assert_fn.call(is_equal_approx(float(sites[0]["landfill_fill"]), 55.0)
		and is_equal_approx(float(sites[1]["landfill_fill"]), 6.6),
		"Landfills take waste up to their individual intake, beyond the town's own collection")
	var cap: float = float(world.services.get_def("landfill")["fill_capacity"])
	sites[0]["landfill_fill"] = cap - 1.0
	sites[1]["landfill_fill"] = cap - 1.0
	world.civics.step_environment(world)
	assert_fn.call(world.services.landfill_fraction(sites[0]) == 1.0 and world.services.landfill_fraction(sites[1]) == 1.0
		and is_equal_approx(world.civics.garbage_pile, 59.6), "Only the space left can take rubbish and the surplus piles up")

	var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	assert_fn.call(loaded.services.landfill_fraction(loaded.services.active_landfills()[0]) == 1.0,
		"Landfill fills survive save and load")
	var fee: int = int(loaded.services.get_def("landfill")["full_clearance_cost"])
	loaded.funds = fee - 1
	assert_fn.call(not loaded.command_bus.bulldoze(Rect2i(first, Vector2i(4, 4))) and loaded.services.active_landfills().size() == 2,
		"Unable to afford full clearance, the landfill stays")
	loaded.funds = fee + 100
	assert_fn.call(loaded.command_bus.bulldoze(Rect2i(first, Vector2i(4, 4))) and loaded.funds == 100
		and loaded.services.active_landfills().size() == 1, "Bulldozing a full landfill charges once")

	world.options.resources_run_out = false
	world.civics.step_environment(world)
	assert_fn.call(world.civics.garbage_pile < 59.6 and float(sites[0]["landfill_fill"]) == cap,
		"Turning running out off makes capacity available without changing stored amounts")
	world.options.resources_run_out = true
	assert_fn.call(world.command_bus.place_service(Vector2i(30, 10), "recycling_center"), "A recycling centre can be built")
	world.civics.step_environment(world)
	assert_fn.call(world.civics.garbage_pile == 0.0 and float(sites[0]["landfill_fill"]) < cap
		and float(sites[1]["landfill_fill"]) < cap, "Spare recycling removes the backlog and slowly empties the landfills")
