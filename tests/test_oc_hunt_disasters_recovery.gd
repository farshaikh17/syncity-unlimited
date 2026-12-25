class_name TestOcHuntDisastersRecovery
extends RefCounted
## Fault hunt: disasters and recovery.
## Disaster rubble and in-progress fires must age and clear over time so the
## city recovers instead of staying broken forever.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(6, 64, 64)
	world.terrain.heights.fill(2.0)
	world.funds = 100000
	world.milestones.unlock_all()

	# Disaster rubble in progress on a tile (5 days left).
	world.wide.disasters.rubble[Vector2i(10, 10)] = 5
	assert_fn.call(world.wide.disasters.rubble.has(Vector2i(10, 10)), "HuntDisastersRecovery: rubble present before recovery")

	# A fire in progress on building 7 (needs no building to exist for the hunt).
	world.fires.burning[7] = {"days": 1, "arrive": -1, "origin": Vector2i(5, 5), "size": Vector2i(1, 1), "height": 0.0}
	world.fires.fires_total = 1

	# Run a month so rubble and fire age.
	world.tick(30)

	# Rubble should have aged down / cleared.
	var rubble_left: int = int(world.wide.disasters.rubble.get(Vector2i(10, 10), 0))
	assert_fn.call(rubble_left < 5, "HuntDisastersRecovery: rubble aged down from 5 days to %d" % rubble_left)

	# Fire should still be tracked (or burned out) without crashing.
	assert_fn.call(world.fires.fires_total == 1, "HuntDisastersRecovery: fire total preserved")
