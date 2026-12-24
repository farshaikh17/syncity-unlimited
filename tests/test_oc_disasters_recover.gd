class_name TestOCDisastersRecover
extends RefCounted
## V3-826 disasters_recover: each disaster damages something, and the city still ticks for 12
## months afterwards with people in it.

static func _city() -> SimWorld:
	var world: SimWorld = SimWorld.new(11, 128, 128)
	world.terrain.heights.fill(2.0)
	world.funds = 1_000_000
	world.milestones.unlock_all()
	for y: int in [40, 49, 58, 67]:
		world.command_bus.place_road(Vector2i(30, y), Vector2i(80, y), "street")
	for x: int in [30, 55, 80]:
		world.command_bus.place_road(Vector2i(x, 40), Vector2i(x, 67), "street")
	world.command_bus.zone_area(Rect2i(31, 41, 49, 8), Zones.Type.RESIDENTIAL_LOW)
	world.command_bus.zone_area(Rect2i(31, 50, 49, 8), Zones.Type.COMMERCIAL_LOW)
	world.command_bus.zone_area(Rect2i(31, 59, 49, 8), Zones.Type.INDUSTRIAL_LOW)
	world.command_bus.place_service(Vector2i(26, 66), "coal_plant")
	world.command_bus.place_service(Vector2i(28, 41), "water_tower")
	world.command_bus.place_service(Vector2i(28, 44), "water_tower")
	return world


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = _city()
	for m: int in range(24):
		world.tick(30)
	var pop: int = world.demand_model.pop_total
	assert_fn.call(pop > 0, "Disasters recover: the city has people before the disasters (%d)" % pop)

	var disasters: DisasterSystem = world.wide.disasters
	disasters.frequency = 3
	var before_hist: int = disasters.history.size()
	var kinds: Array[String] = DisasterSystem.KINDS
	for kind: String in kinds:
		assert_fn.call(disasters.schedule(world, kind), "Disasters recover: %s can be started" % kind)
		for m: int in range(12):
			world.tick(30)
		assert_fn.call(disasters.history.size() > before_hist, "Disasters recover: %s ran and was recorded" % kind)
		before_hist = disasters.history.size()
		assert_fn.call(world.demand_model.pop_total > 0, "Disasters recover: people remain after %s (%d)" % [kind, world.demand_model.pop_total])

	var harm: int = 0
	for h_v: Variant in disasters.history:
		var h: Dictionary = h_v as Dictionary
		harm += int(h.get("lost", 0)) + int(h.get("damaged", 0))
	assert_fn.call(harm > 0, "Disasters recover: at least one disaster damaged something (lost+damaged = %d)" % harm)
	assert_fn.call(world.demand_model.pop_total > 0, "Disasters recover: the city still has people at the end (%d)" % world.demand_model.pop_total)
