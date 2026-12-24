class_name TestGooseMovingOut
extends RefCounted
## Tests for sim/moving_out.gd: rating_pressure, patience, average_tax, low_tax_room.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	var cfg: Dictionary = world.tuning.get("moving_out", {})

	# patience(origin) is always between 0 and 1, deterministic for the same place.
	var p1: float = MovingOut.patience(Vector2i(0, 0))
	assert_fn.call(p1 >= 0.0 and p1 <= 1.0, "Moving out: patience is between 0 and 1")
	var p2: float = MovingOut.patience(Vector2i(0, 0))
	assert_fn.call(p1 == p2, "Moving out: patience is deterministic for the same origin")
	var p3: float = MovingOut.patience(Vector2i(1, 1))
	assert_fn.call(p3 >= 0.0 and p3 <= 1.0, "Moving out: patience is between 0 and 1 for another origin")

	# rating_pressure at or above rating_ok_from is 0.
	var ok: float = maxf(1.0, float(cfg.get("rating_ok_from", 30.0)))
	assert_fn.call(MovingOut.rating_pressure(ok, cfg) == 0.0, "Moving out: rating_pressure is 0 at ok rating")
	assert_fn.call(MovingOut.rating_pressure(ok + 10.0, cfg) == 0.0, "Moving out: rating_pressure is 0 above ok rating")

	# rating_pressure at rating 0 gives the max share.
	var at_zero: float = MovingOut.rating_pressure(0.0, cfg)
	var expected_zero: float = float(cfg.get("rating_share", 0.2))
	assert_fn.call(is_equal_approx(at_zero, expected_zero), "Moving out: rating_pressure(0) is the max share")

	# average_tax across tiers 1-3 for residential.
	var avg_res: float = MovingOut.average_tax(world, Zones.Category.RESIDENTIAL)
	assert_fn.call(avg_res >= 0.0, "Moving out: average_tax residential is non-negative")

	# average_tax across tiers 1-3 for commercial.
	var avg_com: float = MovingOut.average_tax(world, Zones.Category.COMMERCIAL)
	assert_fn.call(avg_com >= 0.0, "Moving out: average_tax commercial is non-negative")

	# low_tax_room is at least 1.0.
	var room: float = MovingOut.low_tax_room(world, Zones.Category.RESIDENTIAL)
	assert_fn.call(room >= 1.0, "Moving out: low_tax_room is at least 1.0")

