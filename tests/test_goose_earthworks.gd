class_name TestGooseEarthworks
extends RefCounted
## Tests for sim/earthworks.gd: plan, apply.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)

	# plan: empty line returns nothing
	var empty: Dictionary = Earthworks.plan(world, [])
	assert_fn.call(empty["heights"].size() == 0, "Earthworks: plan empty line returns no heights")
	assert_fn.call(empty["cost"] == 0, "Earthworks: plan empty line returns zero cost")

	# plan: single tile returns nothing (no slope to check)
	var single: Dictionary = Earthworks.plan(world, [Vector2i(5, 5)])
	assert_fn.call(single["heights"].size() == 0, "Earthworks: plan single tile returns no heights")

	# plan: out of bounds tile returns nothing
	var oob: Dictionary = Earthworks.plan(world, [Vector2i(-1, 0), Vector2i(0, 0)])
	assert_fn.call(oob["heights"].size() == 0, "Earthworks: plan out of bounds returns no heights")

	# plan: cost is always non-negative
	var p: Dictionary = Earthworks.plan(world, [Vector2i(5, 5), Vector2i(6, 5)])
	assert_fn.call(p["cost"] >= 0, "Earthworks: plan cost is non-negative")

	# apply: empty heights returns empty dict
	var before_empty: Dictionary = Earthworks.apply(world, {})
	assert_fn.call(before_empty.size() == 0, "Earthworks: apply empty returns empty dict")

	# apply: with plan heights returns a Dictionary of old heights
	var before: Dictionary = Earthworks.apply(world, p["heights"])
	assert_fn.call(before is Dictionary, "Earthworks: apply returns a Dictionary")

