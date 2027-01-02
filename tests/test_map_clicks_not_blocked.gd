class_name TestMapClicksNotBlocked
extends RefCounted
## The top line must not put a click-catching cover over the whole map while its menu is closed.


static func run(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(3, 32, 32)
	var top_bar: TopBar = TopBar.new()
	top_bar.setup(world)
	top_bar.set_wheel_line(func() -> Array: return [], func() -> int: return 0, {})
	var line: WheelTopLine = top_bar.wheel_line()
	check.call(line != null, "Map clicks: the wheel top line exists")
	if line == null:
		top_bar.free()
		return
	var blockers: int = 0
	for c: Node in line.find_children("*", "Control", true, false):
		var ctl: Control = c as Control
		if ctl.visible and ctl.mouse_filter == Control.MOUSE_FILTER_STOP and ctl.size.x == 0.0 and ctl.get_child_count() == 0 and ctl.anchor_right == 1.0 and ctl.anchor_bottom == 1.0:
			blockers += 1
	check.call(blockers == 0, "Map clicks: no full-screen click catcher is showing while the menu is closed (%d found)" % blockers)
	top_bar.free()
