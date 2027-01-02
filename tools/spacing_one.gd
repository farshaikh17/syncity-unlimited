extends SceneTree
## godot --headless --path . --script res://tools/spacing_one.gd -- <hall tab> [width]: prints every spacing problem of one City Hall page.
func _init() -> void:
	call_deferred("_go")

func _go() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var tab: int = int(a[0])
	var w: int = int(a[1]) if a.size() > 1 else 1366
	var size: Vector2i = Vector2i(w, w * 9 / 16)
	var vp: SubViewport = SubViewport.new()
	vp.size = size
	root.add_child(vp)
	var world: SimWorld = SimWorld.new(42, 64, 64)
	world.funds = 9999999999
	var budget: BudgetPanel = BudgetPanel.new()
	vp.add_child(budget)
	budget.setup(world)
	budget.open_tab(tab)
	await process_frame
	await process_frame
	for p: String in UiSpacingAudit.audit(budget, Rect2(Vector2.ZERO, Vector2(size))):
		print("  ", p)
	quit(0)
