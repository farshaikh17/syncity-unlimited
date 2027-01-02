class_name TestMilestones
extends RefCounted
## Unit tests for data-driven population milestones and command unlock gating.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.terrain.heights.fill(2.0)
	world.command_bus.place_road(Vector2i(2, 5), Vector2i(10, 5), "street")

	# No levels and no unlocking (31 Dec 2026): everything is open at pop 0. The milestones only name the city's size.
	assert_fn.call(world.command_bus.place_road(Vector2i(2, 6), Vector2i(5, 6), "avenue"), "Avenue is open at pop 0")
	assert_fn.call(world.command_bus.zone_area(Rect2i(2, 8, 2, 2), Zones.Type.RESIDENTIAL_HIGH), "High density zone is open at pop 0")
	assert_fn.call(world.command_bus.place_service(Vector2i(2, 2), "police_station"), "Police station is open at pop 0")
	assert_fn.call(world.milestones.is_unlocked("police_station") and world.milestones.is_unlocked("avenue"), "Nothing waits for people")

	var unlocked_m: Array[String] = []
	world.milestones.milestone_unlocked.connect(func(mid: String, _name: String) -> void: unlocked_m.append(mid))
	world.milestones.evaluate(150)
	assert_fn.call(unlocked_m.has("village") and world.milestones.is_unlocked("police_station"), "Pop 150 unlocks village milestone and police_station")
	assert_fn.call(world.command_bus.place_service(Vector2i(8, 3), "police_station"), "Police station can still be built after the village milestone")

	world.milestones.evaluate(400)
	assert_fn.call(world.milestones.is_unlocked("avenue") and world.milestones.is_zone_unlocked(Zones.Type.RESIDENTIAL_HIGH), "Pop 400 unlocks avenue and high density zones")
