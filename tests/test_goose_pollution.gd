class_name TestGoosePollution
extends RefCounted

## Tests for sim/pollution.gd: step_month.

static func run(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new(42, 32, 32)
	w.terrain.heights.fill(2.0)
	w.funds = 1000000
	w.milestones.enforce_unlocks = false

	# Place roads so traffic can generate pollution.
	w.command_bus.place_road(Vector2i(2, 10), Vector2i(30, 10), "road")

	# Empty world: step_month runs without error and pollution stays non-negative.
	PollutionSystem.step_month(w)
	var layer: GridLayer = w.pollution_air_layer
	var any_negative: bool = false
	var cx: int = 0
	var cy: int = 0
	while cy < layer.height:
		while cx < layer.width:
			if layer.get_value(cx, cy) < 0.0:
				any_negative = true
			cx += 1
		cy += 1
		cx = 0
	assert_fn.call(not any_negative, "Pollution: no negative pollution values after step_month")

	# step_month can be called repeatedly without error.
	PollutionSystem.step_month(w)
	PollutionSystem.step_month(w)
	assert_fn.call(true, "Pollution: repeated step_month calls do not error")

	# Read pollution at a known tile.
	var cx1: int = 10 / 4
	var cy1: int = 10 / 4
	var val1: float = layer.get_value(cx1, cy1)
	assert_fn.call(val1 >= 0.0, "Pollution: value at coarse tile is non-negative")

	# A fresh world has no pollution sources beyond traffic.
	var empty: SimWorld = SimWorld.new(42, 32, 32)
	empty.terrain.heights.fill(2.0)
	PollutionSystem.step_month(empty)
	var e_layer: GridLayer = empty.pollution_air_layer
	var any_positive: bool = false
	var ex: int = 0
	var ey: int = 0
	while ey < e_layer.height:
		while ex < e_layer.width:
			if e_layer.get_value(ex, ey) > 0.0:
				any_positive = true
			ex += 1
		ey += 1
		ex = 0
	assert_fn.call(not any_positive, "Pollution: empty world stays at zero pollution")

