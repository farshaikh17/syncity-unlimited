extends RefCounted
## The start menu: every page opens, and the New City page has every choice on it without a second page.


static func run(assert_fn: Callable) -> void:
	var menu: MainMenu = MainMenu.new()
	menu.setup(GameSettings.new())
	menu.ai_player = AiPlayer.new()
	menu.city_name = func() -> String: return "Riverbend"
	menu.city_options = func() -> Dictionary: return CityOptions.DEFAULTS.duplicate()
	menu.show_start(true)
	assert_fn.call(_find(menu, "Continue Riverbend") != null, "The start menu offers to go on with the last city by name")
	assert_fn.call(_find(menu, "AI Player") == null, "The unfinished AI player has no title menu entry")
	var all_open: bool = true
	for page: String in ["new", "options", "load", "settings", "controls", "help", "mods", "ai", "music"]:
		menu._open(page)
		all_open = all_open and _find(menu, "Back") != null
	assert_fn.call(all_open, "Every page of the menu opens and has a way back")

	menu.crashed_last_time = true
	menu.show_start(true)
	var at_start: bool = _find(menu, "Show the report") != null
	menu._is_start = false
	menu._open("home")
	assert_fn.call(_find(menu, "AI Player") == null, "The unfinished AI player has no in-city menu entry")
	assert_fn.call(at_start and _find(menu, "Show the report") == null, "The note about a crash stands on the start menu only")

	menu._open("new")
	var looks: int = 0
	for id: String in CityThemes.ORDER:
		looks += 1 if _find(menu, CityThemes.theme_name(id)) != null else 0
	assert_fn.call(looks == CityThemes.ORDER.size() and _find(menu, "Start Building") != null, "New City shows every look")
	var before: String = MainMenu.new_city_theme
	_find(menu, CityThemes.theme_name("indian")).pressed.emit()
	assert_fn.call(MainMenu.new_city_theme == "indian", "Clicking a look picks it for the new city")
	MainMenu.new_city_theme = before
	menu.ai_player.free()
	menu.free()


static func _find(node: Node, words: String) -> Button:
	var b: Button = node as Button
	if b != null and (b.text == words or str(b.get_meta("label", "")) == words):
		return b
	for child: Node in node.get_children():
		var found: Button = _find(child, words)
		if found != null:
			return found
	return null
