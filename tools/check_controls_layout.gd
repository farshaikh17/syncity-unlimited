extends SceneTree
var failures: int = 0
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	for resolution: Vector2i in [Vector2i(1280,720), Vector2i(1366,768), Vector2i(1920,1080), Vector2i(2560,1440)]:
		var vp: SubViewport = SubViewport.new()
		vp.size = resolution
		root.add_child(vp)
		var menu: MainMenu = MainMenu.new()
		vp.add_child(menu)
		menu.setup(GameSettings.new())
		menu._open("settings")
		await process_frame
		await process_frame
		menu._select_settings_section("Controls")
		menu._open("controls")
		for i: int in range(5):
			await process_frame
		var panel: Rect2 = menu._panel.get_global_rect()
		var scroll: ScrollContainer = menu._body.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
		var contents: Control = scroll.get_child(0) as Control
		var ok: bool = Rect2(Vector2.ZERO, Vector2(resolution)).encloses(panel) and contents.size.x <= scroll.size.x + 1.0
		var count: int = 0
		for node: Node in menu._body.find_children("Shortcut_*", "OptionButton", true, false):
			var pick: OptionButton = node as OptionButton
			ok = ok and panel.encloses(pick.get_global_rect()) and pick.size.y >= 36
			count += 1
		ok = ok and count == 8
		print("PASS " if ok else "FAIL ", resolution, " panel ", panel, " scroll ", scroll.size, " contents ", contents.size, " picks ", count)
		if not ok: failures += 1
		vp.free()
		await process_frame
	quit(1 if failures else 0)
