class_name TestOcHuntBulldozeFlyover
extends RefCounted
## Fault hunt: bulldozing under bridges and flyovers.
## Bulldozing the road under an existing flyover must not crash or leave the
## simulation in an inconsistent state.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(9, 96, 96)
	world.terrain.heights.fill(2.0)
	world.funds = 500000
	world.milestones.unlock_all()
	var mid: int = 48
	world.command_bus.place_road(Vector2i(mid - 20, mid), Vector2i(mid + 20, mid), "road")

	# Build a flyover over a stretch of the road.
	assert_fn.call(world.command_bus.build_flyover(Vector2i(mid - 8, mid), Vector2i(mid, mid)), "HuntBulldozeFlyover: flyover built over road")

	# Bulldoze the road tiles under and around the flyover.
	assert_fn.call(world.command_bus.bulldoze(Rect2i(mid - 8, mid - 1, 9, 3)), "HuntBulldozeFlyover: bulldoze under flyover without crashing")

	# The simulation must still produce a consistent state hash.
	var h1: String = world.state_hash()
	world.tick(30)
	var h2: String = world.state_hash()
	assert_fn.call(h1 != "" and h2 != "", "HuntBulldozeFlyover: state hash computable before and after bulldoze")
