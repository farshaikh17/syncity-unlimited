extends RefCounted

static func run(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 16, 16)
	var previous: float = UiTheme.dark_blend
	var choice: OptionButton = OptionButton.new()
	choice.theme = UiTheme.get_theme()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	tree.root.add_child(choice)
	UiTheme.set_dark_mode(false)
	BridgeChoice.fill(choice, world.road_graph, "road", BridgeTypes.DEFAULT)
	var selected: int = choice.selected
	var words: String = choice.get_item_text(selected)
	for dark: bool in [true, false]:
		UiTheme.set_dark_mode(dark)
		# Theme notifications are synchronous for colour tokens, but allow
		# the actual Control to process its pending theme notification.
		await tree.process_frame
		var image: Image = choice.get_item_icon(selected).get_image()
		check.call(image.get_pixel(0, 0).a == 0.0, "Bridge preview has no opaque rectangle")
		check.call(image.get_pixel(1, 15).is_equal_approx(UiTheme.TEXT), "Bridge diagram follows live foreground in dark=%s" % dark)
		check.call(choice.selected == selected and choice.get_item_text(selected) == words, "Palette changes preserve bridge choice and real price")
	choice.free()
	UiTheme.set_dark_blend(previous)
