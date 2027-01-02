extends RefCounted
## The region chooser on the main menu: a card for every region, and the choice reaches the game.

static func run(assert_fn: Callable) -> void:
	var region: RegionMap = RegionMap.new()
	region.generate_natural(7)
	var menu: MainMenu = MainMenu.new()
	menu.setup(GameSettings.new())
	menu.region_home = true
	menu.region_provider = func() -> RegionMap: return region
	menu.show_start(false)
	var has_button: bool = false
	for child: Node in menu._body.get_child(0).get_children():
		if child is Button and (child as Button).text == "Choose region":
			has_button = true
			(child as Button).pressed.emit()
			break
	assert_fn.call(has_button and menu._page == "regions", "Chooser: the home card has a Choose region button that opens the page")
	var cards: Array[Node] = menu._body.find_children("RegionCard_*", "PanelContainer", true, false)
	assert_fn.call(cards.size() >= RegionCatalog.ENTRIES.size(), "Chooser: a card for every region (%d)" % cards.size())
	var pictures: int = 0
	var words: int = 0
	for card: Node in cards:
		for tr: Node in card.find_children("*", "TextureRect", true, false):
			if (tr as TextureRect).texture != null:
				pictures += 1
		for l: Node in card.find_children("*", "Label", true, false):
			if (l as Label).text.length() > 40:
				words += 1
	assert_fn.call(pictures >= RegionCatalog.ENTRIES.size() and words >= RegionCatalog.ENTRIES.size(), "Chooser: every card has a picture and a sentence")
	var pack_cards: Array[Node] = menu._body.find_children("PackCard_*", "PanelContainer", true, false)
	assert_fn.call(pack_cards.size() == RegionPacks.IDS.size(), "Chooser: the three hand-made regions are offered")
	var pack_picks: Array[String] = []
	menu.pack_city_requested.connect(func(p: String, c: String) -> void: pack_picks.append(p + "/" + c))
	var bayview: Node = menu._body.find_child("PackCity_coast_bayview", true, false)
	assert_fn.call(bayview is Button, "Chooser: a hand-made city has its own button")
	menu._choose_pack_city("coast", "bayview")
	assert_fn.call(pack_picks == ["coast/bayview"], "Chooser: picking a hand-made city reaches the game")
	menu._open("regions")
	var chosen: Array[int] = []
	var random_asked: Array[bool] = []
	menu.region_chosen.connect(func(s: int) -> void: chosen.append(s))
	menu.random_map_requested.connect(func() -> void: random_asked.append(true))
	menu._choose_region(15010002)
	assert_fn.call(chosen == [15010002], "Chooser: Mumbai is chosen by its seed")
	menu._choose_region(0)
	assert_fn.call(random_asked == [true], "Chooser: the random region is still offered")
	for e: Dictionary in RegionCatalog.ENTRIES:
		assert_fn.call(ResourceLoader.exists("res://assets/regions/%s.png" % str(e["id"])), "Chooser: picture for %s" % str(e["id"]))
		assert_fn.call(str(e["line"]).length() > 30 and int(e["difficulty"]) >= 1, "Chooser: %s has a sentence and a difficulty" % str(e["id"]))
	menu.free()
