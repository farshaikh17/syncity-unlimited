class_name TestSkyTrain
extends RefCounted
## The sky train: faster than everything else, high above the streets, and only there when futuristic things are allowed.


static func run(assert_fn: Callable) -> void:
	_test_fast(assert_fn)
	_test_lock(assert_fn)
	_test_road_and_save(assert_fn)
	_test_clearance(assert_fn)
	_test_picture(assert_fn)


static func _world() -> SimWorld:
	var world: SimWorld = SimWorld.new(5, 160, 64)
	world.terrain.heights.fill(2.0)
	world.milestones.enforce_unlocks = false
	world.options.future = "now"
	world.funds = 100000000
	world.command_bus.place_road(Vector2i(5, 20), Vector2i(150, 20), "avenue")
	return world


static func _minutes(world: SimWorld, mode: String, y: int) -> float:
	var stops: Array = [Vector2i(10, y), Vector2i(45, y), Vector2i(80, y), Vector2i(115, y), Vector2i(145, y)]
	if not world.command_bus.build_transit_line(mode, stops, 6):
		return INF
	return float((world.transit.lines[world.transit.lines.keys().max()]["cum"] as Array).back())


static func _test_fast(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	var sky: float = _minutes(world, "skytrain", 20)
	var rest: Dictionary = {"metro": _minutes(world, "metro", 20), "train": _minutes(world, "train", 24), "tram": _minutes(world, "tram", 20)}
	assert_fn.call(sky < float(rest["metro"]) * 0.55 and sky < float(rest["train"]) * 0.6 and sky < float(rest["tram"]) * 0.5, "The sky train takes about half the time of any other line (%.1f min, %s)" % [sky, str(rest)])


static func _test_lock(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	world.milestones.enforce_unlocks = true
	world.options.future = "later"
	assert_fn.call(_minutes(world, "skytrain", 20) == INF, "It stays locked in a small town")
	world.milestones.evaluate(8000)
	assert_fn.call(_minutes(world, "skytrain", 20) < INF, "It opens at 8,000 people")
	world.options.future = "never"
	assert_fn.call(_minutes(world, "skytrain", 20) == INF, "With futuristic things switched off it cannot be built")


static func _test_road_and_save(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	assert_fn.call(not world.command_bus.build_transit_line("skytrain", [Vector2i(10, 30), Vector2i(45, 20)], 2), "Stations go over a road")
	_minutes(world, "skytrain", 20)
	var back: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(world))
	assert_fn.call(back.transit.lines.size() == 1 and str((back.transit.lines.values()[0] as Dictionary)["mode"]) == "skytrain", "The line is saved with the city")
	world.command_bus.bulldoze(Rect2i(60, 20, 1, 1))
	assert_fn.call(bool((world.transit.lines.values()[0] as Dictionary)["broken"]), "Without its road the line stops, like a tram")


static func _test_clearance(assert_fn: Callable) -> void:
	var ground: PackedFloat32Array = PackedFloat32Array()
	for i: int in range(60):
		ground.append(9.0 if i > 25 and i < 32 else 2.0)
	var rail: PackedFloat32Array = SkyTrain.rail_heights(ground)
	var clear: float = INF
	var steepest: float = 0.0
	for i: int in range(60):
		clear = minf(clear, rail[i] - ground[i])
		if i > 0:
			steepest = maxf(steepest, absf(rail[i] - rail[i - 1]))
	assert_fn.call(clear >= SkyTrain.HEIGHT_M - 0.01 and steepest <= 1.01, "The rail keeps its height over a bridge and climbs gently (%.1f, %.2f)" % [clear, steepest])


static func _test_picture(assert_fn: Callable) -> void:
	var world: SimWorld = _world()
	_minutes(world, "skytrain", 20)
	var view: TransitView = TransitView.new()
	view.setup(world)
	assert_fn.call(view._stops_mi.mesh != null and view._vehicle_nodes.size() == 6, "The rail, the stations and every train are drawn")
	view._time = 7.0
	view._move_vehicles()
	assert_fn.call((view._vehicle_nodes[1]["node"] as Node3D).position.y > 10.0, "The trains run high above the street")
	view.free()
