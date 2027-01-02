extends SceneTree
## Lists texts that break the spacing rules on the screens, at both sizes: godot --headless --path . --script res://tools/spacing_scan.gd
func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	for size: Vector2i in [Vector2i(1366, 768), Vector2i(1920, 1080)]:
		var vp: SubViewport = SubViewport.new()
		vp.size = size
		root.add_child(vp)
		var world: SimWorld = SimWorld.new(42, 64, 64)
		world.funds = 9999999999
		var win: Rect2 = Rect2(Vector2.ZERO, Vector2(size))
		var top: TopBar = TopBar.new()
		vp.add_child(top)
		top.setup(world)
		await process_frame
		await process_frame
		_show("%s top bar" % size, UiSpacingAudit.audit(top, win))
		var budget: BudgetPanel = BudgetPanel.new()
		vp.add_child(budget)
		budget.setup(world)
		for tab: int in BudgetPanel.TABS.size():
			budget.open_tab(tab)
			await process_frame
			await process_frame
			_show("%s City Hall %s" % [size, BudgetPanel.TABS[tab]], UiSpacingAudit.audit(budget, win))
		var graph: GraphPanel = GraphPanel.new()
		vp.add_child(graph)
		graph.setup(world)
		graph.toggle_visible()
		await process_frame
		await process_frame
		_show("%s graphs" % size, UiSpacingAudit.audit(graph, win))
		var menu: MainMenu = MainMenu.new()
		vp.add_child(menu)
		menu.setup(GameSettings.new())
		menu.show_start(true)
		await process_frame
		_show("%s main menu" % size, UiSpacingAudit.audit(menu, win))
		for page: String in ["settings", "newcity", "load", "help"]:
			menu._open(page)
			await process_frame
			await process_frame
			_show("%s menu page %s" % [size, page], UiSpacingAudit.audit(menu, win))
		vp.queue_free()
		await process_frame
	quit(0)


func _show(what: String, problems: PackedStringArray) -> void:
	print("SCAN %-40s %d problems" % [what, problems.size()])
	for p: String in problems.slice(0, 6):
		print("     ", p)
