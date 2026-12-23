class_name TestGridLayer
extends RefCounted
## Unit tests for GridLayer get, set, fill, bounds, and blur behavior.


static func run(assert_fn: Callable) -> void:
	_test_get_set_float_and_byte(assert_fn)
	_test_blur_uniform_and_impulse(assert_fn)
	_test_fast_passes(assert_fn)


static func _test_get_set_float_and_byte(assert_fn: Callable) -> void:
	var flt: GridLayer = GridLayer.new(8, 8, GridLayer.DataType.FLOAT, 2.5)
	assert_fn.call(is_equal_approx(flt.get_value(0, 0), 2.5), "GridLayer float initializes default value")
	flt.set_value(3, 4, 42.25)
	assert_fn.call(is_equal_approx(flt.get_value(3, 4), 42.25), "GridLayer float get/set round-trips")
	assert_fn.call(not flt.in_bounds(-1, 0) and not flt.in_bounds(8, 0), "GridLayer bounds check rejects outside")

	var byt: GridLayer = GridLayer.new(4, 4, GridLayer.DataType.BYTE, 0.0)
	byt.set_value(1, 2, 300.0)
	assert_fn.call(is_equal_approx(byt.get_value(1, 2), 255.0), "GridLayer byte clamps high values to 255")
	byt.set_value(0, 0, -10.0)
	assert_fn.call(is_equal_approx(byt.get_value(0, 0), 0.0), "GridLayer byte clamps negative values to 0")


static func _test_blur_uniform_and_impulse(assert_fn: Callable) -> void:
	var uniform: GridLayer = GridLayer.new(6, 6, GridLayer.DataType.FLOAT, 50.0)
	uniform.blur(2)
	assert_fn.call(is_equal_approx(uniform.get_value(0, 0), 50.0), "GridLayer blur preserves uniform corner")
	assert_fn.call(is_equal_approx(uniform.get_value(3, 3), 50.0), "GridLayer blur preserves uniform interior")

	var impulse: GridLayer = GridLayer.new(7, 7, GridLayer.DataType.FLOAT, 0.0)
	impulse.set_value(3, 3, 90.0)
	impulse.blur(1)
	assert_fn.call(is_equal_approx(impulse.get_value(3, 3), 10.0), "GridLayer blur spreads center 3x3 average")
	assert_fn.call(is_equal_approx(impulse.get_value(2, 3), 10.0), "GridLayer blur spreads to cardinal neighbor")
	assert_fn.call(is_equal_approx(impulse.get_value(4, 4), 10.0), "GridLayer blur spreads to diagonal neighbor")
	assert_fn.call(is_equal_approx(impulse.get_value(0, 0), 0.0), "GridLayer blur leaves distant cell untouched")


## The quick ways through flat country must give exactly the numbers of the plain formulas.
static func _test_fast_passes(assert_fn: Callable) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var coarse: GridLayer = GridLayer.new(6, 5, GridLayer.DataType.FLOAT, 30.0)
	for y: int in range(5):
		for x: int in range(3):
			coarse.set_value(x, y, rng.randf() * 200.0)
	var fine: GridLayer = GridLayer.new(23, 19, GridLayer.DataType.FLOAT, 0.0)
	fine.copy_from_coarse(coarse, 4)
	var same: bool = true
	for y: int in range(19):
		for x: int in range(23):
			var fx: float = (float(x) + 0.5) / 4.0 - 0.5
			var fy: float = (float(y) + 0.5) / 4.0 - 0.5
			var x0: int = clampi(floori(fx), 0, 5)
			var y0: int = clampi(floori(fy), 0, 4)
			var x1: int = mini(x0 + 1, 5)
			var y1: int = mini(y0 + 1, 4)
			var tx: float = clampf(fx - float(x0), 0.0, 1.0)
			var want: float = lerpf(lerpf(coarse.get_value(x0, y0), coarse.get_value(x1, y0), tx), lerpf(coarse.get_value(x0, y1), coarse.get_value(x1, y1), tx), clampf(fy - float(y0), 0.0, 1.0))
			var stored: PackedFloat32Array = PackedFloat32Array([want])
			same = same and fine.get_value(x, y) == stored[0]
	assert_fn.call(same, "Spreading a coarse map gives the same numbers as blending tile by tile")

	var blurred: PackedFloat32Array = fine.raw_floats().duplicate()
	for y: int in range(19):
		for x: int in range(23):
			blurred[y * 23 + x] = clampf((fine.get_value(x, y) * 0.6 + fine._sample_box_3x3(x, y) * 0.4) * 0.9, 0.0, 255.0)
	fine.blend_diffuse(0.4, 0.1)
	assert_fn.call(fine.raw_floats() == blurred, "Diffusing gives the same numbers with the short cut for inner tiles")
