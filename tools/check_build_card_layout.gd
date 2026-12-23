extends SceneTree
## Actual Control geometry: godot --headless --path . --script res://tools/check_build_card_layout.gd
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1280,720)
	root.add_child(vp)
	var world: SimWorld = SimWorld.new(42,48,48)
	var controller: ToolController = ToolController.new()
	controller.sim_world = world
	var toolbar: BottomToolbar = BottomToolbar.new()
	toolbar._tool_controller = controller
	vp.add_child(toolbar)
	toolbar._build_ui()
	var ticker: NewsTicker = NewsTicker.new()
	vp.add_child(ticker)
	ticker.setup(world,null)
	await process_frame
	await process_frame
	var dock: Rect2 = (toolbar.get_child(1).get_child(0) as Control).get_global_rect()
	var strip: Rect2 = ticker._strip.get_global_rect()
	var clip: Rect2 = ticker._clip.get_global_rect()
	print("Dock ",dock, " strip ",strip," clip ",clip," label height ",ticker._label.size.y)
	var good: bool = dock.end.y <= strip.position.y and ticker._label.position.y + ticker._label.size.y <= clip.size.y
	var count: int = 0
	var clipped: Array[String] = []
	for cat: Dictionary in BottomToolbar.CATEGORIES:
		toolbar.open_category(str(cat["id"]))
		await process_frame
		await process_frame
		for b: Button in toolbar._cards.keys():
			var words: VBoxContainer = b.get_child(0).get_child(1) as VBoxContainer
			var title: Label = words.get_child(0) as Label
			var caption: Label = words.get_child(1) as Label
			count += 1
			if title.get_line_count() > 2 or title.get_line_count() * title.get_line_height() > title.size.y + 1 or caption.get_theme_font("font").get_string_size(caption.text,HORIZONTAL_ALIGNMENT_LEFT,-1,caption.get_theme_font_size("font_size")).x > caption.size.x or words.get_global_rect().end.y > b.get_global_rect().end.y + 1:
				clipped.append(title.text+" "+str(title.get_line_count())+" "+str(title.size)+" caption "+str(caption.size)+" words "+str(words.get_global_rect().end.y)+" button "+str(b.get_global_rect().end.y))
	print("Cards checked ",count, " clipping ",clipped)
	good=good and clipped.is_empty()
	vp.free()
	controller.free()
	quit(0 if good else 1)
