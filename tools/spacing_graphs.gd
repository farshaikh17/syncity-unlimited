extends SceneTree
## godot --headless --path . --script res://tools/spacing_graphs.gd -- [width]: prints every spacing problem of the graphs window.
func _init() -> void:
	call_deferred("_go")

func _go() -> void:
	var a: PackedStringArray = OS.get_cmdline_user_args()
	var w: int = int(a[0]) if a.size() > 0 else 1366
	var size: Vector2i = Vector2i(w, w * 9 / 16)
	var vp: SubViewport = SubViewport.new()
	vp.size = size
	root.add_child(vp)
	var world: SimWorld = SimWorld.new(42, 64, 64)
	var graph: GraphPanel = GraphPanel.new()
	vp.add_child(graph)
	graph.setup(world)
	graph.toggle_visible()
	for i: int in range(6):
		await process_frame
	for p: String in UiSpacingAudit.audit(graph, Rect2(Vector2.ZERO, Vector2(size))):
		print("  ", p)
	quit(0)
