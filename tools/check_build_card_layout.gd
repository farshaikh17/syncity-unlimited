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
	var count: int = 0
	var previews: int = 0
	var clipped: Array[String] = []
	for screen: Vector2i in [Vector2i(1280,720), Vector2i(1366,768), Vector2i(1920,1080), Vector2i(2560,1440)]:
		vp.size = screen
		for right: bool in [false, true]:
			toolbar.set_dock_right(right)
			for cat: Dictionary in BottomToolbar.CATEGORIES:
				toolbar.open_category(str(cat["id"]))
				var tabs: Array = BottomToolbar.SERVICE_TABS if str(cat["id"]) == "services" else [""]
				for tab: String in tabs:
					if not tab.is_empty():
						toolbar._open_service_tab(tab)
					while true:
						for i: int in range(3):
							await process_frame
						var dock: Rect2 = toolbar._dock_panel.get_global_rect()
						var strip: Rect2 = ticker._strip.get_global_rect()
						var clip: Rect2 = ticker._clip.get_global_rect()
						if dock.end.y > strip.position.y or ticker._label.position.y + ticker._label.size.y > clip.size.y:
							clipped.append("Rail or news strip overlaps at %s" % screen)
						var drawer: Rect2 = toolbar._tray.get_global_rect()
						if toolbar._tray.visible and (drawer.position.x < 0 or drawer.end.x > screen.x + 1 or drawer.end.y > strip.position.y):
							clipped.append("Drawer outside screen %s: %s" % [screen, drawer])
						for b: Button in toolbar._cards.keys():
							if not b.visible:
								continue # Every page is visited below; hidden rows have no layout until shown.
							var content: HBoxContainer = b.get_child(0) as HBoxContainer
							var words: VBoxContainer = content.get_child(1) as VBoxContainer
							var title: Label = words.get_child(0) as Label
							var caption: Label = words.get_child(1) as Label
							count += 1
							if title.get_line_count() > 2 or title.get_line_count() * title.get_line_height() > title.size.y + 1 or caption.get_line_count() * caption.get_line_height() > caption.size.y + 1 or words.get_global_rect().end.y > b.get_global_rect().end.y - BottomToolbar.CARD_PADDING + 1 or words.get_global_rect().end.x > b.get_global_rect().end.x - BottomToolbar.CARD_PADDING + 1:
								clipped.append("%s at %s right=%s: title %s, price %s, card %s" % [title.text, screen, right, title.size, caption.size, b.size])
							toolbar._explain(b)
							for i: int in range(2):
								await process_frame
							var preview: Rect2 = toolbar._preview_panel.get_global_rect()
							var title_rect: Rect2 = toolbar._info_name.get_global_rect()
							var stats_rect: Rect2 = toolbar._info_stats.get_global_rect()
							var info_scroll: Rect2 = (toolbar._info.get_parent() as ScrollContainer).get_global_rect()
							previews += 1
							if title_rect.end.y > preview.end.y or toolbar._info_name.get_line_count() * toolbar._info_name.get_line_height() > toolbar._info_name.size.y + 1 or (toolbar._info_stats.visible and (stats_rect.end.y > info_scroll.position.y or toolbar._info_stats.get_line_count() * toolbar._info_stats.get_line_height() > toolbar._info_stats.size.y + 1)) or info_scroll.end.y > preview.end.y or preview.end.y > toolbar._tray.get_global_rect().end.y:
								clipped.append("Preview title/cost clipped for %s at %s right=%s" % [title.text, screen, right])
						if toolbar._next_page.disabled:
							break
						toolbar._next_page.pressed.emit()
	print("Cards checked ",count, " previews checked ", previews, " clipping ",clipped)
	vp.free()
	controller.free()
	quit(0 if clipped.is_empty() else 1)
