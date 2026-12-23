class_name MainMenu
extends CanvasLayer
## Start screen and pause menu: continue, new city, load, save, settings, controls and quit.

signal new_city_requested(seed_val: int, map_size: int, city_name: String)

## The look chosen on the New City page (a CityThemes id).
static var new_city_theme: String = CityThemes.CLASSIC
## The region plot the next new city is built on, or -1 for random land on its own.
static var new_city_plot: int = -1
## The options chosen on the New City page (see CityOptions.DEFAULTS).
static var new_city_options: Dictionary = CityOptions.DEFAULTS.duplicate()
var _region_mode: bool = true
## The options of the city being played, set by main; empty without a city.
var city_options: Callable
signal city_option_changed(key: String, value: Variant)
signal load_city_requested(path: String)
signal save_requested()
signal quit_requested()
## Save, close and open again, so that the chosen mods load.
signal restart_requested()
signal settings_changed(settings: GameSettings)
signal speed_test_requested()
signal opened()
signal closed()

const CITY_NAMES: Array[String] = ["Riverbend", "Oakhaven", "Silverlake", "Maple Falls", "Brightwater", "Stonebridge", "Westmere", "Clearhill", "Fairview", "Pinecrest"]
## Tiles along one side -> what the New City page calls it.
const MAP_SIZES: Dictionary = {
	128: "Small, 1 km wide, fastest",
	256: "Large, 2 km wide",
	384: "Very large, 3 km wide, slower",
	512: "Huge, 4 km wide, slowest",
}
const MORE_OPTIONS: String = "More options: growth, disasters, cheats"
const TIME_LABELS: Array[String] = ["Day and night", "Always morning", "Always noon", "Always sunset", "Always night"]
const TIME_IDS: Array[String] = ["cycle", "morning", "noon", "sunset", "night"]

## Set by main when the last run never closed.
var crashed_last_time: bool = false
var settings: GameSettings
## Set by main when the game runs with sound.
var music: MusicPlayer
## The AI player its page switches on and off.
var ai_player: AiPlayer
var _root: Control
var _shade: ColorRect
var _body: VBoxContainer
var _message: String = ""
var _is_start: bool = false
var _has_city: bool = false
var _page: String = "home"

var _seed: int = 42
var _map_size: int = 256
var _city_name: String = ""


func setup(p_settings: GameSettings) -> void:
	settings = p_settings
	_build_ui()


func is_open() -> bool:
	return _root != null and _root.visible


func is_start_screen() -> bool:
	return is_open() and _is_start


## The screen the game opens with. has_city: the picture behind it is the player's last city, so Continue only has to close the menu.
func show_start(has_city: bool) -> void:
	_is_start = true
	_has_city = has_city
	_open("home")


func toggle_visible() -> void:
	if not is_open():
		_is_start = false
		_open("home")
	elif not _is_start:
		close()


func close() -> void:
	if is_open():
		_root.visible = false
		_is_start = false
		closed.emit()


func show_message(text: String) -> void:
	_message = text
	if is_open():
		_show_page(_page)


func _unhandled_input(event: InputEvent) -> void:
	var kev: InputEventKey = event as InputEventKey
	if kev == null or not kev.pressed or kev.echo:
		return
	if kev.keycode == KEY_F10:
		toggle_visible()
		get_viewport().set_input_as_handled()
	elif kev.keycode == KEY_ESCAPE and is_open():
		if _page != "home":
			_open("home")
		elif not _is_start:
			close()
		get_viewport().set_input_as_handled()


func _open(page: String) -> void:
	var was_open: bool = is_open()
	_root.visible = true
	_message = ""
	_show_page(page)
	if not was_open:
		opened.emit()


func _build_ui() -> void:
	if _root != null:
		return
	layer = 20
	_root = Control.new()
	_root.theme = UiTheme.get_theme()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)
	_shade = ColorRect.new()
	_shade.color = Color(0.02, 0.04, 0.06, 0.45)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_shade)

	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiTheme.box(Color(UiTheme.PANEL, 0.95), 0, 40))
	panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	panel.custom_minimum_size = Vector2(440, 0)
	_root.add_child(panel)
	_body = VBoxContainer.new()
	_body.alignment = BoxContainer.ALIGNMENT_CENTER
	_body.add_theme_constant_override("separation", 10)
	panel.add_child(_body)


func _show_page(page: String) -> void:
	_page = page
	for child: Node in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	match page:
		"new":
			_build_new_page()
		"options":
			_build_options_page()
		"load":
			_build_load_page()
		"settings":
			_build_settings_page()
		"controls":
			_build_controls_page()
		"music":
			_build_music_page()
		"help":
			_build_help_page()
		"mods":
			_build_mods_page()
		"ai":
			_build_ai_page()
		_:
			_build_home_page()
	if not _message.is_empty():
		var note: Label = UiTheme.label(_message, 14, UiTheme.WARN)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_body.add_child(note)


func _build_home_page() -> void:
	_body.add_child(UiTheme.label("SYNCITY", 44))
	_body.add_child(UiTheme.label("UNLIMITED", 18, UiTheme.ACCENT.lightened(0.25)))
	_gap(18)
	if not _is_start:
		_big_button("Back to City", close, true)
		_big_button("Save City", func() -> void: save_requested.emit())
		_big_button("City Options", func() -> void: _open("options"))
	elif _has_city:
		_big_button("Continue", close, true)
	_big_button("New City", func() -> void:
		_seed = randi_range(1, 999999)
		_city_name = CITY_NAMES[randi() % CITY_NAMES.size()]
		new_city_options = CityOptions.DEFAULTS.duplicate()
		new_city_options["computer_towns"] = RegionMap.load_or_create(WorldHost.DEFAULT_REGION_SEED).computer_towns
		_open("new"), _is_start and not _has_city)
	_big_button("Load City", func() -> void: _open("load"))
	_big_button("Settings", func() -> void: _open("settings"))
	_big_button("Mods", func() -> void: _open("mods"))
	_big_button("AI Player", func() -> void: _open("ai"))
	_big_button("Help", func() -> void: _open("help"))
	_big_button("Controls", func() -> void: _open("controls"))
	_big_button("Quit" if _is_start else "Save and Quit", func() -> void: quit_requested.emit())
	_add_version_and_crash_note()


func _add_version_and_crash_note() -> void:
	_gap(10)
	if crashed_last_time:
		var note: Label = UiTheme.label("The game didn't close properly last time. Your last saved city is safe. A report is in last_crash.txt.", 13, UiTheme.WARN)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size = Vector2(240, 0)
		_body.add_child(note)
		_body.add_child(UiTheme.button("Show the report", CrashLog.open_folder))
	_body.add_child(UiTheme.label("Version " + CrashLog.version(), 12, UiTheme.MUTED))


func _build_new_page() -> void:
	_body.add_child(UiTheme.label("New City", 28))
	# On a small or enlarged screen the options scroll, so Start Building and Back stay in view.
	var page_body: VBoxContainer = _body
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, clampf(get_viewport().get_visible_rect().size.y - 280.0, 240.0, 700.0))
	page_body.add_child(scroll)
	var inner: VBoxContainer = VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 8)
	scroll.add_child(inner)
	_body = inner
	_body.add_child(UiTheme.label("City name", 14, UiTheme.MUTED))
	var name_edit: LineEdit = LineEdit.new()
	name_edit.text = _city_name
	name_edit.max_length = 24
	name_edit.text_changed.connect(func(t: String) -> void: _city_name = t)
	_body.add_child(name_edit)
	_body.add_child(UiTheme.label("Land  (blue is water, darker green is hills)", 14, UiTheme.MUTED))
	var region: RegionMap = RegionMap.load_or_create(WorldHost.DEFAULT_REGION_SEED)
	var land: RegionLand = RegionLand.new(WorldHost.DEFAULT_REGION_SEED)
	var free_ids: Array[int] = []
	for want: String in ["free", "town"]:
		for pl: Dictionary in region.plots:
			if str(pl["status"]) == want and (pl["rect"] as Rect2i).has_area():
				free_ids.append(int(pl["id"]))
	var mode_btn: OptionButton = OptionButton.new()
	mode_btn.add_item("A plot of the region (neighbours, trade)")
	mode_btn.add_item("Random land on its own")
	mode_btn.selected = 0 if new_city_plot >= 0 or (free_ids.size() > 0 and _region_mode) else 1
	mode_btn.disabled = free_ids.is_empty()
	_body.add_child(mode_btn)
	var plot_btn: OptionButton = OptionButton.new()
	for id: int in free_ids:
		var dims: Vector2i = region.plot_dims(id)
		var share: float = land.buildable_share(region.plot_origin(id), dims)
		var town: String = ", has a small town" if str(region.plots[id]["status"]) == "town" else ""
		plot_btn.add_item("%s  %dx%d  %d%% buildable%s" % [str(region.plots[id]["name"]), dims.x, dims.y, roundi(share * 100.0), town], id)
	if free_ids.has(new_city_plot):
		plot_btn.selected = free_ids.find(new_city_plot)
	_body.add_child(plot_btn)
	var picture: TextureRect = TextureRect.new()
	picture.custom_minimum_size = Vector2(220, 150)
	picture.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	_body.add_child(picture)
	var row: HBoxContainer = _row()
	var other_btn: Button = UiTheme.button("Show Other Land", func() -> void:
		_seed = randi_range(1, 999999)
		picture.texture = make_map_picture(_seed, _map_size))
	row.add_child(other_btn)
	var size_btn: OptionButton = OptionButton.new()
	for tiles: int in MAP_SIZES.keys():
		size_btn.add_item(str(MAP_SIZES[tiles]), tiles)
	size_btn.selected = maxi(0, size_btn.get_item_index(_map_size))
	size_btn.item_selected.connect(func(_i: int) -> void:
		_map_size = size_btn.get_selected_id()
		picture.texture = make_map_picture(_seed, _map_size))
	row.add_child(size_btn)
	var refresh_land: Callable = func() -> void:
		var in_region: bool = mode_btn.selected == 0 and not free_ids.is_empty()
		_region_mode = in_region
		plot_btn.visible = in_region
		row.visible = not in_region
		if in_region:
			new_city_plot = plot_btn.get_selected_id()
			picture.custom_minimum_size.y = 110.0
			picture.texture = make_plot_picture(land, region.plot_origin(new_city_plot), region.plot_dims(new_city_plot))
		else:
			new_city_plot = -1
			picture.custom_minimum_size.y = 150.0
			picture.texture = make_map_picture(_seed, _map_size)
	mode_btn.item_selected.connect(func(_i: int) -> void: refresh_land.call())
	plot_btn.item_selected.connect(func(_i: int) -> void: refresh_land.call())
	refresh_land.call()
	_body.add_child(UiTheme.label("Look of the city  (you can change it any time)", 14, UiTheme.MUTED))
	var look_btn: OptionButton = OptionButton.new()
	var look_ids: Array[String] = [CityThemes.CLASSIC]
	look_ids.append_array(CityThemes.ORDER)
	for id: String in look_ids:
		look_btn.add_item(CityThemes.theme_name(id))
	look_btn.selected = maxi(0, look_ids.find(new_city_theme))
	look_btn.tooltip_text = "Indian, American, European, glass, futuristic or one colour"
	look_btn.item_selected.connect(func(i: int) -> void: new_city_theme = look_ids[i])
	_body.add_child(look_btn)
	_gap(4)
	var how_title: Label = UiTheme.label("How the city works  (you can change it any time)", 14, UiTheme.MUTED)
	_body.add_child(how_title)
	var rows: OptionRows = OptionRows.new()
	rows.setup(new_city_options)
	rows.changed.connect(func(key: String, value: Variant) -> void: new_city_options[key] = value)
	_body.add_child(rows)
	_body = page_body
	_add_more_button(scroll, how_title)
	_gap(6)
	_big_button("Start Building", func() -> void: new_city_requested.emit(_seed, _map_size, _city_name), true)
	_big_button("Back", func() -> void: _open("home"))


## Most options sit below the visible part. This button says so, goes there, and then leads back up.
func _add_more_button(scroll: ScrollContainer, section: Control) -> void:
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	var at_top: Callable = func() -> bool: return bar.value < (bar.max_value - bar.page) * 0.5
	var more: Button = UiTheme.button(MORE_OPTIONS, func() -> void: scroll.scroll_vertical = int(section.position.y) if at_top.call() else 0)
	more.name = "MoreOptions"
	var refresh: Callable = func() -> void:
		more.visible = bar.max_value > bar.page + 1.0
		more.text = MORE_OPTIONS if at_top.call() else "Back up to name and land"
	bar.value_changed.connect(func(_v: float) -> void: refresh.call())
	bar.changed.connect(refresh)
	_body.add_child(more)


## The same options for the city that is open. Every change counts at once.
func _build_options_page() -> void:
	_body.add_child(UiTheme.label("City Options", 28))
	_body.add_child(UiTheme.label("They count at once, for this city.", 14, UiTheme.MUTED))
	var rows: OptionRows = OptionRows.new()
	rows.setup(city_options.call() as Dictionary)
	rows.changed.connect(func(key: String, value: Variant) -> void: city_option_changed.emit(key, value))
	_body.add_child(rows)
	_gap(6)
	_big_button("Back", func() -> void: _open("home"))


func _build_load_page() -> void:
	_body.add_child(UiTheme.label("Load City", 28))
	var entries: Array[Dictionary] = SaveFiles.list()
	if entries.is_empty():
		_body.add_child(UiTheme.label("No saved cities yet.", 15, UiTheme.MUTED))
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, clampf(float(entries.size()) * 64.0, 0.0, 400.0))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(scroll)
	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	for entry: Dictionary in entries:
		var path: String = str(entry["path"])
		var text: String = str(entry.get("name", "City")) + ("  (saved automatically)" if bool(entry["is_auto"]) else "")
		var details: String = _local_time(float(entry.get("saved_at", 0.0)))
		if entry.has("population"):
			details = "%s people  ·  %s  ·  %s" % [UiTheme.number(int(entry["population"])), UiTheme.money(int(entry["funds"])), details]
		var btn: Button = UiTheme.button("%s\n%s" % [text, details], func() -> void: load_city_requested.emit(path))
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 56)
		box.add_child(btn)
	_big_button("Back", func() -> void: _open("home"))


func _build_settings_page() -> void:
	_body.add_child(UiTheme.label("Settings", 28))
	# The options can be taller than a small screen, so they scroll and the Back button stays in view.
	var page_body: VBoxContainer = _body
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, clampf(get_viewport().get_visible_rect().size.y - 190.0, 240.0, 760.0))
	page_body.add_child(scroll)
	var inner: VBoxContainer = VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 6)
	scroll.add_child(inner)
	_body = inner
	_body.add_child(UiTheme.label("Picture quality. Low is the fastest", 14, UiTheme.MUTED))
	var quality: OptionButton = _options(["Low", "Medium", "High", "Ultra"], int(settings.quality_preset))
	quality.item_selected.connect(func(idx: int) -> void:
		settings.apply_preset(idx as GameSettings.QualityPreset)
		_commit_settings())
	_check("Lower the detail by itself when the game runs slowly", settings.auto_performance, func(on: bool) -> void: settings.auto_performance = on)
	_body.add_child(UiTheme.label("Time of day", 14, UiTheme.MUTED))
	var tod: OptionButton = _options(TIME_LABELS, maxi(0, TIME_IDS.find(settings.time_of_day_mode)))
	tod.item_selected.connect(func(idx: int) -> void:
		settings.time_of_day_mode = TIME_IDS[idx]
		settings.day_night_enabled = TIME_IDS[idx] == "cycle"
		_commit_settings())
	_check("City view: four fixed directions and six zoom steps (C switches to the free camera)", settings.city_view, func(on: bool) -> void: settings.city_view = on)
	_check("Move the camera when the mouse touches the screen edge", settings.edge_pan, func(on: bool) -> void: settings.edge_pan = on)
	_check("Sounds", settings.sound, func(on: bool) -> void: settings.sound = on)
	_check("Music", settings.music_on, func(on: bool) -> void: settings.music_on = on)
	_body.add_child(UiTheme.button("Choose the music", func() -> void: _open("music")))
	_slider("Overall", settings.master_volume, func(v: float) -> void: settings.master_volume = v)
	_slider("Music", settings.music_volume, func(v: float) -> void: settings.music_volume = v)
	_slider("Street sounds", settings.ambience_volume, func(v: float) -> void: settings.ambience_volume = v)
	_slider("Effects", settings.effects_volume, func(v: float) -> void: settings.effects_volume = v)
	_check("Full screen", settings.fullscreen, func(on: bool) -> void: settings.fullscreen = on)
	_check("Blue and orange instead of green and red", settings.colour_blind, func(on: bool) -> void: settings.colour_blind = on)
	_body.add_child(UiTheme.label("Size of buttons and text", 14, UiTheme.MUTED))
	var room: int = GameSettings.max_ui_scale(Vector2(DisplayServer.window_get_size()))
	if room < 125:
		var tight: Label = UiTheme.label("Your window is too small for bigger buttons. Use full screen on a bigger screen.", 13, UiTheme.MUTED)
		tight.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_body.add_child(tight)
	else:
		var labels: Array[String] = ["Normal", "Larger (125%)"]
		if room >= 150:
			labels.append("Largest (150%)")
		var size_pick: OptionButton = _options(labels, clampi((settings.ui_scale_percent - 100) / 25, 0, labels.size() - 1))
		size_pick.item_selected.connect(func(idx: int) -> void:
			settings.ui_scale_percent = 100 + idx * 25
			_commit_settings())
	_check("Show the guide in new cities", settings.show_guide, func(on: bool) -> void: settings.show_guide = on)
	_body.add_child(UiTheme.button("Speed test: find the best picture quality for this computer", func() -> void: speed_test_requested.emit()))
	_body.add_child(UiTheme.button("Open the folder with saved cities and logs", CrashLog.open_folder))
	_body = page_body
	_gap(6)
	_big_button("Back", func() -> void: _open("home"))


func _build_mods_page() -> void:
	_body.add_child(UiTheme.label("Mods", 28))
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, clampf(get_viewport().get_visible_rect().size.y - 190.0, 240.0, 760.0))
	_body.add_child(scroll)
	var page: ModsPage = ModsPage.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.restart_requested.connect(func() -> void: restart_requested.emit())
	scroll.add_child(page)
	_gap(6)
	_big_button("Back", func() -> void: _open("home"))


func _build_ai_page() -> void:
	_body.add_child(UiTheme.label("AI Player", 28))
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, clampf(get_viewport().get_visible_rect().size.y - 190.0, 240.0, 760.0))
	_body.add_child(scroll)
	var page: AiPage = AiPage.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.setup(ai_player)
	scroll.add_child(page)
	_gap(6)
	_big_button("Back", func() -> void: _open("home"))


func _build_music_page() -> void:
	_body.add_child(UiTheme.label("Music", 28))
	var page: MusicPage = MusicPage.new()
	_body.add_child(page)
	page.setup(settings, music)
	page.changed.connect(func() -> void: settings_changed.emit(settings))
	_gap(6)
	_big_button("Back", func() -> void: _open("settings"))


func _build_help_page() -> void:
	_body.add_child(UiTheme.label("Help", 28))
	var search: LineEdit = LineEdit.new()
	search.placeholder_text = "Search: road, undo, camera, growth ..."
	search.clear_button_enabled = true
	_body.add_child(search)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 380)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(scroll)
	var list: VBoxContainer = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	var show: Callable = func(q: String) -> void:
		for c: Node in list.get_children():
			list.remove_child(c)
			c.queue_free()
		var found: Array[Dictionary] = HelpTopics.search(q)
		if found.is_empty():
			list.add_child(UiTheme.label("Nothing matches. Try one word, like road or money.", 14, UiTheme.MUTED))
		for t: Dictionary in found:
			list.add_child(UiTheme.label(str(t["title"]), 16, UiTheme.ACCENT.lightened(0.3)))
			var body: Label = UiTheme.label(str(t["text"]), 14)
			body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			body.custom_minimum_size = Vector2(340, 0)
			list.add_child(body)
	search.text_changed.connect(show)
	show.call("")
	_gap(6)
	_big_button("Back", func() -> void: _open("home"))


func _build_controls_page() -> void:
	_body.add_child(UiTheme.label("Controls", 28))
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	for kb: Dictionary in GameSettings.key_bindings():
		grid.add_child(UiTheme.label(str(kb["keys"]), 14, UiTheme.ACCENT.lightened(0.3)))
		var action: Label = UiTheme.label(str(kb["action"]), 14)
		action.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		action.custom_minimum_size = Vector2(190, 0)
		grid.add_child(action)
	_body.add_child(grid)
	_gap(6)
	_big_button("Back", func() -> void: _open("home"))


func _commit_settings() -> void:
	settings.save_to_file()
	settings_changed.emit(settings)


func _gap(height: float) -> void:
	var c: Control = Control.new()
	c.custom_minimum_size = Vector2(0, height)
	_body.add_child(c)


func _row() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_body.add_child(row)
	return row


func _big_button(text: String, action: Callable, primary: bool = false) -> void:
	var b: Button = UiTheme.button(text, action)
	b.custom_minimum_size = Vector2(0, 42)
	b.add_theme_font_size_override("font_size", 17)
	if primary:
		b.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.PICKED, 5, 9))
		b.add_theme_stylebox_override("hover", UiTheme.box(UiTheme.PICKED.lightened(0.15), 5, 9))
		b.add_theme_color_override("font_color", UiTheme.ON_PICKED)
		b.add_theme_color_override("font_hover_color", UiTheme.ON_PICKED)
	_body.add_child(b)


func _options(labels: Array[String], selected: int) -> OptionButton:
	var o: OptionButton = OptionButton.new()
	for l: String in labels:
		o.add_item(l)
	o.selected = selected
	_body.add_child(o)
	return o


func _slider(text: String, value: float, change: Callable) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_body.add_child(row)
	var name_label: Label = UiTheme.label(text, 14, UiTheme.MUTED)
	name_label.custom_minimum_size = Vector2(130, 0)
	row.add_child(name_label)
	var sl: HSlider = HSlider.new()
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = value
	sl.custom_minimum_size = Vector2(0, 22)
	sl.value_changed.connect(func(v: float) -> void:
		change.call(v)
		_commit_settings())
	row.add_child(sl)


func _check(text: String, on: bool, change: Callable) -> void:
	var c: CheckBox = CheckBox.new()
	c.text = text
	c.button_pressed = on
	c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.toggled.connect(func(value: bool) -> void:
		change.call(value)
		_commit_settings())
	_body.add_child(c)


func _local_time(unix: float) -> String:
	var bias: int = int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	return Time.get_datetime_string_from_unix_time(int(unix) + bias, true).left(16)


## The land of one region plot as a small picture: water blue, hills darker green. Same heights the city will get.
static func make_plot_picture(land: RegionLand, origin: Vector2i, dims: Vector2i) -> ImageTexture:
	const PIXELS: int = 128
	var step: float = float(maxi(dims.x, dims.y)) / float(PIXELS)
	var w: int = maxi(1, roundi(float(dims.x) / step))
	var h_px: int = maxi(1, roundi(float(dims.y) / step))
	var img: Image = Image.create_empty(w, h_px, false, Image.FORMAT_RGB8)
	for y: int in range(h_px):
		for x: int in range(w):
			var gx: int = origin.x + roundi(x * step)
			var gy: int = origin.y + roundi(y * step)
			var h: float = land.height(gx, gy)
			var slope: float = h - land.height(maxi(0, gx - 2), maxi(0, gy - 2))
			var c: Color = Color(0.16, 0.40, 0.58) if h < 0.0 else Color(0.50, 0.66, 0.36).lerp(Color(0.24, 0.40, 0.22), clampf(h / 18.0, 0.0, 1.0))
			img.set_pixel(x, y, c.lightened(clampf(slope * 0.12, 0.0, 0.3)).darkened(clampf(-slope * 0.12, 0.0, 0.3)))
	return ImageTexture.create_from_image(img)


## Small picture of the land a map number makes, at the same scale the real map is built from.
static func make_map_picture(seed_val: int, map_size: int) -> ImageTexture:
	const PIXELS: int = 128
	var cfg: Dictionary = Tuning.load_from_file().get("terrain", {}) as Dictionary
	var land: TerrainMap = TerrainMap.new(map_size, map_size)
	land.generate_from_seed(seed_val, cfg)
	var sea: float = float(cfg.get("sea_level", 0.0))
	var img: Image = Image.create_empty(PIXELS, PIXELS, false, Image.FORMAT_RGB8)
	var step: int = map_size / PIXELS
	for y: int in range(PIXELS):
		for x: int in range(PIXELS):
			var h: float = land.get_corner_height(x * step, y * step) - sea
			var slope: float = h - (land.get_corner_height(maxi(0, x - 1) * step, maxi(0, y - 1) * step) - sea)
			var c: Color = Color(0.16, 0.40, 0.58) if h < 0.0 else Color(0.50, 0.66, 0.36).lerp(Color(0.24, 0.40, 0.22), clampf(h / 18.0, 0.0, 1.0))
			img.set_pixel(x, y, c.lightened(clampf(slope * 0.12, 0.0, 0.3)).darkened(clampf(-slope * 0.12, 0.0, 0.3)))
	return ImageTexture.create_from_image(img)
