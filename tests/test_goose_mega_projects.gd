extends RefCounted


static func run(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(28, 48, 48)
	world.terrain.heights.fill(3.0)
	world.milestones.enforce_unlocks = false
	world.funds = 5000000
	var project: String = "glass_gardens"
	var bus: CommandBus = world.command_bus
	bus.place_road(Vector2i(4, 20), Vector2i(35, 20), "road")
	check.call(bus.place_service(Vector2i(14, 15), project), "The Glass Gardens site can be placed beside its road")
	var site: Dictionary = MegaProjects.site(world, project)
	var price: int = MegaProjects.price(world, project)
	check.call(price == 600000 and not MegaProjects.finished(world, project), "The first stage has its own quote and the site starts unfinished")
	world.funds = price - 1
	check.call(not bus.start_stage(project) and world.funds == price - 1 and int(site["months_left"]) == 0, "A stage one dollar over budget charges nothing and does not start")
	world.funds = price
	check.call(bus.start_stage(project) and world.funds == 0 and int(site["months_left"]) == 9, "The exact budget pays for nine months of construction")
	check.call(not bus.start_stage(project) and int(site["months_left"]) == 9, "Submitting the same stage again cannot restart it")
	MegaProjects.step_month(world)
	var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	var restored: Dictionary = MegaProjects.site(loaded, project)
	check.call(int(restored["months_left"]) == 8 and int(restored["stage"]) == 0, "A saved city resumes the paid stage with eight months left")
	for month: int in range(8):
		MegaProjects.step_month(loaded)
	check.call(int(restored["stage"]) == 1 and MegaProjects.price(loaded, project) == 900000, "Finishing construction advances the quote to the next stage")
	MegaProjects.step_month(loaded)
	check.call(int(restored["stage"]) == 1 and int(restored["months_left"]) == 0, "An unpaid stage does not progress with time")
	check.call(loaded.services.sum_bonus("attraction") == 0.0 and int(restored["upkeep"]) == 0, "A partially built site still provides no attraction and charges no upkeep")
