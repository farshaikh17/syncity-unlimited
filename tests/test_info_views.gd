class_name TestInfoViews
extends RefCounted
## Unit tests for InfoViewOverlay heatmap color mapping and texture refresh across all view modes.


static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	world.utilities.power_layer.set_value(2, 2, 1.0)
	world.utilities.water_layer.set_value(2, 2, 1.0)
	world.pollution_air_layer.set_value(4, 4, 150.0)
	world.land_value_layer.set_value(6, 6, 220.0)
	world.coverage_police_layer.set_value(8, 8, 250.0)

	var overlay: InfoViewOverlay = InfoViewOverlay.new()
	overlay.setup(world)

	overlay.set_mode(InfoViewOverlay.ViewMode.POWER)
	assert_fn.call(overlay.get_pixel_color(2, 2).g > overlay.get_pixel_color(10, 10).g, "Power heatmap colors powered green vs unpowered red")

	overlay.set_mode(InfoViewOverlay.ViewMode.WATER)
	assert_fn.call(overlay.get_pixel_color(2, 2).b > overlay.get_pixel_color(10, 10).b, "Water heatmap colors watered blue vs dry red")

	overlay.set_mode(InfoViewOverlay.ViewMode.POLLUTION)
	assert_fn.call(overlay.get_pixel_color(4, 4).r > overlay.get_pixel_color(10, 10).r, "Pollution heatmap highlights polluted tile")

	overlay.set_mode(InfoViewOverlay.ViewMode.LAND_VALUE)
	assert_fn.call(overlay.get_pixel_color(6, 6).g > overlay.get_pixel_color(10, 10).g, "Land value heatmap highlights high-value tile")

	overlay.set_mode(InfoViewOverlay.ViewMode.POLICE)
	assert_fn.call(overlay.get_pixel_color(8, 8).b > overlay.get_pixel_color(10, 10).b, "Police heatmap highlights covered tile")
	overlay.free()
