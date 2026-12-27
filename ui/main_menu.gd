class_name MainMenu
extends CanvasLayer
## Start screen and pause menu: continue, new city, load, save, settings, controls and quit.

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
var _region_mode: bool = true
## The options of the city being played, set by main; empty without a city.
var city_options: Callable
signal city_option_changed(key: String, value: Variant)
signal load_city_requested(path: String)
signal checkpoint_requested(label: String)
signal save_requested()
signal photo_requested()
signal resume_guide_requested()
signal quit_requested()
## Save, close and open again, so that the chosen mods load.
signal restart_requested()
signal settings_changed(settings: GameSettings)
signal speed_test_requested()
signal cheats_requested()
signal opened()
signal closed()

const CITY_NAMES: Array[String] = ["Riverbend", "Oakhaven", "Silverlake", "Maple Falls", "Brightwater", "Stonebridge", "Westmere", "Clearhill", "Fairview", "Pinecrest"]
## How wide each page is, in a screen of 1280.
const PAGE_WIDTHS: Dictionary = {"home": 380.0, "new": 1120.0, "options": 520.0, "load": 600.0, "settings": 940.0, "controls": 820.0, "help": 680.0, "mods": 680.0, "ai": 680.0, "music": 560.0, "credits": 760.0}
const COLUMN_GAP: int = 24
const PAGE_INSET: float = 20.0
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
var city_snapshot: Callable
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
var _crash_notice: PanelContainer
var _continue_picture: TextureRect
var _message: String = ""
var _is_start: bool = false
var _has_city: bool = false
var _page_fade: Tween
var _page: String = "home"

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
			_open("settings" if _page == "music" or _page == "credits" else "home")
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
	_root.resized.connect(_fit_continue_picture)
	_shade = ColorRect.new()
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_shade)

	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_root.add_child(_panel)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 8)
	_panel.add_child(_body)
	_restyle_shell()
	UiTheme.add_listener(_restyle_shell)


func _restyle_shell() -> void:
	var glass: StyleBoxFlat = UiTheme.window_box(16)
	glass.set_content_margin_all(24.0)
	glass.set_corner_radius_all(24)
	_panel.add_theme_stylebox_override("panel", glass)
	_shade.color = Color(UiTheme.WINDOW_BG.darkened(0.65), 0.0 if _is_start else 0.38)


func _show_page(page: String) -> void:
	var changed: bool = _page != page
	_page = page
	_continue_picture = null
	# The home page is a narrow strip. The others take the room they need, so nothing has to hide below the edge.
	var inset: float = 24.0 if page == "home" and _is_start else (0.0 if page == "home" else PAGE_INSET)
	_shade.color.a = 0.0 if _is_start else 0.38
	if is_instance_valid(_crash_notice):
		_root.remove_child(_crash_notice)
		_crash_notice.queue_free()
		_crash_notice = null
	_panel.offset_left = inset
	_panel.offset_top = inset
	_panel.custom_minimum_size.x = minf(float(PAGE_WIDTHS.get(page, 560.0)), _root.size.x - 2.0 * inset) if _root.size.x > 0.0 else float(PAGE_WIDTHS.get(page, 560.0))
	_body.alignment = BoxContainer.ALIGNMENT_CENTER if page == "home" else BoxContainer.ALIGNMENT_BEGIN
	# The home page has many lines, so they stand closer together and all fit on a 720 high screen.
	_body.add_theme_constant_override("separation", 3 if page == "home" else 8)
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
	# Once the old page is out, the panel shrinks to what the new one needs.
	_panel.set_deferred("offset_right", inset)
	_panel.set_deferred("offset_bottom", -inset)
	if _page_fade != null:
		_page_fade.kill()
	_body.modulate.a = 1.0
	if changed and is_inside_tree() and not UiTheme.reduce_motion:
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


func _build_home_page() -> void:
	var title: Label = _menu_label("Syncity", 52 if _is_start else 46)
	title.add_theme_constant_override("line_spacing", 0)
	_body.add_child(title)
	_body.add_child(UiTheme.label("Unlimited", 16, UiTheme.MUTED))
	_gap(12 if _is_start else 22)
	if not _is_start:
		_big_button("Back to " + _playing_name(), close, true)
		_big_button("Save City", func() -> void: save_requested.emit())
		_big_button("City Options", func() -> void: _open("options"))
	elif _has_city:
		_build_continue_card()
	_big_button("New City", func() -> void:
		_seed = randi_range(1, 999999)
		_city_name = CITY_NAMES[randi() % CITY_NAMES.size()]
		new_city_options = CityOptions.DEFAULTS.duplicate()
		new_city_options["computer_towns"] = RegionMap.load_or_create(WorldHost.DEFAULT_REGION_SEED).computer_towns
		_open("new"), _is_start and not _has_city)
	_big_button("Load City", func() -> void: _open("load"))
	if not _is_start:
		_big_button("Take a Photo", func() -> void: photo_requested.emit())
		_big_button("Cheats", func() -> void:
			close()
			cheats_requested.emit())
	_big_button("Settings", func() -> void: _open("settings"))
	_big_button("Mods", func() -> void: _open("mods"))
	_big_button("AI Player", func() -> void: _open("ai"))
	_big_button("Help", func() -> void: _open("help"))
	_big_button("Controls", func() -> void: _open("controls"))
	if _is_start:
		_build_start_footer()
	else:
		_big_button("Save and Quit", func() -> void: quit_requested.emit())
		_body.add_child(_note("Version " + CrashLog.version()))


func _playing_name() -> String:
	return str(city_name.call()) if city_name.is_valid() else "City"


func _build_continue_card() -> void:
	var box: VBoxContainer = _menu_card(_body, 10)
	var picture := TextureRect.new()
	_continue_picture = picture
	_fit_continue_picture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(picture)
	_city_picture(picture)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	var name_label: Label = _menu_label(_playing_name(), 16)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.tooltip_text = _playing_name()
	words.add_child(name_label)
	if city_snapshot.is_valid():
		var snapshot: Dictionary = city_snapshot.call()
		words.add_child(_note("%s people · Year %d" % [UiTheme.number(int(snapshot["population"])), int(snapshot["year"])]))
	var play: Button = _menu_button("Continue", close, true)
	play.custom_minimum_size.x = 112.0
	play.set_meta("label", "Continue " + _playing_name())
	play.tooltip_text = str(play.get_meta("label"))
	row.add_child(play)


func _fit_continue_picture() -> void:
	if not is_instance_valid(_continue_picture):
		return
	var height: float = get_viewport().get_visible_rect().size.y if is_inside_tree() else 768.0
	_continue_picture.custom_minimum_size.y = clampf(height - 650.0, 70.0, 112.0)


## Render a single small picture of the city already loaded behind the start menu.
func _city_picture(picture: TextureRect) -> void:
	var current: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if current == null or DisplayServer.get_name() == "headless":
		picture.hide()
		return
	var preview := SubViewport.new()
	preview.size = Vector2i(640, 228)
	preview.world_3d = get_viewport().find_world_3d()
	preview.render_target_update_mode = SubViewport.UPDATE_ONCE
	picture.add_child(preview)
	var camera := Camera3D.new()
	camera.projection = current.projection
	camera.fov = current.fov
	camera.size = current.size
	camera.near = current.near
	camera.far = current.far
	camera.cull_mask = current.cull_mask
	preview.add_child(camera)
	camera.global_transform = current.global_transform
	camera.make_current()
	picture.texture = preview.get_texture()


func _build_start_footer() -> void:
	var foot: HBoxContainer = _row()
	foot.add_child(_menu_button("Quit", func() -> void: quit_requested.emit()))
	var version: Label = _note("Version " + CrashLog.version())
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	version.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	version.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(version)
	if not crashed_last_time:
		return
	_crash_notice = PanelContainer.new()
	_crash_notice.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_crash_notice.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_crash_notice.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_crash_notice.offset_right = -UiTheme.SCREEN_EDGE
	_crash_notice.offset_bottom = -UiTheme.SCREEN_EDGE
	_root.add_child(_crash_notice)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_crash_notice.add_child(row)
	var note: Label = _note("The game didn't close properly. Your last saved city is safe.")
	note.custom_minimum_size.x = 340.0
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(note)
	row.add_child(_menu_button("Show the report", CrashLog.open_folder))
	row.add_child(_menu_button("Dismiss", func() -> void:
		crashed_last_time = false
		_crash_notice.hide()))


func _menu_card(parent: Container, inset: int = 14) -> VBoxContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.CARD, UiTheme.RADIUS_CARD, inset))
	parent.add_child(card)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 8)
	card.add_child(stack)
	return stack


func _menu_label(words: String, font_size: int) -> Label:
	var label: Label = UiTheme.label(words, font_size)
	label.remove_theme_color_override("font_color")
	return label


## Everything there is to choose stands next to each other: the land, the look and how the city works.
func _build_new_page() -> void:
	_head("New City")
	var page_body: VBoxContainer = _body
	var columns: Array[VBoxContainer] = _columns([1.15, 1.0, 1.0], true)
	_body = columns[0]
	_body.add_child(UiTheme.label("City name", 16))
	var name_edit: LineEdit = LineEdit.new()
	name_edit.text = _city_name
	name_edit.max_length = 24
	name_edit.placeholder_text = "City name"
	name_edit.tooltip_text = "Name used for this city and its saves"
	name_edit.text_changed.connect(func(t: String) -> void: _city_name = t)
	_body.add_child(name_edit)
	_gap(4)
	_body.add_child(UiTheme.label("Land", 16))
	var region: RegionMap = RegionMap.load_or_create(WorldHost.DEFAULT_REGION_SEED)
	var land: RegionLand = RegionLand.new(WorldHost.DEFAULT_REGION_SEED, region.land_version)
	var free_ids: Array[int] = []
	for want: String in ["free", "town"]:
		for pl: Dictionary in region.plots:
			if str(pl["status"]) == want and (pl["rect"] as Rect2i).has_area():
				free_ids.append(int(pl["id"]))
	var mode_btn: OptionButton = OptionButton.new()
	mode_btn.add_item("Land in the region")
	mode_btn.tooltip_text = "Choose regional land for neighbours and trade, or start on a separate map"
	mode_btn.add_item("Random land on its own")
	mode_btn.add_item("Shape my own land first")
	mode_btn.add_item("Mumbai (real map)")
	mode_btn.selected = 2 if new_city_own_land else (3 if new_city_land == "mumbai" else (0 if new_city_plot >= 0 or (free_ids.size() > 0 and _region_mode) else 1))
	mode_btn.set_item_disabled(0, free_ids.is_empty())
	_body.add_child(mode_btn)
	var plot_btn: OptionButton = OptionButton.new()
	for id: int in free_ids:
		var dims: Vector2i = region.plot_dims(id)
		var share: float = land.buildable_share(region.plot_origin(id), dims)
		var town: String = ", has a small town" if str(region.plots[id]["status"]) == "town" else ""
		var caption: String = "%s · %d%% buildable" % [str(region.plots[id]["name"]), roundi(share * 100.0)]
		plot_btn.add_item(caption, id)
		plot_btn.set_item_tooltip(plot_btn.item_count - 1, "%d × %d tiles%s" % [dims.x, dims.y, town])
	if free_ids.has(new_city_plot):
		plot_btn.selected = free_ids.find(new_city_plot)
	_body.add_child(plot_btn)
	var type_btn: OptionButton = OptionButton.new()
	type_btn.add_item("Surprise me")
	for id: String in LandGen.TYPES:
		type_btn.add_item(str(LandGen.NAMES[id]))
	type_btn.selected = LandGen.TYPES.find(new_city_land) + 1
	_body.add_child(type_btn)
	var picture: TextureRect = TextureRect.new()
	picture.custom_minimum_size = Vector2(0, 192)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_body.add_child(picture)
	var legend: Label = _note("Blue is water, darker green is hills")
	_body.add_child(legend)
	var row: HBoxContainer = _row()
	var other_btn: Button = UiTheme.button("Show Other Land", func() -> void:
		_seed = randi_range(1, 999999)
		picture.texture = make_map_picture(_seed, _map_size, new_city_land))
	row.add_child(other_btn)
	var size_btn: OptionButton = OptionButton.new()
	for tiles: int in MAP_SIZES.keys():
		size_btn.add_item(str(MAP_SIZES[tiles]), tiles)
	size_btn.selected = maxi(0, size_btn.get_item_index(_map_size))
	size_btn.item_selected.connect(func(_i: int) -> void:
		_map_size = size_btn.get_selected_id()
		picture.texture = make_map_picture(_seed, _map_size, new_city_land))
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
		picture.visible = not new_city_own_land
		legend.text = "You start with flat, dry land. Raise hills, dig rivers and lakes and plant forests for free, then build." if new_city_own_land else "Blue shows water. Dark green shows higher ground."
		if real:
			legend.text = "All of Mumbai island at about 1:6. Produced using Copernicus WorldDEM-30 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved. The organisations in charge of the Copernicus programme do not incur any liability for any use of the data."
		if in_region:
			new_city_plot = plot_btn.get_selected_id()
			picture.texture = make_plot_picture(land, region.plot_origin(new_city_plot), region.plot_dims(new_city_plot))
		else:
			new_city_plot = -1
			picture.texture = make_map_picture(_seed, _map_size, new_city_land)
	type_btn.item_selected.connect(func(_i: int) -> void: refresh_land.call())
	mode_btn.item_selected.connect(func(i: int) -> void:
		refresh_land.call()
		# Mumbai starts in the Indian style, with its auto-rickshaws. The player can still pick another look.
		if i == 3 and new_city_theme == CityThemes.CLASSIC:
			new_city_theme = "indian"
			_show_page.call_deferred("new"))
	plot_btn.item_selected.connect(func(_i: int) -> void: refresh_land.call())
	refresh_land.call()
	_body = columns[1]
	_body.add_child(UiTheme.label("Look of the city", 16))
	_body.add_child(_note("You can change it any time, also for one district."))
	_build_look_list()
	_body = columns[2]
	_body.add_child(UiTheme.label("How the city works", 16))
	_body.add_child(_note("You can change these any time in the menu."))
	var rows: OptionRows = OptionRows.new()
	rows.setup(new_city_options)
	rows.changed.connect(func(key: String, value: Variant) -> void: new_city_options[key] = value)
	_body.add_child(rows)
	_body = page_body
	_gap(4)
	_big_button("Start Building", func() -> void: new_city_requested.emit(_seed, _map_size, _city_name), true)
	(_body.get_child(-1) as Control).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	(_body.get_child(-1) as Control).custom_minimum_size = Vector2(240, 44)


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


func _build_load_page() -> void:
	_head("Load City")
	if not _is_start:
		_big_button("Checkpoints of this city", func() -> void: _open("checkpoints"))
	if FileAccess.file_exists(SaveFiles.RESIDENTIAL_SAMPLE):
		_big_button("Open Alder Vale (sample city)", func() -> void: load_city_requested.emit(SaveFiles.RESIDENTIAL_SAMPLE))
	var entries: Array[Dictionary] = SaveFiles.list()
	if entries.is_empty():
		_menu_card(_body).add_child(_note("No saved cities yet."))
		return
	_body.add_child(_menu_label("Saved cities", 18))
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(scroll)
	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	for entry: Dictionary in entries:
		var path: String = str(entry["path"])
		var text: String = str(entry.get("name", "City"))
		var detail_parts: PackedStringArray = []
		if entry.has("population"):
			detail_parts.append("%s people" % UiTheme.number(int(entry["population"])))
		if entry.has("month"):
			detail_parts.append("Year %d" % (int(entry["month"]) / 12 + 1))
		if entry.has("funds"):
			detail_parts.append(UiTheme.money(int(entry["funds"])))
		var date: String = _local_time(float(entry.get("saved_at", 0.0)))
		var btn: Button = UiTheme.button("", func() -> void: load_city_requested.emit(path), "Load " + text)
		btn.set_meta("label", text)
		btn.custom_minimum_size = Vector2(0, 78)
		btn.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.CARD, UiTheme.RADIUS_CARD, 14))
		var words: VBoxContainer = VBoxContainer.new()
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 9)
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_theme_constant_override("separation", 2)
		btn.add_child(words)
		for label: Label in [_menu_label(text, 18), _note(" · ".join(detail_parts)), _note("%s · %s" % [save_kind(entry), date])]:
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			label.autowrap_mode = TextServer.AUTOWRAP_OFF
			label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			if not label.text.is_empty():
				words.add_child(label)
			else:
				label.free()
		box.add_child(btn)


static func save_kind(entry: Dictionary) -> String:
	var folder: String = str(entry.get("path", "")).get_base_dir()
	if folder == SaveFiles.BEFORE_LOAD_DIR or folder == SaveFiles.DEBT_RECOVERY_DIR:
		return "Recovery copy"
	if bool(entry.get("is_auto", false)):
		return "Autosave"
	return "Saved city"


## Moments of the city being played that can be gone back to.
func _build_checkpoints_page() -> void:
	_head("Checkpoints", "load")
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
		var row: HBoxContainer = HBoxContainer.new()
		box.add_child(row)
		var text: String = str(entry.get("name", "City")) + ("  (kept by the game)" if bool(entry["is_auto"]) else "")
		var details: String = "%s people  ·  %s  ·  %s" % [UiTheme.number(int(entry.get("population", 0))), UiTheme.money(int(entry.get("funds", 0))), _local_time(float(entry.get("saved_at", 0.0)))]
		var go: Button = UiTheme.button("%s\n%s" % [text, details], func() -> void: load_city_requested.emit(path), "Go back to this moment")
		go.alignment = HORIZONTAL_ALIGNMENT_LEFT
		go.clip_text = true
		go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		go.custom_minimum_size = Vector2(0, 56)
		row.add_child(go)
		row.add_child(UiTheme.button("Remove", func() -> void:
			DirAccess.remove_absolute(path)
			_open("checkpoints")))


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


func _build_settings_page() -> void:
	_head("Settings")
	var page_body: VBoxContainer = _body
	var columns: Array[VBoxContainer] = _columns([1.0, 1.0])
	_body = columns[0]
	_body.add_child(UiTheme.label("Graphics", 16))
	_body.add_child(UiTheme.label("Quality preset", 14, UiTheme.MUTED))
	var quality: OptionButton = _options(SpeedTest.PRESETS, int(settings.quality_preset))
	quality.tooltip_text = "Lower presets reduce rendering detail for slower computers"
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
	_check("Full screen", settings.fullscreen, func(on: bool) -> void: settings.fullscreen = on)
	_body.add_child(UiTheme.button("Speed test: find the best quality for this computer", func() -> void: speed_test_requested.emit()))
	_body.add_child(UiTheme.button("Credits and licences", func() -> void: _open("credits")))
	_gap(8)
	_body.add_child(UiTheme.label("Accessibility and help", 16))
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
	_check("Blue and orange instead of green and red", settings.colour_blind, func(on: bool) -> void: settings.colour_blind = on)
	_body.add_child(UiTheme.label("Menu colours", 14, UiTheme.MUTED))
	const MENU_MODES: Array[String] = ["auto", "light", "dark"]
	const MENU_LABELS: Array[String] = ["Automatic", "Light", "Dark"]
	var menu_pick: OptionButton = _options(MENU_LABELS, maxi(0, MENU_MODES.find(settings.menu_colours)))
	menu_pick.item_selected.connect(func(idx: int) -> void:
		settings.menu_colours = MENU_MODES[idx]
		_commit_settings())
	_check("Frosted panels", settings.frosted_panels, func(on: bool) -> void: settings.frosted_panels = on)
	_check("Reduce motion", settings.reduce_motion, func(on: bool) -> void: settings.reduce_motion = on)
	_check("Show the guide in new cities", settings.show_guide, func(on: bool) -> void: settings.show_guide = on)
	_body = columns[1]
	_body.add_child(UiTheme.label("Sound", 16))
	_check("Sounds", settings.sound, func(on: bool) -> void: settings.sound = on)
	_check("Music", settings.music_on, func(on: bool) -> void: settings.music_on = on)
	_body.add_child(UiTheme.button("Choose the music", func() -> void: _open("music")))
	_slider("Overall", settings.master_volume, func(v: float) -> void: settings.master_volume = v)
	_slider("Music", settings.music_volume, func(v: float) -> void: settings.music_volume = v)
	_slider("Street sounds", settings.ambience_volume, func(v: float) -> void: settings.ambience_volume = v)
	_slider("Effects", settings.effects_volume, func(v: float) -> void: settings.effects_volume = v)
	_gap(8)
	_body.add_child(UiTheme.label("Camera", 16))
	_check("Four fixed views and six zoom steps, instead of the free camera (C switches)", settings.city_view, func(on: bool) -> void: settings.city_view = on)
	_check("Move the camera when the mouse touches the screen edge", settings.edge_pan, func(on: bool) -> void: settings.edge_pan = on)
	_gap(8)
	_body.add_child(UiTheme.button("Open the folder with saved cities and logs", CrashLog.open_folder))
	_body = page_body


func _build_mods_page() -> void:
	_head("Mods")
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(scroll)
	var page: ModsPage = ModsPage.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.restart_requested.connect(func() -> void: restart_requested.emit())
	scroll.add_child(page)


func _build_ai_page() -> void:
	_head("AI Player")
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(scroll)
	var page: AiPage = AiPage.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.setup(ai_player)
	scroll.add_child(page)


func _build_music_page() -> void:
	_head("Music", "settings")
	var page: MusicPage = MusicPage.new()
	_body.add_child(page)
	page.setup(settings, music)
	page.changed.connect(func() -> void: settings_changed.emit(settings))


func _build_help_page() -> void:
	_head("Help")
	var can_resume: bool = not _is_start or _has_city
	if can_resume:
		_body.add_child(UiTheme.button("Resume Guide", func() -> void:
			close()
			resume_guide_requested.emit()))
	var search: LineEdit = LineEdit.new()
	search.placeholder_text = "Search: road, undo, camera, growth ..."
	search.clear_button_enabled = true
	_body.add_child(search)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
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
			list.add_child(UiTheme.label(str(t["title"]), 16, UiTheme.TEXT))
			var body: Label = UiTheme.label(str(t["text"]), 14)
			body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			body.custom_minimum_size = Vector2(560, 0)
			list.add_child(body)
	search.text_changed.connect(show)
	show.call("")


func _build_controls_page() -> void:
	_head("Controls")
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(scroll)
	var grid: GridContainer = GridContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 12)
	for kb: Dictionary in GameSettings.key_bindings():
		grid.add_child(UiTheme.label(str(kb["keys"]), 14, UiTheme.TEXT))
		var action: Label = UiTheme.label(str(kb["action"]), 14, UiTheme.MUTED)
		action.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		action.custom_minimum_size = Vector2(145, 0)
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(action)
	scroll.add_child(grid)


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


## A line of the menu. The first one, which most people want, is filled.
func _big_button(text: String, action: Callable, primary: bool = false) -> void:
	_body.add_child(_menu_button(text, action, primary))


func _menu_button(text: String, action: Callable, primary: bool = false) -> Button:
	var b: Button = UiTheme.button(text, action)
	b.custom_minimum_size = Vector2(0, 44 if _is_start or _page != "home" else 36)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 15)
	if primary:
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.add_theme_font_override("font", UiTheme.FONT_BOLD)
		b.add_theme_stylebox_override("normal", UiTheme.box(UiTheme.PICKED, UiTheme.RADIUS_BUTTON, 14))
		b.add_theme_stylebox_override("hover", UiTheme.box(UiTheme.PICKED.lightened(0.12), UiTheme.RADIUS_BUTTON, 14))
		b.add_theme_color_override("font_color", UiTheme.ON_PICKED)
		b.add_theme_color_override("font_hover_color", UiTheme.ON_PICKED)
	else:
		UiTheme.flat(b, 14)
	UiTheme.enable_keyboard(b)
	return b


## The top of a page: the way back, then its name.
func _head(title: String, back_to: String = "home") -> void:
	var row: HBoxContainer = _row()
	var back: Button = UiTheme.icon_button("back", "Back", func() -> void: _open(back_to), "Back (Esc)")
	back.custom_minimum_size = Vector2(44, 44)
	row.add_child(back)
	row.add_child(_menu_label(title, 26))
	_gap(6)


func _note(text: String) -> Label:
	var l: Label = UiTheme.label(text, 13, UiTheme.MUTED)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## Columns next to each other, as wide as their shares. They scroll together when the screen is too low for them.
func _columns(shares: Array[float], cards: bool = false) -> Array[VBoxContainer]:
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
		out.append(_menu_card(column) if cards else column)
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
