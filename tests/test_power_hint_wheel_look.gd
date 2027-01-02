class_name TestPowerHintWheelLook
extends RefCounted
## With the wheel look's top line, zoned land with no power still gets its plain hint (it used to be hidden).


static func run(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(9, 48, 48)
	world.terrain.heights.fill(2.0)
	world.funds = 100000
	var top_bar: TopBar = TopBar.new()
	top_bar.setup(world)
	top_bar.set_wheel_line(func() -> Array: return [], func() -> int: return 0, {})
	world.command_bus.place_road(Vector2i(4, 10), Vector2i(20, 10), "street")
	world.command_bus.zone_area(Rect2i(5, 11, 4, 2), Zones.Type.RESIDENTIAL_LOW)
	top_bar.refresh()
	var text: String = top_bar.get_power_warning_text()
	check.call(text.contains("power") or text.contains("No power"), "Hint: zoned land without power says so under the wheel top line ('%s')" % text)
	top_bar.free()
