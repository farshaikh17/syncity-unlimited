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
	for viewport_size: Vector2i in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080)] as Array[Vector2i]:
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

	var graph: GraphPanel = GraphPanel.new()
	vp.add_child(graph)
	graph.setup(world)
	var top: TopBar = TopBar.new()
	vp.add_child(top)
	top.setup(world)
	top.budget_toggled.connect(budget.toggle_visible)
	top.graphs_toggled.connect(graph.toggle_visible)
	top._nav_buttons[0].pressed.emit()
	top._nav_buttons[1].pressed.emit()
	check(budget.is_open() and graph.is_open(), "Actual HUD buttons emit panel opening signals")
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
	var hall: Rect2 = budget.get_window_control().get_global_rect()
	check(hall.position.y >= UiTheme.TOP_HEIGHT and hall.end.y <= float(viewport_size.y) - UiTheme.DESK_HEIGHT and hall.position.x >= float(viewport_size.x) * 0.20, "City Hall leaves the HUD and left city view clear: %s" % hall)
	check(graph._chart.size.x >= GraphPanel.chart_size(Vector2(viewport_size)).x - 1.0 and graph._chart.size.x > graph._chart.size.y, "Wide chart: %s at %s" % [graph._chart.size, viewport_size])
	# Switching the wealth group does not make the right-docked City Hall leave the screen.
	for tier: int in range(1, 4):
		budget._tax_group.item_selected.emit(tier)
		await process_frame
		var tax_rect: Rect2 = budget._tax_card.get_global_rect()
		check(tax_rect.position.x >= 0.0 and tax_rect.end.x <= float(viewport_size.x) and tax_rect.position.y < budget._scroll.get_global_rect().end.y, "Income group %d: card fits visible money page" % tier)
	for tab: int in range(BudgetPanel.TABS.size()):
		budget.open_tab(tab)
		await process_frame
		await process_frame
		var page: Rect2 = budget._pages[tab].get_global_rect()
		var scroll: Rect2 = budget._scroll.get_global_rect()
		check(page.end.x <= scroll.end.x + 1.0, "City Hall %s page fits horizontally" % BudgetPanel.TABS[tab])
	var settings: Rect2 = menu._panel.get_global_rect()
	check(absf(settings.get_center().x - float(viewport_size.x) * 0.5) < 2.0 and settings.position.y >= 0.0 and settings.end.y <= float(viewport_size.y), "Settings centered and in viewport: %s" % settings)
	if viewport_size == Vector2i(1920, 1080):
		vp.size = Vector2i(1280, 720)
		for i: int in range(5):
			await process_frame
		var resized_hall: Rect2 = budget.get_window_control().get_global_rect()
		check(resized_hall.position.y >= UiTheme.TOP_HEIGHT and resized_hall.end.y <= 720.0 - UiTheme.DESK_HEIGHT and absf(resized_hall.end.x - (1280.0 - UiTheme.SCREEN_EDGE)) < 2.0, "City Hall stays clear of HUD after resizing: %s" % resized_hall)
		var resized: Rect2 = graph.get_window_control().get_global_rect()
		check(resized.position.x >= 0.0 and absf(resized.end.x - (1280.0 - UiTheme.SCREEN_EDGE)) < 2.0 and resized.end.y <= 720.0 and graph._chart.size.x < 800.0, "Graph shrinks and stays docked after resizing: %s" % resized)
	vp.free()
