class_name MainMenu
extends CanvasLayer
## Start screen and pause menu: continue, new city, load, save, settings, controls and quit.

signal random_map_requested
## The player picked a region on the chooser page: its reserved seed (see RegionCatalog).
signal region_chosen(region_seed: int)
signal pack_city_requested(pack_id: String, city_id: String)

## The last city, when its region predates the random maps and so is not the one behind the menu.
var older_city: String = ""
signal new_city_requested(seed_val: int, map_size: int, city_name: String)

## The look chosen on the New City page (a CityThemes id).
static var new_city_theme: String = CityThemes.CLASSIC
## The region plot the next new city is built on, or -1 for random land on its own.
static var new_city_plot: int = -1
## Start on a flat, dry map and shape it by hand before building.
static var new_city_own_land: bool = false
## The kind of land for a city of its own: one of LandGen.TYPES, "" to let chance choose, or "mumbai" for the real map.
static var new_city_land: String = ""
## The options chosen on the New City page (see CityOptions.DEFAULTS).
static var new_city_options: Dictionary = CityOptions.DEFAULTS.duplicate()
static var new_city_climate: String = ""
static var new_city_funds: int = -1
var _start_profile: String = ""
var _start_challenge: String = "custom"
var _advanced_new: bool = false
var _region_mode: bool = true
## The options of the city being played, set by main; empty without a city.
var city_options: Callable
## Snapshot of the current city for the Save and Load page.
var current_save_info: Callable
signal city_option_changed(key: String, value: Variant)
signal load_city_requested(path: String)
signal checkpoint_requested(label: String)
signal save_requested()
signal named_save_requested(slot: String)
signal photo_requested()
signal photo_mode_requested()
signal resume_guide_requested()
signal replay_guide_requested()
signal quit_requested()
signal region_requested()
## Save, close and open again, so that the chosen mods load.
signal restart_requested()
signal settings_changed(settings: GameSettings)
signal speed_test_requested()
signal cheats_requested()
signal opened()
signal closed()

const CITY_NAMES: Array[String] = ["Riverbend", "Oakhaven", "Silverlake", "Maple Falls", "Brightwater", "Stonebridge", "Westmere", "Clearhill", "Fairview", "Pinecrest"]
## How wide each page is, in a screen of 1280.
const PAGE_WIDTHS: Dictionary = {"home": 340.0, "new": 1120.0, "samples": 560.0, "options": 520.0, "load": 680.0, "settings": 940.0, "controls": 820.0, "help": 680.0, "mods": 680.0, "ai": 680.0, "music": 560.0, "credits": 760.0, "regions": 820.0}
const COLUMN_GAP: int = 24
const PAGE_INSET: float = 20.0
const REGION_CARD_WIDTH: float = 300.0
const REGION_CARD_INSET: float = 20.0
## Tiles along one side -> what the New City page calls it.
const MAP_SIZES: Dictionary = {
	128: "Small, 1 km wide, fastest",
	256: "Large, 2 km wide",
	384: "Very large, 3 km wide, slower",
	512: "Huge, 4 km wide, slowest",
}
const TIME_LABELS: Array[String] = ["Day and night", "Always morning", "Always noon", "Always sunset", "Always night"]
const TIME_IDS: Array[String] = ["cycle", "morning", "noon", "sunset", "night"]

## The name of the city behind the menu, for "Continue Riverbend".
var city_name: Callable
## Set by main when the last run never closed.
var crashed_last_time: bool = false
var settings: GameSettings
## Set by main when the game runs with sound.
var music: MusicPlayer
## The AI player its page switches on and off.
var ai_player: AiPlayer
var _root: Control
var _panel: PanelContainer
var _shade: ColorRect
var _body: VBoxContainer
var _message: String = ""
var _is_start: bool = false
## Main owns the live region layer behind the home page. Standalone menu tests keep the old layout.
var region_home: bool = false
var region_provider: Callable
var _has_city: bool = false
var _page_fade: Tween
var _page: String = "home"
var _sample_preview: Texture2D
var _settings_section: String = "Interface"
var _applying_note: Label
var _applying: bool = false
const SETTINGS_SECTIONS: Array[String] = ["Display", "Interface", "Audio", "Controls", "Gameplay"]
var _controls_from_settings: bool = false
var _settings_pages: Dictionary = {}
var _settings_buttons: Dictionary = {}

var _seed: int = 42
var _map_size: int = 256
var _city_name: String = ""


func _init() -> void:
	_build_ui()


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


func show_new_on_plot(plot_id: int, plot_name: String) -> void:
	_seed = randi_range(1, 999999)
	_city_name = plot_name
	new_city_plot = plot_id
	_region_mode = true
	new_city_own_land = false
	new_city_land = ""
	new_city_options = CityOptions.DEFAULTS.duplicate()
	new_city_options["computer_towns"] = _active_region().computer_towns
	_open("new")


func _active_region() -> RegionMap:
	return region_provider.call() as RegionMap if region_provider.is_valid() else RegionMap.load_or_create(WorldHost.DEFAULT_REGION_SEED)


func show_settings() -> void:
	if not is_open():
		_is_start = false
	_open("settings")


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
			_open("settings" if _page == "music" or _page == "credits" or (_page == "controls" and _controls_from_settings) else ("new" if _page == "samples" else "home"))
		elif not _is_start:
			close()
		get_viewport().set_input_as_handled()


func _open(page: String) -> void:
	if page == "controls":
		_controls_from_settings = _page == "settings"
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
	_shade.color = Color(0.03, 0.03, 0.02, 0.45)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_shade)

	_panel = PanelContainer.new()
	var glass: StyleBoxFlat = UiTheme.window_box(16)
	glass.set_content_margin_all(24.0)
	_panel.add_theme_stylebox_override("panel", glass)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_root.add_child(_panel)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 8)
	_panel.add_child(_body)
	UiTheme.apply_frost(_panel, UiTheme.RADIUS_PANEL, true)


func _show_page(page: String) -> void:
	var changed: bool = _page != page
	_page = page
	var map_home: bool = region_home and _is_start and page == "home"
	var settings_page: bool = page == "settings"
	var premium_page: bool = page in ["load", "checkpoints", "music"]
	var metrics: Dictionary = UiTheme.premium_metrics(_root.size)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE if map_home else Control.MOUSE_FILTER_STOP
	_shade.visible = not map_home
	# The approved region home uses a compact left card; other pages retain their layout.
	# Both home pages are floating cards, as tall as their contents.
	var card_home: bool = page == "home"
	var inset: float = float(metrics["outer"]) if card_home or premium_page else PAGE_INSET
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT if card_home else (Control.PRESET_CENTER if settings_page else Control.PRESET_LEFT_WIDE))
	var glass: StyleBoxFlat = UiTheme.window_box(16)
	glass.set_content_margin_all(float(metrics["padding"]))
	_panel.add_theme_stylebox_override("panel", glass)
	_panel.offset_left = REGION_CARD_INSET if map_home else inset
	_panel.offset_top = 0.0 if card_home else inset
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH if card_home or settings_page else Control.GROW_DIRECTION_END
	_panel.custom_minimum_size.x = REGION_CARD_WIDTH if map_home else minf(float(PAGE_WIDTHS.get(page, 560.0)), _root.size.x - 2.0 * inset) if _root.size.x > 0.0 else float(PAGE_WIDTHS.get(page, 560.0))
	_body.alignment = BoxContainer.ALIGNMENT_CENTER if page == "home" else BoxContainer.ALIGNMENT_BEGIN
	# The home page has many lines, so they stand closer together and all fit on a 768 high screen.
	_body.add_theme_constant_override("separation", 4 if page == "home" else 8)
	if premium_page:
		_body.add_theme_constant_override("separation", UiTheme.ROW_GAP)
	for child: Node in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	match page:
		"new":
			_build_new_page()
		"samples":
			_build_samples_page()
		"options":
			_build_options_page()
		"load":
			_build_load_page()
		"checkpoints":
			_build_checkpoints_page()
		"settings":
			_build_settings_page()
		"controls":
			_build_controls_page()
		"music":
			_build_music_page()
		"credits":
			_build_credits_page()
		"regions":
			_build_regions_page()
		"help":
			_build_help_page()
		"mods":
			_build_mods_page()
		"ai":
			_build_ai_page()
		_:
			if map_home:
				_build_region_home_page()
			else:
				_build_home_page()
	if not _message.is_empty():
		var note: Label = UiTheme.label(_message, 14, UiTheme.TEXT if premium_page else UiTheme.WARN)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_body.add_child(note)
	# Once the old page is out, the panel shrinks to what the new one needs.
	if settings_page:
		_center_settings_page.call_deferred()
	else:
		_panel.set_deferred("offset_right", REGION_CARD_INSET + REGION_CARD_WIDTH if map_home else inset)
		_panel.set_deferred("offset_bottom", 0.0 if card_home else -inset)
	if changed and is_inside_tree():
		if _page_fade != null:
			_page_fade.kill()
		_body.modulate.a = 0.68
		_page_fade = create_tween()
		_page_fade.tween_property(_body, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var first: Control = _keyboard_controls(_body)
	if first != null and first.is_inside_tree():
		var focus_first: Callable = func() -> void:
			if is_instance_valid(first) and first.is_visible_in_tree():
				first.grab_focus()
		focus_first.call_deferred()


## Rebuilt pages, including nested music and option controls, are traversable
## using Tab/Shift-Tab. Scrolled controls follow their keyboard focus.
func _keyboard_controls(node: Node) -> Control:
	var first: Control = null
	if node is ScrollContainer:
		(node as ScrollContainer).follow_focus = true
	if node is BaseButton or node is LineEdit or node is Slider:
		var control: Control = node as Control
		UiTheme.enable_keyboard(control)
		if control.visible and (not node is BaseButton or not (node as BaseButton).disabled):
			first = control
	for child: Node in node.get_children():
		var nested: Control = _keyboard_controls(child)
		if first == null and nested != null:
			first = nested
	return first


## The approved title layout: a compact left card, real sample cities and direct actions.
## Do not invent cities or population figures from the illustrative mock-up.
func _build_region_home_page() -> void:
	var card: VBoxContainer = VBoxContainer.new()
	card.add_theme_constant_override("separation", 8)
	_body.add_child(card)
	_brand(card, HORIZONTAL_ALIGNMENT_CENTER)
	var region_label: Label = _caption("REGION SELECT · " + ("MUMBAI" if _active_region().land_version == RegionLand.MUMBAI_VERSION else "REGION MAP"))
	region_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(region_label)
	card.add_child(HSeparator.new())
	if FileAccess.file_exists(SaveFiles.RESIDENTIAL_SAMPLE):
		card.add_child(_caption("SAMPLE CITIES"))
		var sample: Button = _region_action(card, "Alder Vale", func() -> void: load_city_requested.emit(SaveFiles.RESIDENTIAL_SAMPLE))
		sample.tooltip_text = "Play Alder Vale (sample city)"
		if _sample_preview == null:
			var plan: PackedByteArray = RegionMap.plan_from_saved_data(SaveLoad.read_city_data(SaveFiles.RESIDENTIAL_SAMPLE))
			if plan.size() == RegionMap.PLAN_SIZE * RegionMap.PLAN_SIZE:
				_sample_preview = RegionScreen._plan_texture(plan)
		if _sample_preview != null:
			sample.icon = _sample_preview
			sample.expand_icon = true
			sample.add_theme_constant_override("icon_max_width", 64)
		sample.alignment = HORIZONTAL_ALIGNMENT_LEFT
		sample.custom_minimum_size.y = 60
		card.add_child(HSeparator.new())
	if _has_city:
		var resume: Button = _region_action(card, "Continue " + _playing_name(), close)
		resume.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		resume.tooltip_text = "Continue " + _playing_name()
	elif older_city != "":
		var older: Button = _region_action(card, "Continue " + older_city, func() -> void: load_city_requested.emit(SaveFiles.path_for(older_city)))
		older.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		older.tooltip_text = "Continue " + older_city
	UiTheme.premium_button(_region_action(card, "New City", _open_new_city), "primary")
	_region_action(card, "Load City", func() -> void: _open("load"))
	_region_action(card, "Choose region", func() -> void: _open("regions"))
	if _active_region().layout != "mumbai":
		_region_action(card, "New random map", func() -> void: random_map_requested.emit())
	_region_action(card, "Settings", func() -> void: _open("settings"))
	_region_action(card, "Quit", func() -> void: quit_requested.emit())
	var more: MenuButton = MenuButton.new()
	more.text = "More"
	more.custom_minimum_size = Vector2(76, 38)
	card.add_child(more)
	var popup: PopupMenu = more.get_popup()
	var pages: Array = ["mods", "help", "controls"] if not FeatureAvailability.AI_PLAYER_MENU_VISIBLE else ["mods", "ai", "help", "controls"]
	var labels: Array = ["Mods", "Help", "Controls"] if not FeatureAvailability.AI_PLAYER_MENU_VISIBLE else ["Mods", "AI Player", "Help", "Controls"]
	for i: int in range(pages.size()):
		popup.add_item(labels[i], i)
	popup.id_pressed.connect(func(id: int) -> void: _open(pages[id]))
	card.add_child(_caption("Version " + CrashLog.version()))
	if crashed_last_time:
		var crash: Label = _note("The game did not close properly last time. Your last saved city is safe.")
		card.add_child(crash)
		_region_action(card, "Show the report", CrashLog.open_folder)


## The game's name: capitals with a little air between the letters, as the approved look asks.
func _brand(parent: Container, align: HorizontalAlignment) -> void:
	var metrics: Dictionary = UiTheme.metrics_for_window()
	var size: int = int(metrics["title"])
	var names: VBoxContainer = VBoxContainer.new()
	names.add_theme_constant_override("separation", 0)
	parent.add_child(names)
	for line: Array in [["SYNCITY", size, float(metrics["title_tracking"]), UiTheme.TEXT], ["UNLIMITED", int(metrics["section"]), 0.34, UiTheme.MUTED]]:
		var label: Label = UiTheme.label(str(line[0]), int(line[1]), line[3] as Color)
		var face: FontVariation = FontVariation.new()
		face.base_font = WheelStyle.title_font()
		face.spacing_glyph = roundi(float(line[1]) * float(line[2]))
		label.add_theme_font_override("font", face)
		label.horizontal_alignment = align
		names.add_child(label)


func _caption(text: String) -> Label:
	return UiTheme.label(text, int(UiTheme.metrics_for_window()["caption"]), UiTheme.MUTED)


func _region_action(bar: BoxContainer, title: String, action: Callable) -> Button:
	var b: Button = UiTheme.button(title, action)
	b.custom_minimum_size = Vector2(0, 40)
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bar.add_child(b)
	return b


func _open_new_city() -> void:
	_seed = randi_range(1, 999999)
	_city_name = CITY_NAMES[randi() % CITY_NAMES.size()]
	new_city_climate = ""
	new_city_funds = -1
	_start_profile = ""
	_start_challenge = "custom"
	_advanced_new = false
	new_city_options = CityOptions.DEFAULTS.duplicate()
	new_city_options["computer_towns"] = _active_region().computer_towns
	_open("new")


func _build_home_page() -> void:
	_brand(_body, HORIZONTAL_ALIGNMENT_LEFT)
	_body.add_child(HSeparator.new())
	if not _is_start:
		_big_button("Back to " + _playing_name(), close, true)
		_big_button("Return to Region", func() -> void: region_requested.emit())
		_big_button("Save City", func() -> void: save_requested.emit())
		_big_button("City Options", func() -> void: _open("options"))
	elif _has_city:
		_big_button("Continue " + _playing_name(), close, true)
	_big_button("New City", _open_new_city, _is_start and not _has_city)
	_big_button("Load City", func() -> void: _open("load"))
	if _is_start and region_home and FileAccess.file_exists(SaveFiles.RESIDENTIAL_SAMPLE):
		_big_button("Play Alder Vale (sample)", func() -> void: load_city_requested.emit(SaveFiles.RESIDENTIAL_SAMPLE))
	if not _is_start:
		_big_button("Photo mode (H)", func() -> void: photo_mode_requested.emit())
		_big_button("Take a Photo", func() -> void: photo_requested.emit())
		_big_button("Cheats", func() -> void:
			close()
			cheats_requested.emit())
	_big_button("Settings", func() -> void: _open("settings"))
	_big_button("Mods", func() -> void: _open("mods"))
	if FeatureAvailability.AI_PLAYER_MENU_VISIBLE:
		_big_button("AI Player", func() -> void: _open("ai"))
	_big_button("Help", func() -> void: _open("help"))
	_big_button("Controls", func() -> void: _open("controls"))
	_big_button("Quit", func() -> void: quit_requested.emit())
	_add_version_and_crash_note()


func _playing_name() -> String:
	return str(city_name.call()) if city_name.is_valid() else "City"


func _add_version_and_crash_note() -> void:
	_body.add_child(HSeparator.new())
	if crashed_last_time and _is_start:
		var note: Label = UiTheme.label("The game didn't close properly last time. Your last saved city is safe. A report is in last_crash.txt.", 13, UiTheme.WARN)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size = Vector2(240, 0)
		_body.add_child(note)
		_body.add_child(UiTheme.button("Show the report", CrashLog.open_folder))
	_body.add_child(_caption("Version " + CrashLog.version()))


## Everything there is to choose stands next to each other: the land, the look and how the city works.
func _build_new_page() -> void:
	_head("New City")
	var page_body: VBoxContainer = _body
	var columns: Array[VBoxContainer] = _columns([1.0, 1.15])
	_body = columns[0]
	_body.add_child(UiTheme.label("Starting city", 16))
	var profiles: Array[Dictionary] = StartingCities.all()
	var profile_btn: OptionButton = OptionButton.new()
	profile_btn.name = "StartProfile"
	profile_btn.add_item("Custom start")
	for profile: Dictionary in profiles:
		profile_btn.add_item("%s • %s" % [str(profile["name"]), str(profile["difficulty"]).capitalize()])
		if str(profile["id"]) == _start_profile:
			profile_btn.select(profile_btn.item_count - 1)
	_body.add_child(profile_btn)
	_body.add_child(UiTheme.label("City name", 16))
	var name_edit: LineEdit = LineEdit.new()
	name_edit.name = "CityName"
	name_edit.text = _city_name
	name_edit.max_length = 24
	name_edit.placeholder_text = "City name"
	name_edit.tooltip_text = "Name used for this city and its saves"
	name_edit.text_changed.connect(func(t: String) -> void: _city_name = t)
	_body.add_child(name_edit)
	var row_funds: HBoxContainer = _row()
	var challenge_col: VBoxContainer = VBoxContainer.new()
	challenge_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_funds.add_child(challenge_col)
	challenge_col.add_child(UiTheme.label("Starting difficulty", 16))
	var challenge_btn: OptionButton = OptionButton.new()
	challenge_btn.name = "StartDifficulty"
	for id: String in StartingCities.CHALLENGE_IDS:
		challenge_btn.add_item(id.capitalize())
	challenge_btn.select(maxi(0, StartingCities.CHALLENGE_IDS.find(_start_challenge)))
	challenge_btn.tooltip_text = "Changes only the starting treasury, not the simulation rules."
	challenge_col.add_child(challenge_btn)
	var funds_col: VBoxContainer = VBoxContainer.new()
	funds_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_funds.add_child(funds_col)
	funds_col.add_child(UiTheme.label("Starting money", 16))
	var funds: SpinBox = SpinBox.new()
	funds.name = "StartMoney"
	funds.min_value = 0
	funds.max_value = 1000000
	funds.step = 1000
	funds.prefix = "$"
	funds.value = new_city_funds if new_city_funds >= 0 else StartingCities.default_funds()
	funds_col.add_child(funds)
	_body.add_child(_note("Difficulty sets starting money only. All simulation rules stay the same."))
	_body.add_child(UiTheme.label("Climate", 16))
	var climate_btn: OptionButton = OptionButton.new()
	climate_btn.name = "StartClimate"
	for id: String in StartingCities.CLIMATE_IDS:
		climate_btn.add_item("Automatic (map climate)" if id.is_empty() else id.capitalize())
	climate_btn.select(maxi(0, StartingCities.CLIMATE_IDS.find(new_city_climate)))
	_body.add_child(climate_btn)
	_body.add_child(UiTheme.label("Map", 16))
	var region: RegionMap = _active_region()
	var land: RegionLand = RegionLand.new(region.seed_value, region.land_version)
	var free_ids: Array[int] = []
	for want: String in ["free", "town"]:
		for pl: Dictionary in region.plots:
			if str(pl["status"]) == want and (pl["rect"] as Rect2i).has_area():
				free_ids.append(int(pl["id"]))
	var mode_btn: OptionButton = OptionButton.new()
	mode_btn.name = "StartMapMode"
	mode_btn.add_item("Land in the region")
	mode_btn.tooltip_text = "Choose regional land for neighbours and trade, or start on a separate map"
	mode_btn.add_item("Random land on its own")
	mode_btn.add_item("Shape my own land first")
	mode_btn.add_item("Mumbai (real map)")
	mode_btn.selected = 2 if new_city_own_land else (3 if new_city_land == "mumbai" else (0 if new_city_plot >= 0 or (free_ids.size() > 0 and _region_mode) else 1))
	mode_btn.set_item_disabled(0, free_ids.is_empty())
	_body.add_child(mode_btn)
	var plot_btn: OptionButton = OptionButton.new()
	# With no plot picked on the map, offer the driest one: the first in the list is open sea.
	var driest: int = -1
	var driest_share: float = -1.0
	for id: int in free_ids:
		var dims: Vector2i = region.plot_dims(id)
		var share: float = land.buildable_share(region.plot_origin(id), dims)
		var town: String = ", has a small town" if str(region.plots[id]["status"]) == "town" else ""
		var caption: String = "%s · %d%% buildable" % [str(region.plots[id]["name"]), roundi(share * 100.0)]
		plot_btn.add_item(caption, id)
		plot_btn.set_item_tooltip(plot_btn.item_count - 1, "%d × %d tiles%s" % [dims.x, dims.y, town])
		if str(region.plots[id]["status"]) == "free" and share > driest_share:
			driest = id
			driest_share = share
	if free_ids.has(new_city_plot):
		plot_btn.selected = free_ids.find(new_city_plot)
	elif driest >= 0:
		plot_btn.selected = free_ids.find(driest)
	_body.add_child(plot_btn)
	var type_btn: OptionButton = OptionButton.new()
	type_btn.name = "StartMapType"
	type_btn.add_item("Surprise me")
	for id: String in LandGen.TYPES:
		type_btn.add_item(str(LandGen.NAMES[id]))
	type_btn.selected = LandGen.TYPES.find(new_city_land) + 1
	_body.add_child(type_btn)
	var picture: TextureRect = TextureRect.new()
	picture.name = "StartMapPicture"
	picture.custom_minimum_size = Vector2(0, 290)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var legend: Label = _note("")
	var selected_profile: Dictionary = StartingCities.find(_start_profile)
	var profile_note: Label = _note(_start_profile_note(selected_profile) if not selected_profile.is_empty() else "")
	var row: HBoxContainer = _row()
	var other_btn: Button = UiTheme.button("Show Other Land", func() -> void:
		_seed = randi_range(1, 999999)
		picture.texture = make_map_picture(_seed, _map_size, new_city_land)
		climate_btn.set_item_text(0, "Automatic (%s)" % LandGen.climate_for_type(new_city_land, _seed).capitalize()))
	row.add_child(other_btn)
	var size_btn: OptionButton = OptionButton.new()
	size_btn.name = "StartMapSize"
	for tiles: int in MAP_SIZES.keys():
		size_btn.add_item(str(MAP_SIZES[tiles]), tiles)
	size_btn.selected = maxi(0, size_btn.get_item_index(_map_size))
	size_btn.item_selected.connect(func(_i: int) -> void:
		_map_size = size_btn.get_selected_id()
		picture.texture = make_flat_picture() if new_city_own_land else make_map_picture(_seed, _map_size, new_city_land))
	row.add_child(size_btn)
	var refresh_land: Callable = func() -> void:
		var in_region: bool = mode_btn.selected == 0 and not free_ids.is_empty()
		var real: bool = mode_btn.selected == 3
		var random: bool = not in_region and not real and mode_btn.selected != 2
		_region_mode = in_region
		new_city_own_land = mode_btn.selected == 2
		new_city_land = "mumbai" if real else (LandGen.TYPES[type_btn.selected - 1] if type_btn.selected > 0 else "")
		plot_btn.visible = in_region
		type_btn.visible = random
		row.visible = random or mode_btn.selected == 2
		other_btn.visible = random
		picture.visible = true
		legend.text = "You start with flat, dry land. Raise hills, dig rivers and lakes and plant forests for free, then build." if new_city_own_land else "Blue shows water. Dark green shows higher ground."
		if real:
			legend.text = "All of Mumbai island at about 1:6. Produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved. The organisations in charge of the Copernicus programme do not incur any liability for any use of the data."
		if in_region:
			new_city_plot = plot_btn.get_selected_id()
			picture.texture = make_plot_picture(land, region.plot_origin(new_city_plot), region.plot_dims(new_city_plot))
		else:
			new_city_plot = -1
			picture.texture = make_flat_picture() if new_city_own_land else make_map_picture(_seed, _map_size, new_city_land)
		var auto_climate: String = RegionLand.climate_for_seed(_active_region().seed_value) if in_region else ("temperate" if new_city_own_land else LandGen.climate_for_type(new_city_land, _seed))
		climate_btn.set_item_text(0, "Automatic (%s)" % auto_climate.capitalize())
	var clear_profile: Callable = func() -> void:
		_start_profile = ""
		profile_btn.select(0)
		profile_note.text = ""
		profile_note.visible = false
	challenge_btn.item_selected.connect(func(i: int) -> void:
		clear_profile.call()
		_start_challenge = StartingCities.CHALLENGE_IDS[i]
		if i != 0:
			new_city_funds = StartingCities.challenge_funds(_start_challenge)
			funds.set_value_no_signal(new_city_funds))
	funds.value_changed.connect(func(value: float) -> void:
		clear_profile.call()
		_start_challenge = "custom"
		challenge_btn.select(0)
		new_city_funds = roundi(value))
	climate_btn.item_selected.connect(func(i: int) -> void:
		clear_profile.call()
		new_city_climate = StartingCities.CLIMATE_IDS[i])
	profile_btn.item_selected.connect(func(i: int) -> void:
		if i == 0:
			clear_profile.call()
			return
		var profile: Dictionary = profiles[i - 1]
		_start_profile = str(profile["id"])
		_start_challenge = str(profile["difficulty"])
		_city_name = str(profile["name"])
		name_edit.text = _city_name
		new_city_funds = int(profile["starting_money"])
		funds.set_value_no_signal(new_city_funds)
		challenge_btn.select(StartingCities.CHALLENGE_IDS.find(_start_challenge))
		new_city_climate = StartingCities.climate_id(profile)
		climate_btn.select(StartingCities.CLIMATE_IDS.find(new_city_climate))
		mode_btn.select(1)
		type_btn.select(LandGen.TYPES.find(StartingCities.land_type(profile)) + 1)
		profile_note.visible = true
		profile_note.text = _start_profile_note(profile)
		refresh_land.call())
	type_btn.item_selected.connect(func(_i: int) -> void:
		clear_profile.call()
		refresh_land.call())
	mode_btn.item_selected.connect(func(i: int) -> void:
		clear_profile.call()
		refresh_land.call()
		# Mumbai starts in the Indian style, with its auto-rickshaws. The player can still pick another look.
		if i == 3 and new_city_theme == CityThemes.CLASSIC:
			new_city_theme = "indian"
			_show_page.call_deferred("new"))
	plot_btn.item_selected.connect(func(_i: int) -> void:
		clear_profile.call()
		refresh_land.call())
	refresh_land.call()
	_body = columns[1]
	_body.add_child(UiTheme.label("Map preview", 18))
	_body.add_child(picture)
	_body.add_child(legend)
	profile_note.visible = not _start_profile.is_empty()
	_body.add_child(profile_note)
	var advanced: VBoxContainer = VBoxContainer.new()
	var expand: Button = UiTheme.button("More options: city look and rules", func() -> void:
		_advanced_new = not _advanced_new
		advanced.visible = _advanced_new)
	_body.add_child(expand)
	advanced.visible = _advanced_new
	_body.add_child(advanced)
	_body = advanced
	_body.add_child(UiTheme.label("Look of the city", 16))
	_body.add_child(_note("You can change it any time, also for one district."))
	_build_look_list()
	_body.add_child(UiTheme.label("How the city works", 16))
	_body.add_child(_note("You can change these any time in the menu."))
	var rows: OptionRows = OptionRows.new()
	rows.setup(new_city_options)
	rows.changed.connect(func(key: String, value: Variant) -> void: new_city_options[key] = value)
	_body.add_child(rows)
	_body = page_body
	_gap(4)
	var actions: HBoxContainer = _row()
	var start: Button = UiTheme.button("Start Building", func() -> void:
		funds.apply()
		new_city_requested.emit(_seed, _map_size, _city_name))
	start.custom_minimum_size = Vector2(240, 44)
	start.add_theme_font_override("font", UiTheme.FONT_BOLD)
	UiTheme.premium_button(start, "primary")
	actions.add_child(start)
	var samples: Button = UiTheme.button("Play a ready-built sample city", func() -> void: _open("samples"))
	samples.name = "SampleCities"
	actions.add_child(samples)


## Do not advertise the profile's unimplemented special rule or trade partners.
static func _start_profile_note(profile: Dictionary) -> String:
	return "%s start • %s terrain generator • %s climate. Applies starting funds, map and climate only." % [str(profile["difficulty"]).capitalize(), LandGen.NAMES[StartingCities.land_type(profile)], StartingCities.climate_id(profile).capitalize()]


## One line for each look, with what it is in words.
func _build_look_list() -> void:
	var ids: Array[String] = [CityThemes.CLASSIC]
	ids.append_array(CityThemes.ORDER)
	var buttons: Array[Button] = []
	for id: String in ids:
		var b: Button = UiTheme.button("", func() -> void:
			new_city_theme = id
			_paint_looks(ids, buttons))
		b.toggle_mode = true
		b.set_meta("label", CityThemes.theme_name(id))
		b.custom_minimum_size = Vector2(0, 65)
		b.tooltip_text = CityThemes.theme_text(id)
		var words: VBoxContainer = VBoxContainer.new()
		words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
		words.offset_left = 10.0
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.add_theme_constant_override("separation", -2)
		for text: String in [CityThemes.theme_name(id), CityThemes.theme_text(id)] as Array[String]:
			var line: Label = UiTheme.label(text, 14 if words.get_child_count() == 0 else 13)
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			line.max_lines_visible = 2
			line.custom_minimum_size = Vector2(0, 0 if words.get_child_count() == 0 else 34)
			line.add_theme_constant_override("line_spacing", -1)
			line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			words.add_child(line)
		b.add_child(words)
		_body.add_child(b)
		buttons.append(b)
	_paint_looks(ids, buttons)


func _paint_looks(ids: Array[String], buttons: Array[Button]) -> void:
	for i: int in range(buttons.size()):
		var on: bool = ids[i] == new_city_theme
		buttons[i].set_pressed_no_signal(on)
		var words: Node = buttons[i].get_child(0)
		(words.get_child(0) as Label).add_theme_color_override("font_color", UiTheme.ON_PICKED if on else UiTheme.TEXT)
		(words.get_child(1) as Label).add_theme_color_override("font_color", Color(UiTheme.ON_PICKED, 0.75) if on else UiTheme.MUTED)


## The same options for the city that is open. Every change counts at once.
func _build_options_page() -> void:
	_head("City Options")
	_body.add_child(UiTheme.label("They count at once, for this city.", 14, UiTheme.MUTED))
	var rows: OptionRows = OptionRows.new()
	rows.setup(city_options.call() as Dictionary)
	rows.changed.connect(func(key: String, value: Variant) -> void: city_option_changed.emit(key, value))
	_body.add_child(rows)


## Bundled city saves have already grown through the simulation. Read the real
## save header for the choices; opening them follows the normal load path.
func _build_samples_page() -> void:
	_head("Sample Cities", "new")
	_body.add_child(_note("Play an established city instead of starting from empty land. Your own saved cities are kept."))
	for size_label: String in SaveFiles.SAMPLE_CITIES:
		var path: String = str(SaveFiles.SAMPLE_CITIES[size_label])
		var header: Dictionary = SaveLoad.read_header(path)
		if header.is_empty():
			_body.add_child(_note(size_label + " sample is unavailable"))
			continue
		var caption: String = "%s — %s" % [size_label, str(header.get("name", "City"))]
		var button: Button = UiTheme.button(caption, func() -> void: load_city_requested.emit(path))
		button.name = "Sample" + size_label
		_body.add_child(button)
		_body.add_child(_note("%s people  ·  %s  ·  Month %d" % [UiTheme.number(int(header.get("population", 0))), UiTheme.money(int(header.get("funds", 0))), int(header.get("month", 0))]))


## The region chooser: a picture, a name, one plain sentence and how hard it is for each landscape, then the regions the
## player has already founded cities in.
func _build_regions_page() -> void:
	_head("Choose a region", "home", int(UiTheme.premium_metrics(_root.size)["panel_title"]))
	_body.add_child(_note("Each region is a different landscape. Your cities stay in the region where you founded them."))
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "RegionList"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(scroll)
	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", UiTheme.ROW_GAP)
	scroll.add_child(box)
	var saved: Array[Dictionary] = RegionCatalog.saved_list()
	var saved_seeds: Dictionary = {}
	for s: Dictionary in saved:
		saved_seeds[int(s["seed"])] = true
	for e: Dictionary in RegionCatalog.ENTRIES:
		var seed_value: int = int(e["seed"])
		var opened_before: bool = saved_seeds.has(seed_value)
		var label: String = "New random region" if seed_value == 0 else ("Open region" if opened_before else "Start here")
		_region_card(box, str(e["id"]), str(e["name"]), str(e["line"]), int(e["difficulty"]), ("PLANNING · " + str(e["planning"])) if e.has("planning") else "", label, func() -> void: _choose_region(seed_value))
	box.add_child(HSeparator.new())
	box.add_child(_caption("HAND-MADE REGIONS"))
	box.add_child(_note("Six ready-planned cities each, with roads and zones already laid out on flat land. Pick a city to start it."))
	for pack_id: String in RegionPacks.IDS:
		_pack_card(box, pack_id)
	if not saved.is_empty():
		box.add_child(HSeparator.new())
		box.add_child(_caption("YOUR SAVED REGIONS"))
		for s: Dictionary in saved:
			var seed_value: int = int(s["seed"])
			var cities: int = int(s["cities"])
			_region_card(box, str(s["picture"]), str(s["name"]), "%d %s founded here." % [cities, "city" if cities == 1 else "cities"], 0, str(s["note"]), "Open", func() -> void: _choose_region(seed_value))


func _pack_card(parent: Container, pack_id: String) -> void:
	var pack: Dictionary = RegionPacks.load_pack(pack_id)
	if pack.is_empty():
		return
	var card: PanelContainer = PanelContainer.new()
	card.name = "PackCard_" + pack_id
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	card.add_child(col)
	col.add_child(UiTheme.label(str(pack.get("region_name", pack_id)), int(UiTheme.metrics_for_window()["panel_title"]), UiTheme.TEXT))
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	col.add_child(grid)
	for c_v: Variant in pack.get("cities", []) as Array:
		var c: Dictionary = c_v as Dictionary
		var city_id: String = str(c["id"])
		var b: Button = UiTheme.button(str(c["name"]), func() -> void: _choose_pack_city(pack_id, city_id))
		b.name = "PackCity_%s_%s" % [pack_id, city_id]
		b.tooltip_text = "%s, planned for about %s people" % [str(c.get("role", "")).replace("_", " "), UiTheme.number(int(c.get("population", 0)))]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(b)
	parent.add_child(card)


func _choose_pack_city(pack_id: String, city_id: String) -> void:
	_open("home")
	pack_city_requested.emit(pack_id, city_id)


func _choose_region(seed_value: int) -> void:
	_open("home")
	if seed_value == 0:
		random_map_requested.emit()
	else:
		region_chosen.emit(seed_value)


func _region_card(parent: Container, picture: String, title: String, line: String, difficulty: int, note: String, action_text: String, action: Callable) -> void:
	var card: PanelContainer = PanelContainer.new()
	card.name = "RegionCard_" + picture
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	var art: TextureRect = TextureRect.new()
	art.custom_minimum_size = Vector2(96, 96)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var path: String = "res://assets/regions/%s.png" % picture
	if ResourceLoader.exists(path):
		art.texture = load(path) as Texture2D
	row.add_child(art)
	var words: VBoxContainer = VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 2)
	row.add_child(words)
	words.add_child(UiTheme.label(title, int(UiTheme.metrics_for_window()["panel_title"]), UiTheme.TEXT))
	if difficulty > 0:
		words.add_child(_caption("DIFFICULTY · " + RegionCatalog.difficulty_word(difficulty).to_upper()))
	var sentence: Label = _note(line)
	words.add_child(sentence)
	if note != "":
		words.add_child(_note(note))
	var go: Button = UiTheme.button(action_text, action)
	go.custom_minimum_size = Vector2(130, 34)
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiTheme.premium_button(go, "primary")
	row.add_child(go)
	parent.add_child(card)


func _build_load_page() -> void:
	_head("Load City" if _is_start else "Save and Load City", "home", int(UiTheme.premium_metrics(_root.size)["panel_title"]))
	if not _is_start:
		if current_save_info.is_valid():
			var current: Dictionary = current_save_info.call()
			_save_card(_body, current, "Current: " + str(current.get("name", _playing_name())), "Save City", func() -> void: save_requested.emit())
		else:
			_big_button("Save City", func() -> void: save_requested.emit())
		_add_named_save_row()
		_big_button("Checkpoints of this city", func() -> void: _open("checkpoints"))
	if FileAccess.file_exists(SaveFiles.RESIDENTIAL_SAMPLE):
		_big_button("Open Alder Vale (sample city)", func() -> void: load_city_requested.emit(SaveFiles.RESIDENTIAL_SAMPLE))
	var entries: Array[Dictionary] = SaveFiles.list()
	_body.add_child(_note("The last %d automatic copies of each city are kept separately from your named saves." % SaveFiles.AUTOSAVE_HISTORY_KEPT))
	if entries.is_empty():
		_body.add_child(UiTheme.label("No saved cities yet.", 15, UiTheme.MUTED))
		return
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(scroll)
	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", UiTheme.ROW_GAP)
	scroll.add_child(box)
	for entry: Dictionary in entries:
		var path: String = str(entry["path"])
		var title: String = str(entry.get("name", "City")) + (" (auto)" if bool(entry["is_auto"]) else "")
		if entry.has("slot"):
			title = "%s · %s" % [entry["slot"], title]
		_save_card(box, entry, title, "Load", func() -> void: load_city_requested.emit(path), "load")


func _add_named_save_row() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTheme.ROW_GAP)
	_body.add_child(row)
	var slot: LineEdit = LineEdit.new()
	slot.name = "SaveSlotName"
	slot.placeholder_text = "Name for this save"
	slot.max_length = SaveFiles.SLOT_NAME_LIMIT
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slot)
	var save: Button = UiTheme.button("Save named copy", func() -> void:
		named_save_requested.emit(slot.text.strip_edges()))
	save.name = "SaveNamedCopy"
	save.disabled = true
	save.tooltip_text = "Enter a save name using valid filename characters"
	UiTheme.premium_button(save, "primary")
	save.focus_mode = Control.FOCUS_ALL
	row.add_child(save)
	slot.text_changed.connect(func(value: String) -> void:
		save.disabled = SaveFiles.named_path(value).is_empty()
		save.tooltip_text = "Keep a snapshot under this name" if not save.disabled else "Enter a save name using valid filename characters")
	slot.text_submitted.connect(func(_value: String) -> void:
		if not save.disabled:
			save.pressed.emit())


## The actual saved map, not a generic picture. Older files have no thumbnail
## and deliberately show that fact instead of presenting an unrelated city.
func _save_card(parent: VBoxContainer, entry: Dictionary, title: String, action: String, callback: Callable, remove_page: String = "") -> void:
	var panel: PanelContainer = PanelContainer.new()
	var surface: StyleBoxFlat = UiTheme.box(UiTheme.WELL, UiTheme.RADIUS_BUTTON, 0)
	surface.set_content_margin_all(UiTheme.ROW_GAP)
	panel.add_theme_stylebox_override("panel", surface)
	parent.add_child(panel)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTheme.ROW_GAP)
	panel.add_child(row)
	var picture: TextureRect = TextureRect.new()
	picture.custom_minimum_size = Vector2(88, 72)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.tooltip_text = "Map of this city"
	var png: PackedByteArray = entry.get("thumbnail", PackedByteArray())
	var image: Image = Image.new()
	if not png.is_empty() and image.load_png_from_buffer(png) == OK:
		picture.texture = ImageTexture.create_from_image(image)
		row.add_child(picture)
	else:
		var missing: Label = UiTheme.label("No map\npicture", 12, UiTheme.MUTED)
		missing.custom_minimum_size = picture.custom_minimum_size
		missing.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		missing.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(missing)
		picture.free()
	var words: VBoxContainer = VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(words)
	var name_label: Label = UiTheme.label(title, 16)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.tooltip_text = title
	words.add_child(name_label)
	var details: String = _local_time(float(entry.get("saved_at", 0.0)))
	if entry.has("population"):
		var stats: Label = UiTheme.label("%s people  ·  %s" % [UiTheme.number(int(entry["population"])), UiTheme.money(int(entry["funds"]))], UiTheme.FONT_BODY)
		stats.theme_type_variation = &"PremiumNumbers"
		words.add_child(stats)
		details = "%s  ·  %s" % [UiTheme.date_text(int(entry.get("month", 0))), details]
	var date: Label = UiTheme.label(details, UiTheme.FONT_TINY, UiTheme.MUTED)
	date.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(date)
	var actions: VBoxContainer = VBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(actions)
	var main_action: Button = UiTheme.button(action, callback, action + " " + title)
	UiTheme.enable_keyboard(main_action)
	actions.add_child(main_action)
	if not remove_page.is_empty():
		var remove: Button = UiTheme.button("Delete", func() -> void: _confirm_delete_save(str(entry["path"]), title, remove_page), "Delete " + title)
		UiTheme.enable_keyboard(remove)
		actions.add_child(remove)


func _confirm_delete_save(path: String, title: String, page: String) -> void:
	var dialog: ConfirmationDialog = ConfirmationDialog.new()
	dialog.title = "Delete saved city?"
	dialog.dialog_text = "Delete %s? This saved copy cannot be restored." % title
	dialog.ok_button_text = "Delete"
	dialog.cancel_button_text = "Cancel"
	dialog.theme = UiTheme.get_theme()
	add_child(dialog)
	dialog.confirmed.connect(func() -> void:
		var error: Error = DirAccess.remove_absolute(path)
		dialog.hide()
		dialog.queue_free()
		_open(page)
		if error != OK:
			show_message("Could not delete this saved copy."))
	var dismiss: Callable = func() -> void:
		dialog.hide()
		dialog.queue_free()
	dialog.canceled.connect(dismiss)
	dialog.close_requested.connect(dismiss)
	dialog.popup_centered(Vector2i(440, 0))


## Moments of the city being played that can be gone back to.
func _build_checkpoints_page() -> void:
	_head("Checkpoints", "load", int(UiTheme.premium_metrics(_root.size)["panel_title"]))
	_body.add_child(_note("Keep this moment before a big change. The game also keeps one every 10 minutes of play, the last %d of them." % SaveFiles.HISTORY_KEPT))
	var name_edit: LineEdit = LineEdit.new()
	name_edit.placeholder_text = "A name, for example: before the new highway"
	name_edit.max_length = 60
	_body.add_child(name_edit)
	_big_button("Keep this moment", func() -> void: checkpoint_requested.emit(name_edit.text), true)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(scroll)
	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	var entries: Array[Dictionary] = SaveFiles.checkpoints(_playing_name())
	if entries.is_empty():
		box.add_child(_note("Nothing kept yet."))
	for entry: Dictionary in entries:
		var path: String = str(entry["path"])
		var title: String = str(entry.get("name", "City")) + (" (kept by the game)" if bool(entry["is_auto"]) else "")
		_save_card(box, entry, title, "Load", func() -> void: load_city_requested.emit(path), "checkpoints")


## Whose work is in the game and the licences that have to travel with it.
func _build_credits_page() -> void:
	_head("Credits and licences")
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(scroll)
	var words: Label = UiTheme.label(Licences.text(), 13, UiTheme.MUTED)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(words)


func set_applying(on: bool) -> void:
	if _applying == on:
		return
	_applying = on
	if is_instance_valid(_applying_note):
		_applying_note.text = "Applying…" if on else ""
		_applying_note.visible = on


func _build_settings_page() -> void:
	_update_support_surface()
	var header: HBoxContainer = _row()
	var back: Button = UiTheme.icon_button("back", "Back", func() -> void: _open("home"), "Back (Esc)")
	back.custom_minimum_size = Vector2(36, 36)
	header.add_child(back)
	var title: Label = UiTheme.label("Settings", 26)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_settings: Button = UiTheme.close_button(func() -> void:
		if _is_start:
			_open("home")
		else:
			close())
	header.add_child(close_settings)
	WheelStyle.band_header(header, title, close_settings)
	(back.get_child(0) as ToolIcon).set_tint(WheelStyle.on_accent())
	_gap(2.0)
	_applying_note = UiTheme.label("Applying…", 13, UiTheme.WARN)
	_applying_note.visible = _applying
	_body.add_child(_applying_note)
	if not _root.resized.is_connected(_center_settings_page):
		_root.resized.connect(_center_settings_page, CONNECT_DEFERRED)
	var page_body: VBoxContainer = _body
	var split: HBoxContainer = _row()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 16)
	var sidebar: VBoxContainer = VBoxContainer.new()
	sidebar.custom_minimum_size.x = 164.0
	sidebar.add_theme_constant_override("separation", 8)
	split.add_child(sidebar)
	split.add_child(VSeparator.new())
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	split.add_child(scroll)
	var content: VBoxContainer = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var content_room: MarginContainer = MarginContainer.new()
	content_room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_room.add_theme_constant_override("margin_left", 10)
	content_room.add_theme_constant_override("margin_right", 10)
	content_room.add_theme_constant_override("margin_top", 8)
	content_room.add_child(content)
	scroll.add_child(content_room)
	_settings_pages.clear()
	_settings_buttons.clear()
	for section: String in SETTINGS_SECTIONS:
		var tab: Button = UiTheme.button(section, func() -> void:
			_select_settings_section(section)
			scroll.scroll_vertical = 0)
		tab.name = "SettingsSection" + section
		tab.toggle_mode = true
		tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tab.custom_minimum_size.y = 44.0
		sidebar.add_child(tab)
		_settings_buttons[section] = tab
		var section_page: VBoxContainer = VBoxContainer.new()
		section_page.name = "SettingsPage" + section
		section_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		section_page.add_theme_constant_override("separation", 16)
		content.add_child(section_page)
		_settings_pages[section] = section_page
	_body = _settings_pages["Display"]
	_body.add_child(UiTheme.label("Display settings", 21))
	var graphics_page: GraphicsPage = GraphicsPage.new()
	graphics_page.name = "GraphicsPage"
	_body.add_child(graphics_page)
	graphics_page.setup(settings)
	graphics_page.changed.connect(_commit_settings)
	_check("Lower the detail by itself when the game runs slowly", settings.auto_performance, func(on: bool) -> void: settings.auto_performance = on)
	_body.add_child(UiTheme.label("Time of day", 14, UiTheme.MUTED))
	var tod: OptionButton = _options(TIME_LABELS, maxi(0, TIME_IDS.find(settings.time_of_day_mode)))
	tod.item_selected.connect(func(idx: int) -> void:
		settings.time_of_day_mode = TIME_IDS[idx]
		settings.day_night_enabled = TIME_IDS[idx] == "cycle"
		_commit_settings())
	_body.add_child(UiTheme.button("Speed test: find the best quality for this computer", func() -> void: speed_test_requested.emit()))
	_body.add_child(UiTheme.button("Credits and licences", func() -> void: _open("credits")))
	_body = _settings_pages["Interface"]
	_body.add_child(UiTheme.label("Interface customization", 21))
	var size_row: HBoxContainer = _row()
	var size_label: Label = UiTheme.label("Interface size", 16)
	size_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_row.add_child(size_label)
	var size_group: ButtonGroup = ButtonGroup.new()
	var values: Array[int] = [75, 100, 125]
	var labels: Array[String] = ["Small", "Medium", "Big"]
	var size_choices: Array[Button] = []
	for i: int in range(values.size()):
		var value: int = values[i]
		var pick: Button = UiTheme.button(labels[i], func() -> void:
			settings.ui_scale_percent = value
			_commit_settings())
		pick.name = "InterfaceSize" + labels[i]
		pick.toggle_mode = true
		pick.button_group = size_group
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick.custom_minimum_size.y = 38.0
		UiTheme.enable_keyboard(pick)
		size_row.add_child(pick)
		pick.set_pressed_no_signal(i == (0 if settings.ui_scale_percent < 100 else (1 if settings.ui_scale_percent < 125 else 2)))
		size_choices.append(pick)
	var size_note: Label = UiTheme.label("Changes apply immediately. Big stays within the available window.", 13, UiTheme.MUTED)
	size_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(size_note)
	_body.add_child(UiTheme.button("Reset size to Medium", func() -> void:
		size_choices[1].set_pressed_no_signal(true)
		settings.ui_scale_percent = 100
		_commit_settings()))
	_check("Blue and orange instead of green and red", settings.colour_blind, func(on: bool) -> void: settings.colour_blind = on)
	_body.add_child(UiTheme.label("Menu appearance", 14, UiTheme.MUTED))
	const MENU_MODES: Array[String] = ["auto", "light", "dark"]
	const MENU_LABELS: Array[String] = ["Automatic (follows day/night)", "Light", "Dark"]
	var menu_pick: OptionButton = _options(MENU_LABELS, maxi(0, MENU_MODES.find(settings.menu_colours)))
	menu_pick.name = "PremiumAppearanceChoice"
	menu_pick.item_selected.connect(func(idx: int) -> void:
		settings.menu_colours = MENU_MODES[idx]
		_commit_settings())
	_check("Reduce motion", settings.reduce_motion, func(on: bool) -> void: settings.reduce_motion = on)
	_body = _settings_pages["Audio"]
	_body.add_child(UiTheme.label("Audio settings", 21))
	_check("Sounds", settings.sound, func(on: bool) -> void: settings.sound = on)
	_check("Music", settings.music_on, func(on: bool) -> void: settings.music_on = on)
	_body.add_child(UiTheme.button("Choose the music", func() -> void: _open("music")))
	_slider("Overall", settings.master_volume, func(v: float) -> void: settings.master_volume = v)
	_slider("Music", settings.music_volume, func(v: float) -> void: settings.music_volume = v)
	_slider("Street sounds", settings.ambience_volume, func(v: float) -> void: settings.ambience_volume = v)
	_slider("Effects", settings.effects_volume, func(v: float) -> void: settings.effects_volume = v)
	_body = _settings_pages["Controls"]
	_body.add_child(UiTheme.label("Camera and controls", 21))
	_check("Four fixed views and six zoom steps, instead of the free camera (C switches)", settings.city_view, func(on: bool) -> void: settings.city_view = on)
	_check("Move the camera when the mouse touches the screen edge", settings.edge_pan, func(on: bool) -> void: settings.edge_pan = on)
	_body.add_child(UiTheme.label("Camera movement speed", 14, UiTheme.MUTED))
	var pan_labels: Array[String] = []
	for percent: int in GameSettings.CAMERA_PAN_PERCENTS:
		pan_labels.append("%d%%" % percent)
	var pan_choice: OptionButton = _options(pan_labels, maxi(0, GameSettings.CAMERA_PAN_PERCENTS.find(settings.camera_pan_percent)))
	pan_choice.name = "CameraPanSpeed"
	pan_choice.tooltip_text = "Speed when using the movement keys or scrolling at the screen edge"
	pan_choice.item_selected.connect(func(idx: int) -> void:
		settings.camera_pan_percent = GameSettings.CAMERA_PAN_PERCENTS[idx]
		_commit_settings())
	_body.add_child(UiTheme.button("Keyboard and mouse shortcuts", func() -> void: _open("controls")))
	_body = _settings_pages["Gameplay"]
	_body.add_child(UiTheme.label("Gameplay settings", 21))
	_check("Show the guide in new cities", settings.show_guide, func(on: bool) -> void: settings.show_guide = on)
	_body.add_child(UiTheme.button("Open the folder with saved cities and logs", CrashLog.open_folder))
	_body = page_body
	_select_settings_section(_settings_section)


func _select_settings_section(section: String) -> void:
	if not _settings_pages.has(section):
		return
	_settings_section = section
	for name_part: String in SETTINGS_SECTIONS:
		(_settings_pages[name_part] as Control).visible = name_part == section
		(_settings_buttons[name_part] as Button).set_pressed_no_signal(name_part == section)


func _center_settings_page() -> void:
	if _page == "settings" and _root.size.x > 0.0 and _root.size.y > 0.0:
		var width: float = minf(float(PAGE_WIDTHS["settings"]), _root.size.x - PAGE_INSET * 2.0)
		var height: float = minf(660.0, _root.size.y - PAGE_INSET * 2.0)
		_panel.custom_minimum_size.x = width
		_panel.size = Vector2(width, height)
		_panel.position = (_root.size - _panel.size) * 0.5


func _build_mods_page() -> void:
	_head("Mods")
	var contents: VBoxContainer = _support_card(_support_scroll(), "Installed mods")
	var page: ModsPage = ModsPage.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.restart_requested.connect(func() -> void: restart_requested.emit())
	contents.add_child(page)


func _build_ai_page() -> void:
	_head("AI Player")
	var contents: VBoxContainer = _support_card(_support_scroll(), "Connection and setup")
	var page: AiPage = AiPage.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.setup(ai_player)
	contents.add_child(page)


func _build_music_page() -> void:
	_head("Music", "settings", int(UiTheme.premium_metrics(_root.size)["panel_title"]))
	var page: MusicPage = MusicPage.new()
	_support_scroll(false).add_child(page)
	page.setup(settings, music)
	page.changed.connect(func() -> void: settings_changed.emit(settings))


func _build_help_page() -> void:
	_head("Help")
	var can_resume: bool = not _is_start or _has_city
	if can_resume:
		_body.add_child(UiTheme.button("Resume Guide", func() -> void:
			close()
			resume_guide_requested.emit()))
		_body.add_child(UiTheme.button("Replay Guide from Step 1", func() -> void:
			close()
			replay_guide_requested.emit()))
	var search: LineEdit = LineEdit.new()
	search.placeholder_text = "Search: road, undo, camera, growth ..."
	search.clear_button_enabled = true
	_body.add_child(search)
	var list: VBoxContainer = _support_scroll()
	var show: Callable = func(q: String) -> void:
		for c: Node in list.get_children():
			list.remove_child(c)
			c.queue_free()
		var found: Array[Dictionary] = HelpTopics.player_search(q)
		if found.is_empty():
			list.add_child(UiTheme.label("Nothing matches. Try one word, like road or money.", 14, UiTheme.MUTED))
		for t: Dictionary in found:
			var topic: VBoxContainer = _support_card(list, str(t["title"]))
			var body: Label = UiTheme.label(str(t["text"]), 14)
			body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			topic.add_child(body)
	search.text_changed.connect(show)
	show.call("")


func _build_controls_page() -> void:
	_head("Controls", "settings" if _controls_from_settings else "home")
	var scroll_contents: VBoxContainer = _support_scroll()
	if settings != null:
		var binding_box: VBoxContainer = _support_card(scroll_contents, "Change shortcuts")
		binding_box.add_child(_note("Choose an available key. Keys used by other controls are reserved. Changes are saved immediately."))
		var bindings: GridContainer = GridContainer.new()
		bindings.columns = 4
		bindings.add_theme_constant_override("h_separation", 12)
		bindings.add_theme_constant_override("v_separation", 8)
		binding_box.add_child(bindings)
		for action: Key in GameSettings.REBINDABLE:
			var label: Label = UiTheme.label(str(GameSettings.REBINDABLE[action]), 14)
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bindings.add_child(label)
			var pick: OptionButton = OptionButton.new()
			pick.name = "Shortcut_%d" % action
			pick.custom_minimum_size = Vector2(88, 36)
			pick.tooltip_text = str(GameSettings.REBINDABLE[action])
			for key: Key in settings.shortcut_options(action):
				pick.add_item(OS.get_keycode_string(key), int(key))
			pick.select(pick.get_item_index(int(settings.shortcuts.get(str(action), action))))
			bindings.add_child(pick)
			pick.item_selected.connect(func(index: int) -> void:
				if settings.rebind_shortcut(action, pick.get_item_id(index) as Key):
					settings.apply_shortcuts()
					_commit_settings()
					_refresh_controls_page.call_deferred())
		binding_box.add_child(UiTheme.button("Restore default shortcuts", func() -> void:
			settings.shortcuts.clear()
			settings.apply_shortcuts()
			_commit_settings()
			_refresh_controls_page.call_deferred()))
	var contents: VBoxContainer = _support_card(scroll_contents, "All keyboard and mouse controls")
	var grid := GridContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 7)
	contents.add_child(grid)
	for kb: Dictionary in GameSettings.key_bindings():
		var keycap := PanelContainer.new()
		keycap.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.WELL, UiTheme.RADIUS_BUTTON, 7))
		keycap.add_child(UiTheme.label(str(kb["keys"]), 13))
		grid.add_child(keycap)
		var action: Label = UiTheme.label(str(kb["action"]), 14)
		action.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(action)


func _refresh_controls_page() -> void:
	if _page == "controls" and is_open():
		_show_page("controls")


func _support_scroll(use_support_surface: bool = true) -> VBoxContainer:
	if use_support_surface:
		_update_support_surface()
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(scroll)
	var contents := VBoxContainer.new()
	contents.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contents.add_theme_constant_override("separation", 10)
	scroll.add_child(contents)
	return contents



func _update_support_surface() -> void:
	var surface: StyleBoxFlat = UiTheme.window_box(16)
	surface.set_content_margin_all(24.0)
	_panel.add_theme_stylebox_override("panel", surface)


func _support_card(parent: Container, title: String) -> VBoxContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.CARD, UiTheme.RADIUS_PANEL, 14))
	parent.add_child(card)
	var contents := VBoxContainer.new()
	contents.add_theme_constant_override("separation", 7)
	card.add_child(contents)
	contents.add_child(UiTheme.label(title, 16))
	return contents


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


## A line of the menu. The first one, which most people want, is filled. The theme supplies every button state.
func _big_button(text: String, action: Callable, primary: bool = false) -> void:
	var b: Button = UiTheme.button(text, action)
	b.custom_minimum_size = Vector2(240, 34)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if primary:
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		UiTheme.premium_button(b, "primary")
	_body.add_child(b)


## The top of a page: the way back, then its name.
func _head(title: String, back_to: String = "home", title_size: int = 0) -> void:
	var row: HBoxContainer = _row()
	var back: Button = UiTheme.icon_button("back", "Back", func() -> void: _open(back_to), "Back (Esc)")
	back.custom_minimum_size = Vector2(36, 36)
	row.add_child(back)
	var words: Label = UiTheme.label(title, title_size if title_size > 0 else int(UiTheme.metrics_for_window()["panel_title"]) + 2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	WheelStyle.band_header(row, words, back)
	_gap(2.0)


func _note(text: String) -> Label:
	var l: Label = UiTheme.label(text, 13, UiTheme.MUTED)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## Columns next to each other, as wide as their shares. They scroll together when the screen is too low for them.
func _columns(shares: Array[float]) -> Array[VBoxContainer]:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(scroll)
	var row: HBoxContainer = HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", COLUMN_GAP)
	scroll.add_child(row)
	var out: Array[VBoxContainer] = []
	for share: float in shares:
		var column: VBoxContainer = VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.size_flags_stretch_ratio = share
		column.custom_minimum_size = Vector2(100, 0)
		column.add_theme_constant_override("separation", 7)
		row.add_child(column)
		out.append(column)
	return out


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
	name_label.custom_minimum_size = Vector2(105, 0)
	row.add_child(name_label)
	var sl: HSlider = HSlider.new()
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = value
	sl.tooltip_text = text + " volume"
	sl.custom_minimum_size = Vector2(0, 22)
	row.add_child(sl)
	var percentage: Label = UiTheme.label("%d%%" % roundi(value * 100.0), 13)
	percentage.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	percentage.custom_minimum_size.x = 42.0
	row.add_child(percentage)
	sl.value_changed.connect(func(v: float) -> void:
		percentage.text = "%d%%" % roundi(v * 100.0)
		change.call(v)
		_commit_settings())


func _check(text: String, on: bool, change: Callable) -> void:
	var c: CheckBox = CheckBox.new()
	c.text = text
	c.tooltip_text = text
	c.button_pressed = on
	c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.toggled.connect(func(value: bool) -> void:
		change.call(value)
		_commit_settings())
	_body.add_child(c)


func _local_time(unix: float) -> String:
	var bias: int = int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	return Time.get_datetime_string_from_unix_time(int(unix) + bias, true).left(16)


## A flat-land start deliberately has no hills or water.
static func make_flat_picture() -> ImageTexture:
	var img: Image = Image.create_empty(128, 128, false, Image.FORMAT_RGB8)
	img.fill(Color(0.55, 0.68, 0.40))
	return ImageTexture.create_from_image(img)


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


## Small picture of the land of a city of its own, from the same heights the city will get.
static func make_map_picture(seed_val: int, map_size: int, type: String = "") -> ImageTexture:
	const PIXELS: int = 192
	var real: bool = type == "mumbai"
	var dims: Vector2i = MumbaiLand.shared().size if real else Vector2i(map_size, map_size)
	var land: RefCounted = MumbaiLand.shared() if real else LandGen.new(seed_val, type, dims)
	var step: float = float(maxi(dims.x, dims.y)) / float(PIXELS)
	var w: int = maxi(1, roundi(dims.x / step))
	var h_px: int = maxi(1, roundi(dims.y / step))
	var img: Image = Image.create_empty(w, h_px, false, Image.FORMAT_RGB8)
	for y: int in range(h_px):
		for x: int in range(w):
			var gx: int = roundi(x * step)
			var gy: int = roundi(y * step)
			var h: float = float(land.call("height", gx, gy))
			var slope: float = h - float(land.call("height", gx - 3, gy - 3))
			var c: Color = Color(0.16, 0.40, 0.58) if h < 0.0 else Color(0.55, 0.68, 0.40).lerp(Color(0.20, 0.34, 0.18), clampf(h / 45.0, 0.0, 1.0))
			if h >= 0.0:
				c = c.lightened(clampf(slope * 0.06, 0.0, 0.3)).darkened(clampf(-slope * 0.06, 0.0, 0.3))
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)
