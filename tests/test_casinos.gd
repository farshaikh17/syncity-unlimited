class_name TestCasinos
extends RefCounted
## Tests for V3-706 casinos: the service definitions, the population unlock, the city option,
## the crime effect and the neighbourhoods effect.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	var svc: ServicesSystem = world.services

	# services.json defines a 3x3 casino and a 5x5 casino resort.
	assert_fn.call(svc.has_def("casino"), "Casinos: services.json defines a casino")
	assert_fn.call(svc.has_def("casino_resort"), "Casinos: services.json defines a casino resort")
	var c: Dictionary = svc.get_def("casino")
	var r: Dictionary = svc.get_def("casino_resort")
	assert_fn.call(int((c.get("size", [0, 0]) as Array)[0]) == 3 and int((c.get("size", [0, 0]) as Array)[1]) == 3, "Casinos: a casino is 3 by 3 tiles")
	assert_fn.call(int((r.get("size", [0, 0]) as Array)[0]) == 5 and int((r.get("size", [0, 0]) as Array)[1]) == 5, "Casinos: a casino resort is 5 by 5 tiles")

	# Casinos unlock with population, listed with tourism buildings.
	assert_fn.call(not world.milestones.is_unlocked("casino"), "Casinos: locked below 1,200 people")
	world.milestones.evaluate(1500)
	assert_fn.call(world.milestones.is_unlocked("casino"), "Casinos: unlocked at 1,200 people")
	assert_fn.call(not world.milestones.is_unlocked("casino_resort"), "Casinos: the resort is locked below 3,000 people")
	world.milestones.evaluate(3500)
	assert_fn.call(world.milestones.is_unlocked("casino_resort"), "Casinos: the resort unlocks at 3,000 people")

	# The city option is on by default and can be switched off.
	assert_fn.call(world.options.casinos == true, "Casinos: the option is on by default")
	world.options.casinos = false
	assert_fn.call(world.options.casinos == false, "Casinos: the option can be switched off")
	world.options.casinos = true

	# Placement is refused with a plain message when casinos are off.
	world.options.casinos = false
	var ok: bool = world.command_bus.place_service(Vector2i(20, 20), "casino")
	assert_fn.call(ok == false, "Casinos: placement is refused when the option is off")
	assert_fn.call(world.last_action_error == "Casinos are switched off in City Options", "Casinos: the refusal message is plain")
	world.options.casinos = true

	# A casino raises crime nearby unless the police cover it.
	world.services.service_buildings[1] = {"def_id": "casino", "origin": Vector2i(10, 10), "size": Vector2i(3, 3)}
	CrimeSystem.step_month(world)
	var near: float = world.crime_layer.get_value(10, 10)
	var far: float = world.crime_layer.get_value(30, 30)
	assert_fn.call(near > far, "Casinos: crime is higher beside a casino")
	# Full police coverage takes the casino crime away.
	world.coverage_police_layer.set_value(10, 10, 255.0)
	CrimeSystem.step_month(world)
	var covered: float = world.crime_layer.get_value(10, 10)
	assert_fn.call(covered <= far, "Casinos: police coverage takes the casino crime away")

	# Homes near a casino are less happy.
	assert_fn.call(Neighbourhoods._near_casino(world, Vector2i(10, 10)), "Casinos: a tile beside the casino is near it")
	assert_fn.call(not Neighbourhoods._near_casino(world, Vector2i(30, 30)), "Casinos: a far tile is not near it")

	# A help topic exists.
	var topics: Array[Dictionary] = HelpTopics.search("casino")
	assert_fn.call(topics.size() > 0, "Casinos: a help topic exists")
