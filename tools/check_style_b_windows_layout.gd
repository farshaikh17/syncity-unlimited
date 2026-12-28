extends SceneTree
## Headless geometry regression check. Does not certify visual appearance.
## godot --headless --path . --script res://tools/check_style_b_windows_layout.gd

var bad: int = 0
func _initialize() -> void:
	_run.call_deferred()
func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	if not ok:
		bad += 1
func _run() -> void:
	for viewport_size: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 900)] as Array[Vector2i]:
		await _check_size(viewport_size)
	quit(1 if bad else 0)

func _check_size(viewport_size: Vector2i) -> void:
	var vp: SubViewport = SubViewport.new()
	vp.size = viewport_size
	root.add_child(vp)
	var world: SimWorld = SimWorld.new(42, 64, 64)
	var budget: BudgetPanel = BudgetPanel.new()
	vp.add_child(budget)
	budget.setup(world)
	budget.toggle_visible()
	var graph: GraphPanel = GraphPanel.new()
	vp.add_child(graph)
	graph.setup(world)
	graph.toggle_visible()
	var menu: MainMenu = MainMenu.new()
	vp.add_child(menu)
	menu.setup(GameSettings.new())
	menu.show_start(true)
	menu._open("settings")
	for i: int in range(5):
		await process_frame
	for panel: Control in [budget.get_window_control(), graph.get_window_control()]:
		var r: Rect2 = panel.get_global_rect()
		check(absf(r.end.x - (float(viewport_size.x) - UiTheme.SCREEN_EDGE)) < 2.0 and r.position.x >= 0.0 and r.position.y >= 0.0 and r.end.y <= float(viewport_size.y), "Right dock: %s" % r)
	var settings: Rect2 = menu._panel.get_global_rect()
	check(absf(settings.get_center().x - float(viewport_size.x) * 0.5) < 2.0 and settings.position.y >= 0.0 and settings.end.y <= float(viewport_size.y), "Settings centered and in viewport: %s" % settings)
	vp.free()
