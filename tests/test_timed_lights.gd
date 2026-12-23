class_name TestTimedLights
extends RefCounted
## The "Coordinated Traffic Lights" city rule: junctions with lights pass more cars, others do not.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(5, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 1000000
	world.milestones.enforce_unlocks = false
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(30, 10), "road")
	world.command_bus.place_road(Vector2i(16, 4), Vector2i(16, 20), "road")
	world.command_bus.place_road(Vector2i(4, 30), Vector2i(30, 30), "street")
	world.command_bus.place_road(Vector2i(16, 24), Vector2i(16, 40), "street")
	var rg: RoadGraph = world.road_graph
	var lit: Vector2i = Vector2i(16, 10)
	var signs: Vector2i = Vector2i(16, 30)
	var volumes: Dictionary = {lit: 4000.0, signs: 1000.0}
	var lit_before: Dictionary = rg.junction_info(lit, volumes)
	var signs_before: float = float(rg.junction_info(signs, volumes)["limit"])
	assert_fn.call(world.command_bus.set_policy("coordinated_lights", true), "The rule can be switched on")
	var lit_after: Dictionary = rg.junction_info(lit, volumes)
	assert_fn.call(float(lit_after["limit"]) > float(lit_before["limit"]) * 1.3 and float(lit_after["delay_min"]) < float(lit_before["delay_min"]), "A junction with lights passes more cars and waits less")
	assert_fn.call(is_equal_approx(float(rg.junction_info(signs, volumes)["limit"]), signs_before), "Stop signs are not changed")
	assert_fn.call(TrafficPanel.lights_offer(world, 3) == -1, "Nothing more is offered once it is on")
	var loaded: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	assert_fn.call(is_equal_approx(float(loaded.road_graph.junction_info(lit, volumes)["limit"]), float(lit_after["limit"])), "A loaded city keeps its timed lights")
	world.command_bus.set_policy("coordinated_lights", false)
	assert_fn.call(is_equal_approx(float(rg.junction_info(lit, volumes)["limit"]), float(lit_before["limit"])), "Switching it off puts the junction back")
