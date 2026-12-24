class_name TestSanctuaries
extends RefCounted
## Tests for sim/sanctuaries.gd (V3-710): sanctuary painting, build restrictions, and land value.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)

	# Sanctuary system exists and can read tuning.
	assert_fn.call(world.sanctuary is SanctuarySystem, "Sanctuaries: sanctuary system exists")
	assert_fn.call(world.sanctuary.cost_per_tile > 0, "Sanctuaries: cost per tile is positive")

	# Initially nothing is a sanctuary.
	assert_fn.call(not world.sanctuary.is_sanctuary(world.sanctuary_layer, 10, 10), "Sanctuaries: nothing is a sanctuary at start")

	# Paint a 3x3 sanctuary.
	var rect: Rect2i = Rect2i(8, 8, 3, 3)
	var cost: int = world.sanctuary.paint(world.sanctuary_layer, world.width, world.height, rect, true)
	assert_fn.call(cost == 9, "Sanctuaries: painting 3x3 costs 9 tiles (%d)" % [cost])
	assert_fn.call(world.sanctuary.is_sanctuary(world.sanctuary_layer, 8, 8), "Sanctuaries: painted tile is a sanctuary")
	assert_fn.call(world.sanctuary.is_sanctuary(world.sanctuary_layer, 10, 10), "Sanctuaries: far corner of painted area is a sanctuary")
	assert_fn.call(not world.sanctuary.is_sanctuary(world.sanctuary_layer, 7, 7), "Sanctuaries: tile outside painted area is not a sanctuary")

	# Build restrictions inside sanctuary.
	assert_fn.call(world.sanctuary.can_build(world.sanctuary_layer, "footpath", Vector2i(10, 10)), "Sanctuaries: footpath allowed in sanctuary")
	assert_fn.call(world.sanctuary.can_build(world.sanctuary_layer, "ranger_station", Vector2i(10, 10)), "Sanctuaries: ranger station allowed in sanctuary")
	assert_fn.call(not world.sanctuary.can_build(world.sanctuary_layer, "coal_plant", Vector2i(10, 10)), "Sanctuaries: coal plant not allowed in sanctuary")
	assert_fn.call(not world.sanctuary.can_build(world.sanctuary_layer, "police_station", Vector2i(10, 10)), "Sanctuaries: police station not allowed in sanctuary")

	# Build restrictions outside sanctuary.
	assert_fn.call(world.sanctuary.can_build(world.sanctuary_layer, "coal_plant", Vector2i(20, 20)), "Sanctuaries: coal plant allowed outside sanctuary")

	# Unpaint the sanctuary.
	var refund: int = world.sanctuary.paint(world.sanctuary_layer, world.width, world.height, rect, false)
	assert_fn.call(refund == -9, "Sanctuaries: unpainting 3x3 returns -9 tiles (%d)" % [refund])
	assert_fn.call(not world.sanctuary.is_sanctuary(world.sanctuary_layer, 10, 10), "Sanctuaries: unpainted tile is no longer a sanctuary")
	assert_fn.call(world.sanctuary.can_build(world.sanctuary_layer, "coal_plant", Vector2i(10, 10)), "Sanctuaries: coal plant allowed after unpainting")

	# Painting outside map bounds does nothing.
	var out_of_bounds: Rect2i = Rect2i(-10, -10, 5, 5)
	var zero: int = world.sanctuary.paint(world.sanctuary_layer, world.width, world.height, out_of_bounds, true)
	assert_fn.call(zero == 0, "Sanctuaries: painting out of bounds returns 0 (%d)" % [zero])
