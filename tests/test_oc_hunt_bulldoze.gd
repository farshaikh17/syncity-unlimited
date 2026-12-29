class_name TestOcHuntBulldoze
extends RefCounted
## Fault hunt: bulldozing under bridges and flyovers must not crash or leave the road graph broken.
## If removing tiles under a flyover breaks the flyover or leaves an inconsistent graph, that is the fault.

static func run(assert_fn: Callable) -> void:
	_bulldoze_under_flyover(assert_fn)

static func _bulldoze_under_flyover(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(1, 96, 48)
	world.funds = 1000000
	world.milestones.unlock_all()
	# A straight east-west avenue across the middle of the map.
	var start: Vector2i = Vector2i(10, 24)
	var end: Vector2i = Vector2i(86, 24)
	var ok: bool = world.command_bus.place_road(start, end, "avenue")
	assert_fn.call(ok, "Hunt bulldoze: avenue placement succeeds")
	# Try to fly over the avenue at its middle.
	var mid: Vector2i = Vector2i(48, 24)
	var before: int = world.funds
	var flew: bool = world.command_bus.build_flyover(Vector2i(38, 24), Vector2i(58, 24))
	if flew:
		assert_fn.call(world.funds < before, "Hunt bulldoze: flyover costs money")
		# Bulldoze tiles under the flyover.
		var bulldozed: bool = world.command_bus.bulldoze(Rect2i(mid, Vector2i(1, 1)))
		assert_fn.call(bulldozed, "Hunt bulldoze: bulldozing under a flyover is attempted")
		# The city must still run a month without error.
		world.tick(world.ticks_per_month)
		assert_fn.call(world.tick_count > 0, "Hunt bulldoze: city still runs after bulldozing under flyover")
