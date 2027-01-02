extends SceneTree
## godot --headless --path . --script res://tools/spacing_menu.gd -- <page> [section] [width]: prints every spacing problem of one menu page.
func _init() -> void:
	call_deferred("_go")

func _go() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var w: int = int(a[2]) if a.size() > 2 else 1366
	var size: Vector2i = Vector2i(w, w * 9 / 16)
	var vp: SubViewport = SubViewport.new()
	vp.size = size
	root.add_child(vp)
	var menu: MainMenu = MainMenu.new()
	vp.add_child(menu)
	menu.setup(GameSettings.new())
	menu.show_start(true)
	await process_frame
	menu._open(a[0])
	for i: int in range(4):
		await process_frame
	if a.size() > 1 and a[1] != "-":
		menu._select_settings_section(a[1])
		for i: int in range(4):
			await process_frame
	for p: String in UiSpacingAudit.audit(menu, Rect2(Vector2.ZERO, Vector2(size))):
		print("  ", p)
	quit(0)
