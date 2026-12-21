class_name TestGridLayer
extends RefCounted
## Unit tests for GridLayer get, set, fill, bounds, and blur behavior.


static func run(assert_fn: Callable) -> void:
	_test_get_set_float_and_byte(assert_fn)
	_test_blur_uniform_and_impulse(assert_fn)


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
