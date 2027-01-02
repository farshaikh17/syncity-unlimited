class_name TestTopLineMenuEntries
extends RefCounted
## Every entry of the top line's Menu drop-down does what its label says.


static func run(check: Callable) -> void:
	run_signal(check)
	var world: SimWorld = SimWorld.new(3, 32, 32)
	var top_bar: TopBar = TopBar.new()
	top_bar.setup(world)
	top_bar.set_wheel_line(func() -> Array: return [], func() -> int: return 0, {})
	var line: WheelTopLine = top_bar.wheel_line()
	var counts: Dictionary = {}
	top_bar.menu_requested.connect(func() -> void: counts["menu"] = int(counts.get("menu", 0)) + 1)
	top_bar.settings_requested.connect(func() -> void: counts["settings"] = int(counts.get("settings", 0)) + 1)
	top_bar.region_requested.connect(func() -> void: counts["region"] = int(counts.get("region", 0)) + 1)
	top_bar.budget_toggled.connect(func() -> void: counts["hall"] = int(counts.get("hall", 0)) + 1)
	var wanted: Dictionary = {"Save, load & more": "menu", "Settings": "settings", "Region map": "region", "City Hall": "hall"}
	for label: String in wanted:
		line._open_menu()
		var found: bool = false
		for b_v: Node in line.find_children("*", "Button", true, false):
			var b: Button = b_v as Button
			if str(b.get_meta("label", "")) == label:
				found = true
				b.pressed.emit()
				break
		check.call(found, "Menu entry '%s' exists" % label)
		check.call(int(counts.get(wanted[label], 0)) == 1, "Menu entry '%s' does its job once" % label)
		check.call(not line.menu_open(), "Menu entry '%s' closes the drop-down" % label)
	top_bar.free()


static func run_signal(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(3, 32, 32)
	var top_bar: TopBar = TopBar.new()
	top_bar.setup(world)
	top_bar.set_wheel_line(func() -> Array: return [], func() -> int: return 0, {})
	var line: WheelTopLine = top_bar.wheel_line()
	var n: Array = [0]
	line.menu_changed.connect(func() -> void: n[0] += 1)
	line._open_menu()
	check.call(n[0] == 1 and line.menu_open(), "Menu drop-down announces that it opened (so the Guide can step aside)")
	line.close_menu()
	check.call(n[0] == 2 and not line.menu_open(), "Menu drop-down announces that it closed")
	top_bar.free()
