class_name RegionScreen
extends CanvasLayer
## The region map (P6-1): one landscape with every city plot, each showing its skyline. Pick a plot to go there or to found a city.

signal travel_requested(plot_id: int)
signal found_requested(plot_id: int, plot_name: String)
signal closed()
signal towns_toggled(on: bool)
signal fund_requested(amount: int)

const MARGIN: float = 48.0

var _region: RegionMap
var _world: SimWorld
var _canvas: Control
var _backdrop: ColorRect
var _title: Label
var _region_stats: Label
var _details: PanelContainer
var _actions: BoxContainer
var _info: Label
var _go: Button
var _found: Button
var _fund: Button
var _towns: CheckBox
var _landscape: ImageTexture
var _land_source: RegionLand
## Only immutable starting-land pixels and exact snapshot bytes are cached.
## City saves and plot ownership are still read afresh on every open.
var _site_cache: Dictionary = {}
var _plan_bytes: Dictionary = {}
var _selected: int = -1
var _hover: int = -1
var _title_mode: bool = false
var _back: Button
var _plot_choice: OptionButton
var _plans: Dictionary = {}
var _route_plans: Dictionary = {}
var _route_toggle: CheckBox
var _route_legend: Label
var _route_summary: Dictionary = {}
# The shared starter route provider belongs to the city-start branch (#626).
# Until it lands, the map continues to show recorded routes only.
const CORRIDOR_PROVIDER: String = "res://sim/region_corridors.gd"
var _starter_provider: GDScript
var _starter_thread: Thread
var _starter_key: Array = []
var _starter_keys: Dictionary = {}
var _starter_paths: Dictionary = {}
var _starter_queue: Array[int] = []
var _legacy_plans: Array[int] = []
var _site_profiles: Dictionary = {}
var _entry_plot: int = -1
var _entry_tiles: Array[Vector2i] = []
var _highway_entries: Array[Vector2i] = []
var _rail_entries: Array[Vector2i] = []
# Only the opaque title view owns this temporary viewport setting. The
# actual city remains intact for Continue; gameplay graphics settings stay as they were.
var _title_render_viewport: Viewport
var _previous_disable_3d: bool = false
## Sampling only, using the same buildability rule as RegionLand. No prediction
## of the city's future population, cost or actual building capacity.
const SITE_SAMPLE_STEP: int = 16
const TITLE_TOP: float = 16.0
const TITLE_LEFT: float = MainMenu.REGION_CARD_WIDTH + MainMenu.REGION_CARD_INSET * 2.0
const TITLE_DETAILS_WIDTH: float = 300.0


func _ready() -> void:
	visibility_changed.connect(_sync_title_rendering)
	_sync_title_rendering()


func _exit_tree() -> void:
	_release_title_rendering()
	if _starter_thread != null:
		_starter_thread.wait_to_finish()
		_starter_thread = null
		_starter_key = []


## Do not submit the fully covered 3D city behind the painted main menu.
## A direct visibility change (e.g. travel) also restores the viewport.
func _sync_title_rendering() -> void:
	if not _title_mode or not visible or not is_inside_tree():
		_release_title_rendering()
		return
	if _title_render_viewport == null:
		_title_render_viewport = get_viewport()
		_previous_disable_3d = _title_render_viewport.disable_3d
		_title_render_viewport.disable_3d = true


func _release_title_rendering() -> void:
	if is_instance_valid(_title_render_viewport):
		_title_render_viewport.disable_3d = _previous_disable_3d
	_title_render_viewport = null


func open(p_region: RegionMap, p_world: SimWorld, title_mode: bool = false) -> void:
	_region = p_region
	_world = p_world
	_title_mode = title_mode
	layer = 19 if title_mode else 20
	if _canvas == null:
		_build()
	_backdrop.color = UiTheme.WINDOW_BG
	_title.add_theme_color_override("font_color", UiTheme.TEXT)
	_info.add_theme_color_override("font_color", UiTheme.TEXT)
	_details.add_theme_stylebox_override("panel", UiTheme.window_box(12))
	_canvas.offset_left = TITLE_LEFT if title_mode else 0.0
	_canvas.offset_top = TITLE_TOP if title_mode else 0.0
	_canvas.offset_right = -TITLE_DETAILS_WIDTH if title_mode else 0.0
	_canvas.offset_bottom = -16.0 if title_mode else -156.0
	_title.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT if title_mode else Control.PRESET_TOP_LEFT)
	_title.offset_left = -TITLE_DETAILS_WIDTH + 12.0 if title_mode else 24.0
	_title.offset_right = -24.0 if title_mode else 24.0
	_title.offset_top = TITLE_TOP if title_mode else 14.0
	_title.offset_bottom = _title.offset_top
	var catalogued: Dictionary = RegionCatalog.entry_for_seed(p_region.seed_value)
	_title.text = "Mumbai region" if p_region.land_version == RegionLand.MUMBAI_VERSION else (("%s region" % str(catalogued["name"])) if not catalogued.is_empty() else ("Region map" if title_mode else "Region"))
	_details.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT if title_mode else Control.PRESET_BOTTOM_WIDE)
	_details.grow_vertical = Control.GROW_DIRECTION_END if title_mode else Control.GROW_DIRECTION_BEGIN
	_details.grow_horizontal = Control.GROW_DIRECTION_BEGIN if title_mode else Control.GROW_DIRECTION_END
	_details.offset_left = -TITLE_DETAILS_WIDTH + 12.0 if title_mode else 24.0
	_details.offset_right = -24.0
	_region_stats.visible = title_mode
	_region_stats.offset_left = -TITLE_DETAILS_WIDTH + 12.0
	_region_stats.offset_right = -24.0
	_region_stats.offset_top = TITLE_TOP + 32.0
	_region_stats.offset_bottom = _region_stats.offset_top
	_details.offset_top = TITLE_TOP + 60.0 if title_mode else -12.0
	_details.offset_bottom = _details.offset_top
	_actions.vertical = title_mode
	_back.visible = not title_mode
	_towns.visible = not title_mode
	_plot_choice.visible = title_mode
	_route_toggle.visible = title_mode
	_route_legend.visible = title_mode
	_plot_choice.clear()
	_plot_choice.add_item("Choose a plot", -1)
	_site_profiles.clear()
	# The unmodified regional terrain is deterministic for this seed/version.
	# Returning to the same region need not regenerate its entire texture.
	if _land_source == null or _land_source.region_seed != p_region.seed_value or _land_source.version != p_region.land_version:
		_land_source = RegionLand.new(p_region.seed_value, p_region.land_version)
		_landscape = _make_landscape(_land_source)
		_site_cache.clear()
		_plans.clear()
		_route_plans.clear()
		_route_summary.clear()
		_plan_bytes.clear()
	var retained_sites: Dictionary = {}
	for p: Dictionary in p_region.plots:
		if not (p["rect"] as Rect2i).has_area():
			continue
		var id: int = int(p["id"])
		var label: String = str(p["name"])
		if title_mode:
			if str(p["status"]) == "player":
				label += " · Saved city"
			else:
				var rect: Rect2i = p["rect"] as Rect2i
				var profile: Dictionary = _site_cache.get(rect, {})
				if profile.is_empty():
					profile = _site_profile(_land_source, p_region.plot_origin(id), p_region.plot_dims(id))
				retained_sites[rect] = profile
				_site_profiles[id] = profile
				label += " · " + ("Water" if profile["dry"] == 0.0 else "%.1f%% buildable" % (100.0 * float(profile["buildable"])))
		_plot_choice.add_item(label, id)
	if title_mode:
		# Drop old rectangles, e.g. after another city bought part of the land.
		_site_cache = retained_sites
	var retained_plans: Dictionary = {}
	_legacy_plans.clear()
	for p: Dictionary in p_region.plots:
		if str(p["status"]) == "player":
			var plan: PackedByteArray = p.get("plan", PackedByteArray())
			if plan.size() == RegionMap.PLAN_SIZE * RegionMap.PLAN_SIZE:
				var id: int = int(p["id"])
				retained_plans[id] = true
				_cache_plan(id, plan)
			# Even a painted city may have a newer automatic/recovery save.
			# The current live city is already recorded before the menu opens.
			if not str(p.get("save", "")).is_empty() and (p_world == null or int(p["id"]) != p_region.current_plot):
				_legacy_plans.append(int(p["id"]))
	# A removed city or missing plan must never leave an old texture on the map.
	for id: int in _plan_bytes.keys():
		if not retained_plans.has(id):
			_plan_bytes.erase(id)
			_plans.erase(id)
			_route_plans.erase(id)
			_route_summary.erase(id)
	_prepare_starter_routes()
	_selected = p_region.current_plot if p_world != null else -1
	_hover = -1
	_update_buttons()
	_update_region_stats()
	visible = true
	_sync_title_rendering()
	_canvas.queue_redraw()


## One read-only preview per frame, never a full city load or a save write.
func _process(_delta: float) -> void:
	if not visible or _region == null:
		return
	if _title_mode:
		_step_starter_routes()
	if _legacy_plans.is_empty():
		return
	var id: int = _legacy_plans.pop_front()
	if _region.backfill_plot_plan(id):
		_cache_plan(id, _region.plots[id]["plan"])
		_update_region_stats()
		_canvas.queue_redraw()
	# The refreshed city may be a neighbour of the selected plot.
	if _selected >= 0 or _hover >= 0:
		_update_info()


## Cache only by the exact terrain and plot geometry used by CityStart.
## A newly saved player city always replaces the preview with its recorded plan.
func _prepare_starter_routes() -> void:
	_starter_keys.clear()
	_starter_queue.clear()
	if _starter_provider == null and ResourceLoader.exists(CORRIDOR_PROVIDER):
		_starter_provider = load(CORRIDOR_PROVIDER) as GDScript
	if _title_mode and _starter_provider != null:
		for p: Dictionary in _region.plots:
			if str(p["status"]) == "player" or not (p["rect"] as Rect2i).has_area():
				continue
			var id: int = int(p["id"])
			var key: Array = [_region.seed_value, _region.land_version, _region.plot_origin(id), _region.plot_dims(id)]
			_starter_keys[id] = key
			if not _starter_paths.has(key):
				_starter_queue.append(id)
	for key: Array in _starter_paths.keys():
		if not _starter_keys.values().has(key):
			_starter_paths.erase(key)
	_update_route_legend()


## Never calculate a terrain path on the UI thread. One immutable request at
## a time, so closing the menu or switching regions cannot publish stale work.
func _step_starter_routes() -> void:
	if _starter_thread != null:
		if _starter_thread.is_alive():
			return
		var result: Variant = _starter_thread.wait_to_finish()
		_starter_thread = null
		if result is Dictionary and _starter_keys.values().has(_starter_key):
			_starter_paths[_starter_key] = result
		_starter_key = []
		_update_route_legend()
		_update_info()
		_canvas.queue_redraw()
	if _starter_queue.is_empty():
		return
	# Prioritize the plot the player is considering.
	var id: int = _selected if _starter_queue.has(_selected) else _starter_queue.front()
	_starter_queue.erase(id)
	var key: Array = _starter_keys[id]
	if _starter_paths.has(key):
		return
	_starter_key = key
	_starter_thread = Thread.new()
	if _starter_thread.start(_calculate_starter.bind(_starter_provider, key)) != OK:
		_starter_thread = null
		_starter_key = []
		_update_route_legend()


static func _calculate_starter(provider: GDScript, key: Array) -> Dictionary:
	# RegionLand is private to this worker. Mumbai's read-only DEM is already
	# initialized by _make_landscape on the main thread.
	var land: RegionLand = RegionLand.new(int(key[0]), int(key[1]))
	var result: Dictionary = provider.call("plan", land, key[2], key[3])
	var packed: Dictionary = {}
	for kind: String in ["highways", "rails"]:
		var paths: Array[PackedVector2Array] = []
		for path: Array in result[kind]:
			if path.size() >= 2:
				paths.append(_starter_polyline(path, key[3]))
		packed[kind] = paths
	return packed


## Keep turns, not thousands of collinear tile centres; extend only a boundary
## endpoint by half a tile so matching entrances on adjacent plots meet.
static func _starter_polyline(path: Array, dims: Vector2i) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	for i: int in range(path.size()):
		var t: Vector2i = path[i]
		if i > 0 and i < path.size() - 1 and t - path[i - 1] == path[i + 1] - t:
			continue
		var centre: Vector2 = Vector2(t) + Vector2(0.5, 0.5)
		if i == 0 or i == path.size() - 1:
			if t.x == 0:
				centre.x = 0
			elif t.x == dims.x - 1:
				centre.x = dims.x
			if t.y == 0:
				centre.y = 0
			elif t.y == dims.y - 1:
				centre.y = dims.y
		points.append(centre / Vector2(dims))
	return points


func _draw_starter(id: int, rect: Rect2) -> void:
	if not _starter_keys.has(id) or not _starter_paths.has(_starter_keys[id]):
		return
	var routes: Dictionary = _starter_paths[_starter_keys[id]]
	for kind: String in ["highways", "rails"]:
		var color: Color = Color("#f0d394") if kind == "highways" else Color("#e3ded1")
		color.a = 0.62
		for path: PackedVector2Array in routes[kind]:
			var points: PackedVector2Array = PackedVector2Array()
			for t: Vector2 in path:
				points.append(rect.position + t * rect.size)
			_canvas.draw_polyline(points, color, 2.0, true)


func hide_title() -> void:
	if _title_mode:
		visible = false
		_title_mode = false


func close() -> void:
	visible = false
	closed.emit()


func _build() -> void:
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UiTheme.get_theme()
	add_child(root)
	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_backdrop)
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.offset_bottom = -156
	_canvas.draw.connect(_draw_map)
	_canvas.gui_input.connect(_on_gui_input)
	_canvas.resized.connect(_canvas.queue_redraw)
	root.add_child(_canvas)
	_title = UiTheme.label("Region", 24)
	_title.position = Vector2(24, 14)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_title)
	_region_stats = UiTheme.label("", 13, UiTheme.MUTED)
	_region_stats.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_region_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_region_stats)
	_details = PanelContainer.new()
	_details.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_details.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_details.offset_top = -12.0
	_details.offset_left = 24.0
	_details.offset_right = -24.0
	_details.offset_bottom = -12.0
	root.add_child(_details)
	var foot := VBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	_details.add_child(foot)
	_info = UiTheme.label("", 14)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.add_child(_info)
	_route_toggle = CheckBox.new()
	_route_toggle.text = "Highlight highways and railways"
	_route_toggle.tooltip_text = "Dim buildings and minor streets to see the transport routes."
	_route_toggle.toggled.connect(func(_on: bool) -> void:
		_update_route_legend()
		_canvas.queue_redraw())
	UiTheme.enable_keyboard(_route_toggle)
	foot.add_child(_route_toggle)
	_route_legend = UiTheme.label("", 13)
	_update_route_legend()
	_route_legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.add_child(_route_legend)
	_actions = BoxContainer.new()
	_actions.alignment = BoxContainer.ALIGNMENT_END
	_actions.add_theme_constant_override("separation", 12)
	foot.add_child(_actions)
	_towns = CheckBox.new()
	_towns.text = "Computer towns"
	_towns.tooltip_text = "Off: only your own cities are your neighbours. The towns come back when you switch it on again."
	_towns.toggled.connect(func(on: bool) -> void: towns_toggled.emit(on))
	_actions.add_child(_towns)
	_plot_choice = OptionButton.new()
	_plot_choice.custom_minimum_size = Vector2(200, 44)
	_plot_choice.fit_to_longest_item = false
	_plot_choice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_plot_choice.tooltip_text = "Choose a plot by name, or click it on the map. Buildable percentages are terrain samples, not guaranteed building capacity."
	UiTheme.enable_keyboard(_plot_choice)
	_plot_choice.item_selected.connect(func(index: int) -> void:
		_selected = _plot_choice.get_item_id(index) if index > 0 else -1
		_update_buttons()
		_canvas.queue_redraw())
	_actions.add_child(_plot_choice)
	_go = UiTheme.button("Go to this city", func() -> void: _travel())
	_found = UiTheme.button("Found a city here", func() -> void: _travel())
	_fund = UiTheme.button("Pay $10,000 into the airport", func() -> void: fund_requested.emit(10000))
	_back = UiTheme.button("Back to my city", func() -> void: close())
	for b: Button in [_fund, _go, _found, _back]:
		b.custom_minimum_size = Vector2(170, 44)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UiTheme.enable_keyboard(b)
		_actions.add_child(b)


func _travel() -> void:
	if _selected >= 0 and _title_mode and str(_region.plots[_selected]["status"]) != "player":
		found_requested.emit(_selected, str(_region.plots[_selected]["name"]))
	elif _selected >= 0 and (_title_mode or _selected != _region.current_plot):
		travel_requested.emit(_selected)
	else:
		close()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and not _title_mode and event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


func _plot_rect(p: Dictionary) -> Rect2:
	var margin: float = 8.0 if _title_mode else MARGIN
	var area: Rect2 = Rect2(Vector2(margin, margin), _canvas.size - Vector2(margin, margin) * 2.0)
	var cell: float = minf(area.size.x / float(RegionMap.COLS), area.size.y / float(RegionMap.ROWS))
	var origin: Vector2 = area.position + (area.size - Vector2(cell * RegionMap.COLS, cell * RegionMap.ROWS)) * 0.5
	var r: Rect2i = p["rect"] as Rect2i
	return Rect2(origin + Vector2(r.position) * cell, Vector2(r.size) * cell).grow(-0.5 if _title_mode else -3.0)


func _map_bounds() -> Rect2:
	var a: Rect2 = Rect2(Vector2.ZERO, Vector2.ZERO)
	for p: Dictionary in _region.plots:
		if not (p["rect"] as Rect2i).has_area():
			continue
		var edge: Rect2 = _plot_rect(p).grow(0.5 if _title_mode else 3.0)
		a = edge if a.size == Vector2.ZERO else a.merge(edge)
	return a


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var id: int = _plot_at((event as InputEventMouseMotion).position)
		if id != _hover:
			_hover = id
			_canvas.queue_redraw()
			_update_info()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var id: int = _plot_at((event as InputEventMouseButton).position)
		if id >= 0:
			_selected = id
			_update_buttons()
			_canvas.queue_redraw()


func _plot_at(pos: Vector2) -> int:
	for p: Dictionary in _region.plots:
		if (p["rect"] as Rect2i).has_area() and _plot_rect(p).has_point(pos):
			return int(p["id"])
	return -1


func _update_buttons() -> void:
	var p: Dictionary = _region.plots[_selected] if _selected >= 0 else {}
	var status: String = str(p.get("status", ""))
	var here: bool = _world != null and _selected == _region.current_plot
	_towns.set_pressed_no_signal(_region.computer_towns)
	if _title_mode:
		var index: int = 0
		for i: int in range(1, _plot_choice.item_count):
			if _plot_choice.get_item_id(i) == _selected:
				index = i
				break
		_plot_choice.select(index)
	_go.visible = status == "player" and (_title_mode or not here)
	_found.visible = status != "player" and _selected >= 0
	_update_info()


## Only count player cities and their recorded population; a region map has
## no census of real Mumbai or population for illustrative placeholder cities.
func _update_region_stats() -> void:
	if not _title_mode or _region == null:
		return
	var cities: int = 0
	var population: int = 0
	for p: Dictionary in _region.plots:
		if str(p["status"]) == "player" and (p["rect"] as Rect2i).has_area():
			cities += 1
			population += _display_population(p)
	_region_stats.text = "%d saved cities · %s people" % [cities, UiTheme.number(population)]


func _project_line() -> String:
	if _region.project_done():
		return "Regional airport: open. Every city of the region profits from it."
	return "Regional airport: $%s of $%s paid. %s" % [UiTheme.number(_region.project_funded), UiTheme.number(RegionMap.PROJECT_COST), "The towns put in a little each month, you can pay a share." if _region.computer_towns else "Your cities pay for it."]


func refresh() -> void:
	if _region != null and visible:
		_update_buttons()
		_update_region_stats()
		_canvas.queue_redraw()


func _update_info() -> void:
	_entry_plot = -1
	_entry_tiles.clear()
	_highway_entries.clear()
	_rail_entries.clear()
	_fund.visible = not _title_mode and not _region.project_done()
	var id: int = _selected if _title_mode and _selected >= 0 else (_hover if _hover >= 0 else _selected)
	if id < 0:
		_info.text = "Choose a plot on the map or in the list. Open a saved city or found a new one." if _title_mode else "Click a plot. Green plots are your cities.\n" + _project_line()
		return
	var p: Dictionary = _region.plots[id]
	var size_name: String = str(RegionMap.SIZE_CLASSES[int(p["class"])]["name"])
	var line: String = "%s  ·  %s plot (%d x %d tiles)" % [str(p["name"]), size_name, int(p["w"]), int(p["h"])]
	match str(p["status"]):
		"player":
			line += "  ·  your city, %s people" % UiTheme.number(_display_population(p))
			if not _plans.has(id):
				line += "\nLoading saved layout…" if _legacy_plans.has(id) else "\nSaved skyline (layout unavailable)"
			elif _title_mode and _legacy_plans.has(id):
				line += "\nChecking latest save…"
		"town":
			line += "  ·  a computer town of %s people. Build here to start your own city" % UiTheme.number(int(p["pop"]))
		_:
			line += "  ·  unclaimed plot" if _title_mode else "  ·  empty land"
	if _world != null and id == _region.current_plot:
		line += "  ·  you are here"
	var nbs: PackedStringArray = PackedStringArray()
	for nb: Dictionary in _region.neighbours_of(id):
		nbs.append("%s (%s)" % [str(nb["name"]), str(nb["side"])])
	var rich: Dictionary = _region.plot_richness(id)
	var finds: PackedStringArray = PackedStringArray()
	for k: String in ResourceSystem.KINDS:
		var lvl: int = int(rich.get(k, 0))
		if lvl > 0:
			finds.append("%s (%s)" % [String(ResourceSystem.PRODUCT[k]), ["", "some", "plenty", "very rich"][lvl]])
	if _title_mode and _site_profiles.has(id):
		var profile: Dictionary = _site_profiles[id]
		line += "\nTerrain estimate: %.1f%% dry · %.1f%% buildable" % [100.0 * float(profile["dry"]), 100.0 * float(profile["buildable"])]
		if profile["dry"] == 0.0:
			line += "\nNo dry ground in samples. Raise land before building."
		elif profile["buildable"] == 0.0:
			line += "\nNo buildable ground in samples. Flatten or raise land first."
	_info.text = line + "\nGround: " + (", ".join(finds) if not finds.is_empty() else "poor in resources") + "\nNext to: " + ", ".join(nbs)
	if _title_mode:
		if _route_summary.has(id):
			var kinds: Dictionary = _route_summary[id]
			var names: PackedStringArray = []
			if kinds["highway"]:
				names.append("highways")
			if kinds["rail"]:
				names.append("railways")
			_info.text += "\nRecorded routes: " + (" and ".join(names) if not names.is_empty() else "no highway or railway")
		elif str(p["status"]) != "player":
			_info.text += "\nNo recorded routes for this plot."
			if _starter_keys.has(id):
				var key: Array = _starter_keys[id]
				if _starter_paths.has(key):
					var routes: Dictionary = _starter_paths[key]
					_info.text += "\nStarter route preview: " + ("highway and railway" if not routes["highways"].is_empty() else "no shared route")
				else:
					_info.text += "\nChecking starter routes…"
			# Regional ports are recorded edge tiles, not historic highways or railways.
			# The simulation may lay a short stub here when the city is founded.
			var road_entries: Dictionary = {}
			for tile: Vector2i in _region.ports_into(id)["road"]:
				road_entries[tile] = true
			if not road_entries.is_empty():
				_entry_plot = id
				_entry_tiles.assign(road_entries.keys())
				_info.text += "\nNeighbour road entry: %d recorded border tile%s (circles, not a through-route)." % [_entry_tiles.size(), "" if _entry_tiles.size() == 1 else "s"]
		var route_entries: Dictionary = _region.preview_route_entries(id)
		_highway_entries.assign(route_entries["highway"])
		_rail_entries.assign(route_entries["rail"])
		if not _highway_entries.is_empty() or not _rail_entries.is_empty():
			_entry_plot = id
			_info.text += "\nRecorded neighbour border tiles: %d highway, %d railway. Not confirmed connections." % [_highway_entries.size(), _rail_entries.size()]
	else:
		_info.text += "\n" + _project_line()


func _draw_map() -> void:
	if _region == null:
		return
	var bounds: Rect2 = _map_bounds()
	if _landscape != null:
		_canvas.draw_texture_rect(_landscape, bounds, false)
	for p: Dictionary in _region.plots:
		# A plot whose land was all bought by a city next door is gone.
		if not (p["rect"] as Rect2i).has_area():
			continue
		var r: Rect2 = _plot_rect(p)
		var status: String = str(p["status"])
		var col: Color = Color(0.0, 0.0, 0.0, 0.0)
		match status:
			"player":
				col = Color(0.30, 0.80, 0.45, 0.30)
			"town":
				col = Color(0.95, 0.75, 0.30, 0.20)
			_:
				col = Color(0.1, 0.1, 0.1, 0.12)
		_canvas.draw_rect(r, col, true)
		var is_cur: bool = _world != null and int(p["id"]) == _region.current_plot
		var is_sel: bool = int(p["id"]) == _selected
		var border: Color = Color(0.95, 0.97, 1.0, 0.95) if is_cur else (UiTheme.AMBER if is_sel else Color(1, 1, 1, 0.3))
		if _plans.has(int(p["id"])):
			var textures: Dictionary = _route_plans if _title_mode and _route_toggle.button_pressed else _plans
			_canvas.draw_texture_rect(textures[int(p["id"])] as Texture2D, r, false)
		else:
			_draw_skyline(p, r)
		if _title_mode and status != "player":
			_draw_starter(int(p["id"]), r)
		_canvas.draw_rect(r, border, false, 2.0 if (is_cur or is_sel) else 1.0)
		if not _title_mode:
			_draw_richness(p, r)
		var name_col: Color = Color.WHITE if status != "free" else Color(1, 1, 1, 0.75)
		var font: Font = UiTheme.FONT_BOLD
		var letters: int = 12
		while letters > 9 and font.get_string_size(str(p["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > r.size.x - 8.0:
			letters -= 1
		_canvas.draw_string_outline(font, r.position + Vector2(6, 16), str(p["name"]), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 8, letters, 4, Color(0, 0, 0, 0.8))
		_canvas.draw_string(font, r.position + Vector2(6, 16), str(p["name"]), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 8, letters, name_col)
		if status != "free":
			_canvas.draw_string_outline(font, r.position + Vector2(6, 32), UiTheme.number(_display_population(p)), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 12, 12, 3, Color(0, 0, 0, 0.8))
			_canvas.draw_string(font, r.position + Vector2(6, 32), UiTheme.number(_display_population(p)), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 12, 12, UiTheme.TEXT)


	# Draw after all plot contents so a marker on a shared edge stays visible.
	if _title_mode and _entry_plot >= 0:
		var rect: Rect2 = _plot_rect(_region.plots[_entry_plot])
		var dims: Vector2i = _region.plot_dims(_entry_plot)
		for point: Vector2 in _entry_points(rect, dims, _entry_tiles):
			_canvas.draw_circle(point, 5.0, Color(0.1, 0.1, 0.1, 1.0))
			_canvas.draw_circle(point, 3.5, UiTheme.AMBER)
			_canvas.draw_circle(point, 1.5, Color(0.1, 0.1, 0.1, 1.0))
		# Use the existing route palette and marker shape; both colours
		# survive when the same border tile contains highway and railway.
		for point: Vector2 in _entry_points(rect, dims, _highway_entries):
			_canvas.draw_circle(point, 5.0, Color(0.1, 0.1, 0.1, 1.0))
			_canvas.draw_circle(point, 3.5, Color("#f0d394"))
		for point: Vector2 in _entry_points(rect, dims, _rail_entries):
			_canvas.draw_circle(point, 2.0, Color("#e3ded1"))


## Project the actual tile centre, including rectangular and expanded plots.
static func _entry_points(rect: Rect2, dims: Vector2i, tiles: Array[Vector2i]) -> PackedVector2Array:
	var points: PackedVector2Array = PackedVector2Array()
	if dims.x <= 0 or dims.y <= 0:
		return points
	for tile: Vector2i in tiles:
		points.append(rect.position + (Vector2(tile) + Vector2(0.5, 0.5)) / Vector2(dims) * rect.size)
	return points


func _update_route_legend() -> void:
	_route_legend.text = "Gold: highway · White: railway\nGold/white: both in one map cell\nOnly recorded routes are shown."
	if _starter_provider != null:
		_route_legend.text = "Gold: highway · White: railway\nFaded: planned starter routes"
		if _starter_thread != null or not _starter_queue.is_empty():
			_route_legend.text += " (calculating…)"
	if not _route_toggle.button_pressed:
		_route_legend.text += "\nLighter buildings: taller · Bright green: parks/open space"


## Population displayed with the same snapshot as the preview. Never use this
## preview-only field for trade, growth or any other simulation calculation.
static func _display_population(p: Dictionary) -> int:
	return int(p.get("plan_population", p["pop"])) if str(p["status"]) == "player" else int(p["pop"])


## Cache both views once, not while hovering or drawing. Legacy plans retain their
## recorded colours; a new plan can also record both kinds in the same sample.
func _cache_plan(id: int, plan: PackedByteArray) -> void:
	# A new automatic save may have identical visible bytes. Reuse only that
	# texture; population, timestamps and all other details still refresh.
	if _plan_bytes.has(id) and _plan_bytes[id] == plan:
		return
	_plan_bytes[id] = plan.duplicate()
	_plans[id] = _plan_texture(plan)
	_route_plans[id] = _plan_texture(plan, true)
	_route_summary[id] = {
		"highway": plan.has(4) or plan.has(RegionMap.PLAN_HIGHWAY_RAIL),
		"rail": plan.has(6) or plan.has(RegionMap.PLAN_HIGHWAY_RAIL),
	}


## The saved plan contains actual terrain, footprint and transport colours, not invented buildings.
static func _plan_texture(plan: PackedByteArray, routes_only: bool = false) -> ImageTexture:
	var colors: Array[Color] = [
		Color("#56764a"), Color("#28516b"), Color("#9eaa80"), Color("#aaa8a1"),
		Color("#f0d394"), Color("#4b4742"), Color("#e3ded1"), Color("#f0d394"),
		Color("#cbc8c0"), Color("#f1ece5"), Color("#4c9964"),
	]
	# Two subpixels across let both route colours survive at a shared map cell.
	var img: Image = Image.create_empty(RegionMap.PLAN_SIZE * 2, RegionMap.PLAN_SIZE, false, Image.FORMAT_RGB8)
	for y: int in range(RegionMap.PLAN_SIZE):
		for x: int in range(RegionMap.PLAN_SIZE):
			var value: int = int(plan[y * RegionMap.PLAN_SIZE + x])
			var both: bool = value == RegionMap.PLAN_HIGHWAY_RAIL
			var col: Color = colors[4 if both else mini(value, colors.size() - 1)]
			if routes_only and value not in [4, 6, RegionMap.PLAN_HIGHWAY_RAIL]:
				col = col.darkened(0.62)
			img.set_pixel(x * 2, y, col)
			img.set_pixel(x * 2 + 1, y, colors[6] if both else col)
	return ImageTexture.create_from_image(img)


## One dot per resource the plot is rich in; bigger dot, richer ground.
func _draw_richness(p: Dictionary, r: Rect2) -> void:
	var rich: Dictionary = _region.plot_richness(int(p["id"]))
	# Under the name, so that the name has the whole width.
	var x: float = r.end.x - 9.0
	for k: String in ResourceSystem.KINDS:
		var lvl: int = int(rich.get(k, 0))
		if lvl < 2:
			continue
		var c: Color = ResourceView.COLOURS[k] as Color
		var rad: float = 2.0 + float(lvl) * 0.7
		_canvas.draw_circle(Vector2(x, r.position.y + 28.0), rad + 1.0, Color(1, 1, 1, 0.85))
		_canvas.draw_circle(Vector2(x, r.position.y + 28.0), rad, Color(c.r, c.g, c.b, 1.0))
		x -= rad * 2.0 + 3.5


func _draw_skyline(p: Dictionary, r: Rect2) -> void:
	var sky: PackedFloat32Array = p["skyline"] as PackedFloat32Array
	if sky.is_empty():
		return
	var base_y: float = r.end.y - 6.0
	var max_h: float = (r.size.y - 50.0) * 0.9
	var w: float = (r.size.x - 12.0) / float(sky.size())
	var col: Color = Color(UiTheme.PANEL, 0.92) if str(p["status"]) == "player" else Color(UiTheme.CARD, 0.85)
	for i: int in range(sky.size()):
		var h: float = maxf(2.0, sky[i] * max_h)
		_canvas.draw_rect(Rect2(r.position.x + 6.0 + float(i) * w, base_y - h, w - 1.0, h), col, true)
		if h > 14.0 and str(p["status"]) == "player":
			_canvas.draw_rect(Rect2(r.position.x + 6.0 + float(i) * w + 2.0, base_y - h + 3.0, maxf(1.0, w - 5.0), 2.0), Color(1.0, 0.85, 0.5, 0.5), true)


## Read-only sampling of the actual starting terrain. Saved cities are intentionally
## excluded: their terraformed ground is painted from their own saved city plan.
static func _site_profile(land: RegionLand, origin: Vector2i, dims: Vector2i) -> Dictionary:
	var dry: int = 0
	var total: int = 0
	for y: int in range(0, dims.y, SITE_SAMPLE_STEP):
		for x: int in range(0, dims.x, SITE_SAMPLE_STEP):
			total += 1
			if land.height(origin.x + x, origin.y + y) > 0.0:
				dry += 1
	return {"dry": float(dry) / float(maxi(1, total)), "buildable": land.buildable_share(origin, dims, SITE_SAMPLE_STEP)}


## The one landscape of the region, drawn from the same heights the city maps are cut from.
func _make_landscape(land: RegionLand) -> ImageTexture:
	var step: int = 8
	var w: int = RegionMap.COLS * RegionLand.CELL_TILES / step
	var h: int = RegionMap.ROWS * RegionLand.CELL_TILES / step
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGB8)
	for y: int in range(h):
		for x: int in range(w):
			var v: float = land.height(x * step + step / 2, y * step + step / 2)
			var col: Color
			if v < 0.0:
				col = Color(0.16, 0.30, 0.42).lerp(Color(0.10, 0.20, 0.32), clampf(-v / 6.0, 0.0, 1.0))
			elif v < 0.7:
				col = Color(0.45, 0.42, 0.30)
			elif v < 7.0:
				col = Color(0.22, 0.34, 0.18).lerp(Color(0.30, 0.40, 0.20), clampf((v - 0.7) / 6.0, 0.0, 1.0))
			else:
				col = Color(0.33, 0.33, 0.27).lerp(Color(0.55, 0.54, 0.50), clampf((v - 7.0) / 8.0, 0.0, 1.0))
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)
