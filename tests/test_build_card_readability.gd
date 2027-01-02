extends RefCounted
## V3-145: locked cards and the news strip remain readable.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	var controller: ToolController = ToolController.new()
	controller.sim_world = world
	var toolbar: BottomToolbar = BottomToolbar.new()
	toolbar._tool_controller = controller
	var card: Button = toolbar._make_card({"label": "Zero Waste Tower", "service": "zero_waste_tower", "text": "Waste service"})
	var words: VBoxContainer = card.get_child(0).get_child(1) as VBoxContainer
	var title: Label = words.get_child(0) as Label
	var lock: Label = words.get_child(1) as Label
	assert_fn.call(card.disabled and lock.text == "At 8,000 people" and card.tooltip_text.contains("Opens at 8,000 people"), "Locked cards show a short actual threshold and retain the full reason on hover")
	assert_fn.call(title.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART and title.custom_minimum_size.y >= 30.0 and card.custom_minimum_size.y >= 112.0, "Long card names have space for two lines instead of clipped letters")
	# Regress Safar's report: the full $3,000 price must fit inside the
	# actual anchored card body, not just exist in a tooltip or label.
	world.milestones.unlock_all()
	for item: Dictionary in BottomToolbar.ITEMS["mines"]:
		var mine: Button = toolbar._make_card(item)
		var content: HBoxContainer = mine.get_child(0) as HBoxContainer
		var price: Label = content.get_child(1).get_child(1) as Label
		assert_fn.call(price.text == toolbar._price_text(item) and not price.clip_text and price.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART, "%s price remains complete and wraps" % item["label"])
		assert_fn.call(mine.custom_minimum_size.y >= content.get_combined_minimum_size().y + 2 * BottomToolbar.CARD_PADDING, "%s card contains the whole picture, title, price and padding" % item["label"])
		assert_fn.call(price.custom_minimum_size.y >= UiTheme.FONT_MEDIUM.get_height(UiTheme.FONT_TINY) * 2.0, "Price keeps two lines at a readable font size")
		mine.free()
	var ticker: NewsTicker = NewsTicker.new()
	ticker.setup(world, null)
	assert_fn.call(ticker._clip.custom_minimum_size.y >= 18.0 and ticker._label.get_theme_constant("outline_size") == 0, "Ticker has enough height for the complete glyphs, without a clipping outline")
	card.free()
	toolbar.free()
	controller.free()
	ticker.free()
