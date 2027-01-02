extends RefCounted
## Exercise the actual HUD in both approved viewport sizes and palettes.

static func run(check: Callable) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var window: Window = tree.root
	var old_size: Vector2i = window.size
	var old_scale: float = window.content_scale_factor
	var old_blend: float = UiTheme.dark_blend
	for resolution: Vector2i in [Vector2i(1366, 768), Vector2i(1920, 1080)]:
		window.size = resolution
		window.content_scale_factor = GameSettings.interface_content_scale(Vector2(resolution), 100)
		await tree.process_frame
		for dark: bool in [true, false]:
			UiTheme.set_dark_mode(dark)
			var world: SimWorld = SimWorld.new(42, 16, 16)
			var bar: TopBar = TopBar.new()
			window.add_child(bar)
			bar.setup(world)
			await tree.process_frame
			await tree.process_frame
			var bounds: Rect2 = window.get_visible_rect()
			var metrics: Dictionary = UiTheme.premium_metrics(Vector2(resolution))
			var context: String = "%s dark=%s" % [resolution, dark]
			check.call(window.size == resolution, "Actual HUD test viewport " + context)
			check.call(is_equal_approx(bar._header.size.y, float(metrics["top_height"])), "Premium top bar height " + context + " actual=" + str(bar._header.size.y))
			check.call(bounds.grow(1).encloses(bar._header.get_global_rect()), "Top bar fits window " + context)
			check.call(_children_fit(bar._header), "Top bar controls fit their panels " + context)
			check.call(_no_overlap(bar._header_cards), "Header panels do not overlap " + context)
			check.call(_no_overlap(bar._nav_buttons), "Navigation buttons do not overlap " + context)
			for button: Button in bar._nav_buttons:
				check.call(button.get_child(0) is VBoxContainer and button.focus_mode == Control.FOCUS_ALL, "Navigation uses accessible icon/label " + str(button.get_meta("label")) + " " + context)
			var ticker: NewsTicker = NewsTicker.new()
			window.add_child(ticker)
			ticker.setup(world, null)
			await tree.process_frame
			await tree.process_frame
			check.call(bounds.grow(1).encloses(ticker._strip.get_global_rect()), "Ticker fits window " + context)
			check.call(ticker._strip.get_global_rect().grow(1).encloses(ticker._clip.get_global_rect()), "Ticker viewport fits panel " + context)
			ticker.free()
			bar.free()
	window.size = old_size
	window.content_scale_factor = old_scale
	UiTheme.set_dark_blend(old_blend)


static func _children_fit(parent: Control) -> bool:
	for child: Node in parent.get_children():
		if child is Control and child.visible:
			var control: Control = child as Control
			if not parent.get_global_rect().grow(2).encloses(control.get_global_rect()):
				print("Out of panel: ", child.name, " ", control.get_global_rect(), " in ", parent.get_global_rect())
				return false
			if not _children_fit(control):
				return false
	return true


static func _no_overlap(controls: Array) -> bool:
	for i: int in range(controls.size()):
		for j: int in range(i + 1, controls.size()):
			if (controls[i] as Control).get_global_rect().grow(-1.0).intersects((controls[j] as Control).get_global_rect().grow(-1.0)):
				return false
	return true
