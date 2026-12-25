class_name TestGooseFootTraffic extends RefCounted
## Tests for sim/foot_traffic.gd: TO_PLACES, TO_STOPS, MAX_TILES, of, compute, _walkable.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)

	# 1. TO_PLACES is 0.25.
	assert_fn.call(FootTraffic.TO_PLACES == 0.25, "Foot Traffic: TO_PLACES is 0.25")

	# 2. TO_STOPS is 0.2.
	assert_fn.call(FootTraffic.TO_STOPS == 0.2, "Foot Traffic: TO_STOPS is 0.2")

	# 3. MAX_TILES is 30.
	assert_fn.call(FootTraffic.MAX_TILES == 30, "Foot Traffic: MAX_TILES is 30")

	# 4. of() returns a Dictionary on a fresh city.
	var flow: Dictionary = FootTraffic.of(world)
	assert_fn.call(flow is Dictionary, "Foot Traffic: of() returns a Dictionary")

	# 5. _walkable() is false for a tile with no road.
	assert_fn.call(FootTraffic._walkable(world.road_graph, Vector2i(5, 5)) == false, "Foot Traffic: _walkable() is false with no road")

	# 6. compute() returns a Dictionary.
	var computed: Dictionary = FootTraffic.compute(world)
	assert_fn.call(computed is Dictionary, "Foot Traffic: compute() returns a Dictionary")

	# 7. of() caches: same result on second call.
	var flow2: Dictionary = FootTraffic.of(world)
	assert_fn.call(flow2 == flow, "Foot Traffic: of() caches the result")

	# 8. of() returns empty flow when there are no homes or places.
	assert_fn.call(flow.size() == 0, "Foot Traffic: fresh city has no foot traffic flow")
