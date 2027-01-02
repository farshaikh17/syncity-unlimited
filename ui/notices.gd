class_name Notices
extends CanvasLayer
## News on the right: goals reached, and early warnings before something goes wrong.

signal warning_location_requested(tile: Vector2i)

const SHOW_SECONDS: float = 9.0
const MAX_SHOWN: int = 3
## Distance from the right side of the screen, or from the window that is open there.
const EDGE: float = 10.0

var _world: SimWorld
var _box: VBoxContainer
var _window: Control
var _guide: Control
var _build_dock_right: bool = false
var _drawer_open: bool = false
var _celebration: PanelContainer
var _cash_due: bool = false
var _month_due: int = -1 # a new month whose warnings still have to be looked for


func setup(p_world: SimWorld) -> void:
	_world = p_world
	_month_due = -1
	_cash_due = true
	_build_ui()
	_dismiss_celebration()
	for child: Node in _box.get_children():
		child.queue_free()
	_world.month_passed.connect(func(month: int, _t: int) -> void: _month_due = month)
	_world.tick_passed.connect(func(_t: int) -> void: _cash_due = true)
	_world.command_bus.command_dispatched.connect(func(_cmd: Dictionary) -> void: _cash_due = true)
	_world.milestones.milestone_unlocked.connect(_on_milestone)
	_world.goal_reached.connect(func(title: String, prize: int) -> void: show_notice("Goal reached: " + UiTheme.money(prize), title, UiTheme.GOOD))
	_world.event_news.connect(_show_city_event)
	_world.mission_news.connect(func(title: String, prize: int) -> void: show_notice(title, "Prize " + UiTheme.money(prize) if prize > 0 else "No harm done. It can be tried again.", UiTheme.GOOD if prize > 0 else UiTheme.WARN))
	_world.fires.fire_started.connect(_on_fire)
	_world.fires.fire_ended.connect(_on_fire_ended)
	_world.fires.incident_recorded.connect(_on_incident)
	_world.road_wear.incident_recorded.connect(_on_road_incident)


func show_notice(title: String, text: String, color: Color = UiTheme.ACCENT.lightened(0.3), category: String = "") -> void:
	if color == UiTheme.WARN or color == UiTheme.BAD:
		show_warning_at(title, text, color, CityHistory.NO_WARNING_TILE, category)
	else:
		_show_card(title, text, color, category)


func show_warning_at(title: String, text: String, color: Color, tile: Vector2i, category: String = "") -> void:
	if _world != null and not _world.history.record_warning(_world.month_count, "event:" + title, title, text, tile):
		return
	_show_warning_card(title, text, color, tile, category)


func _show_warning_card(title: String, text: String, color: Color, tile: Vector2i, category: String = "") -> void:
	var content: VBoxContainer = _show_card(title, text, color, category, tile)
	var panel: Control = content.get_parent().get_parent() as Control
	var local: bool = _world != null and _world.terrain.in_tile_bounds(tile.x, tile.y)
	var label: String = "Go to location" if local else "City-wide overview"
	var locate: Button = UiTheme.button(label, func() -> void:
		warning_location_requested.emit(tile if local else CityHistory.NO_WARNING_TILE)
		panel.hide()
		panel.queue_free())
	locate.name = "WarningLocation"
	locate.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	UiTheme.enable_keyboard(locate)
	content.add_child(locate)


func _show_card(title: String, text: String, color: Color, category: String = "", site: Vector2i = CityHistory.NO_WARNING_TILE) -> VBoxContainer:
	for shown: Node in _box.get_children():
		var same_warning: bool = shown.get_meta("title", "") == title and shown.get_meta("warning_tile", CityHistory.NO_WARNING_TILE) == site
		if same_warning and not shown.is_queued_for_deletion():
			_box.remove_child(shown)
			shown.queue_free()
	while _box.get_child_count() >= MAX_SHOWN:
		var oldest: Node = _box.get_child(0)
		if oldest == _celebration:
			_dismiss_celebration()
		else:
			_box.remove_child(oldest)
			oldest.queue_free()
	var panel: PanelContainer = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_meta("title", title)
	panel.set_meta("category", category)
	panel.set_meta("warning_tile", site)
	var look: StyleBoxFlat = WheelStyle.box(WheelStyle.ground(), 8, 14.0, true)
	look.border_color = color
	look.border_width_left = 4
	look.shadow_color = Color(0, 0, 0, 0.3)
	look.shadow_size = 12
	panel.add_theme_stylebox_override("panel", look)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTheme.ICON_LABEL_GAP)
	panel.add_child(row)
	var mark: MarginContainer = MarginContainer.new()
	mark.add_theme_constant_override("margin_top", UiTheme.SPACE_6)
	mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(mark)
	var dot: Panel = Panel.new()
	dot.custom_minimum_size = Vector2.ONE * UiTheme.WARNING_DOT_SIZE
	dot.add_theme_stylebox_override("panel", UiTheme.box(color, UiTheme.RADIUS_BADGE, 0))
	mark.add_child(dot)
	for passive: Control in [row, mark, dot]:
		passive.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col: VBoxContainer = VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", UiTheme.SPACE_6)
	row.add_child(col)
	if not category.is_empty():
		col.add_child(UiTheme.label(category, UiTheme.FONT_SMALL, UiTheme.MUTED))
	var headline: Label = UiTheme.label(title, UiTheme.FONT_SECTION + 3)
	headline.add_theme_font_override("font", WheelStyle.title_font())
	headline.uppercase = true
	headline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	headline.custom_minimum_size.x = 270
	col.add_child(headline)
	var body: Label = UiTheme.label(text, UiTheme.FONT_SMALL)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(270, 0)
	col.add_child(body)
	_box.add_child(panel)
	if is_inside_tree():
		var tween: Tween = panel.create_tween()
		panel.set_meta("notice_tween", tween)
		tween.tween_interval(SHOW_SECONDS)
		if not UiTheme.reduce_motion:
			tween.tween_property(panel, "modulate:a", 0.0, 0.6)
		tween.tween_callback(panel.queue_free)
	return col


func _show_city_event(title: String, text: String) -> void:
	show_notice(title, text, UiTheme.GOOD, "City event")


func show_photo_result(path: String) -> void:
	if path.is_empty():
		show_notice("Could not save photo", "Check the available disk space and try again.", UiTheme.BAD, "Photo")
	else:
		show_notice("Photo saved", path, UiTheme.GOOD, "Photo")


## Messages sit at the top right, and step aside while a window is open there.
func make_room_for(window: Control) -> void:
	_window = window


## A right-docked window may span the centre as well. The right edge also identifies the wide City Hall dock;
## a genuinely centred settings window keeps the existing placement.
static func distance_from_right(window_area: Rect2, screen_width: float) -> float:
	return screen_width - window_area.position.x + EDGE if window_area.position.x > screen_width * 0.5 or window_area.end.x >= screen_width - 2.0 * EDGE else EDGE


## The build rail may move to either edge. Its open drawer is also reserved.
func set_build_dock(right: bool, drawer_open: bool) -> void:
	_build_dock_right = right
	_drawer_open = drawer_open


func avoid_guide(panel: Control) -> void:
	_guide = panel


## Rightmost available strip wide enough for a notice, after subtracting
## the rail and any overlapping report/guide. A negative result means wait
## until a panel closes rather than clipping a warning behind it.
static func notice_right(screen_width: float, width: float, dock_right: bool, drawer_open: bool, obstacles: Array[Rect2]) -> float:
	var occupied: float = UiTheme.SCREEN_EDGE + BottomToolbar.RAIL_WIDTH + BottomToolbar.DOCK_GAP
	if drawer_open:
		occupied += BottomToolbar.DRAWER_WIDTH + BottomToolbar.DOCK_GAP
	var left_edge: float = EDGE if dock_right else occupied
	var right_edge: float = screen_width - occupied if dock_right else screen_width - EDGE
	var strips: Array[Vector2] = [Vector2(left_edge, right_edge)]
	for obstacle: Rect2 in obstacles:
		var next: Array[Vector2] = []
		for strip: Vector2 in strips:
			if obstacle.end.x + EDGE <= strip.x or obstacle.position.x - EDGE >= strip.y:
				next.append(strip)
			else:
				next.append(Vector2(strip.x, minf(strip.y, obstacle.position.x - EDGE)))
				next.append(Vector2(maxf(strip.x, obstacle.end.x + EDGE), strip.y))
		strips = next
	var best: float = -1.0
	for strip: Vector2 in strips:
		if strip.y - strip.x >= width:
			best = maxf(best, strip.y)
	return best


func _place() -> void:
	var screen: Vector2 = _box.get_viewport_rect().size
	var width: float = maxf(298.0, _box.get_combined_minimum_size().x)
	# The adviser chip occupies the line at y=154. Start below it, so
	# even a three-card stack never covers its button.
	var top: float = UiTheme.WINDOW_TOP + 122.0
	var bottom: float = top + maxf(_box.size.y, 300.0)
	var obstacles: Array[Rect2] = []
	for panel: Control in [_window, _guide]:
		if is_instance_valid(panel) and panel.is_visible_in_tree():
			var rect: Rect2 = panel.get_global_rect()
			if rect.position.y < bottom and rect.end.y > top:
				obstacles.append(rect)
	var right: float = notice_right(screen.x, width, _build_dock_right, _drawer_open, obstacles)
	var can_show: bool = right >= 0.0
	_box.visible = can_show
	# Deferred warnings keep their remaining display time, rather than
	# quietly expiring while a wide report leaves no usable strip.
	for child: Node in _box.get_children():
		var tween: Tween = child.get_meta("notice_tween", null) as Tween
		if tween != null and tween.is_valid():
			if can_show and not tween.is_running():
				tween.play()
			elif not can_show and tween.is_running():
				tween.pause()
	if not can_show:
		return
	var away: float = screen.x - right
	if not is_equal_approx(_box.offset_right, -away):
		_box.offset_left += -away - _box.offset_right
		_box.offset_right = -away
	_box.offset_top = top


func _on_fire(building_id: int) -> void:
	var f: Dictionary = _world.fires.burning.get(building_id, {}) as Dictionary
	var helped: bool = int(f.get("arrive", -1)) >= 0
	show_warning_at("Fire!", "Fire engines are on their way." if helped else "No fire engine can reach it. Build a fire station closer by.", UiTheme.WARN, f.get("origin", CityHistory.NO_WARNING_TILE))


func _on_fire_ended(_building_id: int, saved: bool) -> void:
	if saved:
		show_notice("Fire put out", "The building was saved.", UiTheme.GOOD)


func _on_incident(incident: Dictionary) -> void:
	var lost: bool = str(incident["outcome"]) == "lost"
	var text: String = ("The fire burnt the building down. " if lost else "") + str(incident["why"])
	if int(incident["bill"]) > 0:
		text += " The engine came late: repairs cost %s." % UiTheme.money(int(incident["bill"]))
	if not text.strip_edges().is_empty() and (lost or int(incident["bill"]) > 0):
		show_notice("Help came too late" if not lost else "Building lost to fire", text.strip_edges(), UiTheme.BAD)


func _on_road_incident(incident: Dictionary) -> void:
	if str(incident["why"]).is_empty():
		return
	show_warning_at("Road accident", str(incident["why"]), UiTheme.WARN, incident["tile"])


func _on_milestone(id: String, title: String) -> void:
	var keys: Array = []
	for milestone: Dictionary in _world.milestones.milestones:
		if str(milestone["id"]) == id:
			keys = milestone.get("unlocks", []) as Array
			break
	_dismiss_celebration()
	_celebration = PanelContainer.new()
	_celebration.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glass: StyleBoxFlat = UiTheme.window_box(UiTheme.SPACE_12)
	glass.border_width_top = 2
	glass.border_color = Color(UiTheme.AMBER, 0.85)
	_celebration.add_theme_stylebox_override("panel", glass)
	var column: VBoxContainer = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.custom_minimum_size.x = 280
	column.add_theme_constant_override("separation", UiTheme.SPACE_8)
	_celebration.add_child(column)
	var header: HBoxContainer = HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(header)
	var award: ToolIcon = ToolIcon.create("rewards", 22.0, UiTheme.AMBER)
	header.add_child(award)
	var title_label: Label = UiTheme.label(title, UiTheme.FONT_HEADING_LARGE)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_label)
	var close_button: Button = UiTheme.close_button(_dismiss_celebration)
	UiTheme.enable_keyboard(close_button)
	header.add_child(close_button)

	var items: Array[Dictionary] = _unlock_items(keys)
	if not items.is_empty():
		column.add_child(UiTheme.label("Available to build", UiTheme.FONT_SMALL, UiTheme.MUTED))
		var previews: HBoxContainer = HBoxContainer.new()
		previews.mouse_filter = Control.MOUSE_FILTER_IGNORE
		previews.add_theme_constant_override("separation", UiTheme.SPACE_6)
		column.add_child(previews)
		for i: int in range(mini(items.size(), 3)):
			var item: Dictionary = items[i]
			var tile: VBoxContainer = VBoxContainer.new()
			tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tile.custom_minimum_size.x = 90
			previews.add_child(tile)
			var picture: CardPicture = CardPicture.create(CardPicture.id_of(item))
			picture.custom_minimum_size.y = 48
			tile.add_child(picture)
			var name: Label = UiTheme.label(str(item["label"]), UiTheme.FONT_SMALL)
			name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tile.add_child(name)
		if items.size() > 3:
			column.add_child(UiTheme.label("+ %d more in the build menu" % (items.size() - 3), UiTheme.FONT_SMALL, UiTheme.MUTED))
	while _box.get_child_count() >= MAX_SHOWN:
		var oldest: Node = _box.get_child(0)
		_box.remove_child(oldest)
		oldest.queue_free()
	_box.add_child(_celebration)
	var tween: Tween = _celebration.create_tween()
	_celebration.set_meta("notice_tween", tween)
	if not UiTheme.reduce_motion:
		_celebration.modulate.a = 0.0
		tween.tween_property(_celebration, "modulate:a", 1.0, 0.20)
	tween.tween_interval(SHOW_SECONDS)
	if not UiTheme.reduce_motion:
		tween.tween_property(_celebration, "modulate:a", 0.0, 0.30)
	var shown: PanelContainer = _celebration
	tween.tween_callback(func() -> void:
		if _celebration == shown:
			_dismiss_celebration())


func _dismiss_celebration() -> void:
	if is_instance_valid(_celebration):
		if _celebration.get_parent() == _box:
			_box.remove_child(_celebration)
		_celebration.queue_free()
	_celebration = null


func _unhandled_key_input(event: InputEvent) -> void:
	if is_instance_valid(_celebration) and event.is_action_pressed("ui_cancel"):
		_dismiss_celebration()
		get_viewport().set_input_as_handled()


## Build-menu names for unlock keys such as "zone_medium" or "police_station".
static func names_for(keys: Array) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for item: Dictionary in _unlock_items(keys):
		out.append(str(item["label"]))
	return out


static func _unlock_items(keys: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for category: Variant in BottomToolbar.ITEMS.keys():
		for item: Dictionary in (BottomToolbar.ITEMS[category] as Array):
			var key: String = str(item.get("road", item.get("service", item.get("transit", ""))))
			if item.has("zone"):
				key = ["", "zone_low", "zone_medium", "zone_high"][Zones.density_of(int(item["zone"]))]
			if keys.has(key):
				out.append(item)
	return out


func _process(_delta: float) -> void:
	if _box != null:
		_place()
	if not visible:
		return
	if _month_due >= 0 and FrameShare.claim():
		var month: int = _month_due
		_month_due = -1
		_cash_due = false
		_on_month(month, 0)
	elif _cash_due and FrameShare.claim():
		_cash_due = false
		_show_cash_if_due()


## Only the first visit to a new, more urgent level raises a cash warning.
func _show_cash_if_due() -> bool:
	var months: int = _world.budget.cash_months(_world)
	var level: int = BudgetSystem.cash_risk_level(months)
	if level <= _world.budget.cash_warning_seen_level:
		return false
	var warning: Dictionary = CashWarning.describe(_world)
	_world.budget.cash_warning_seen_level = level
	# A more urgent warning replaces the older cash card instead of stacking them.
	for shown: Node in _box.get_children():
		if str(shown.get_meta("category", "")) == "City finances":
			_box.remove_child(shown)
			shown.queue_free()
	_world.history.record_warning(_world.month_count, str(warning["id"]) + ":" + str(level), str(warning["title"]), str(warning["text"]))
	_show_warning_card(str(warning["title"]), str(warning["text"]), UiTheme.WARN, CityHistory.NO_WARNING_TILE, "City finances")
	return true


func _on_month(month: int, _tick: int) -> void:
	var cash_shown: bool = _show_cash_if_due()
	var rows: Array[Dictionary] = find_warnings(_world)
	for row: Dictionary in rows:
		if not _world.history.active_warning_ids.has(str(row["id"])):
			row["tile"] = warning_tile(_world, str(row["id"]))
	var added: Array[Dictionary] = _world.history.record_warning_episodes(month, rows)
	# Keep the toast calm; every other new warning is still available in the list.
	if not cash_shown and not added.is_empty():
		var first: Dictionary = added[0]
		_show_warning_card(str(first["title"]), str(first["text"]), UiTheme.WARN, first.get("tile", CityHistory.NO_WARNING_TILE))


## Point to evidence, not a guessed building. Citywide warnings get an overview.
static func warning_tile(world: SimWorld, id: String) -> Vector2i:
	var target: Vector2i = CityHistory.NO_WARNING_TILE
	var best: float = 0.0
	match id:
		"no_highway_connection":
			return CityStart.highway_anchor_tile(world)
		"landfill_full":
			for site: Dictionary in world.services.active_landfills():
				var fraction: float = world.services.landfill_fraction(site)
				if fraction >= 0.75 and fraction > best:
					best = fraction
					target = site["origin"]
		"old_plant", "dirty_water":
			for site: Dictionary in world.utilities.utility_buildings.values():
				if site.has("broken"):
					continue
				var tile: Vector2i = site["origin"]
				var score: float = 0.0
				if id == "old_plant":
					score = 1.0 - world.utilities.wear(site, world.month_count)
				elif str(world.utilities.get_def(str(site["def_id"])).get("kind", "")) == "water_source":
					score = world.civics.water_pollution_at(tile.x, tile.y)
				if score > best:
					best = score
					target = tile
		"power", "water":
			for b: Dictionary in world.buildings.values():
				var use: float = float(b.get(id + "_use", 0))
				if not bool(b.get("has_" + id, true)) and use > best:
					best = use
					target = b["origin"]
		"deliveries":
			for tile: Vector2i in world.road_graph.road_tiles:
				var congestion: float = world.traffic_layer.get_value(tile.x, tile.y)
				if congestion > best:
					best = congestion
					target = tile
	return target


## Use the actual occupied city for city-wide warnings, not an arbitrary lot.
static func warning_overview_tile(world: SimWorld) -> Vector2i:
	var total: Vector2 = Vector2.ZERO
	var count: int = 0
	for sites: Dictionary in [world.buildings, world.services.service_buildings, world.utilities.utility_buildings]:
		for site: Dictionary in sites.values():
			total += Vector2(site["origin"])
			count += 1
	if count > 0:
		return Vector2i(total / float(count))
	var anchor: Vector2i = CityStart.highway_anchor_tile(world)
	return anchor if world.terrain.in_tile_bounds(anchor.x, anchor.y) else Vector2i(world.width / 2, world.height / 2)


## How late deliveries are before the player is told, see TrafficSystem.freight_late.
const LATE_DELIVERIES: float = 0.3

## Most urgent first.
static func find_warnings(world: SimWorld) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var hw_line: String = CityStart.connection_status_line(world)
	if not hw_line.is_empty():
		out.append({"id": "no_highway_connection", "title": "Not connected to the highway", "text": hw_line})
	var pop: int = world.demand_model.pop_total
	var cash: Dictionary = CashWarning.describe(world)
	if not cash.is_empty():
		out.append(cash)
	var power: Dictionary = world.utilities.get_balance(world, "power_plant")
	var waits: Array[String] = world.utilities.growth_waits
	if waits.has("power") or int(power["use"]) > int(power["supply"]) * 9 / 10:
		out.append({"id": "power", "title": "Not enough power" if int(power["use"]) > int(power["supply"]) else "Power is almost used up", "text": "%d used of %d.%s Build another power plant beside a road." % [int(power["use"]), int(power["supply"]), " New buildings wait for more." if waits.has("power") else ""]})
	var water: Dictionary = world.utilities.get_balance(world, "water_source")
	if waits.has("water") or int(water["use"]) > int(water["supply"]) * 9 / 10:
		out.append({"id": "water", "title": "Not enough water" if int(water["use"]) > int(water["supply"]) else "Water is almost used up", "text": "%d used of %d.%s Build another water tower or pump." % [int(water["use"]), int(water["supply"]), " New buildings wait for more." if waits.has("water") else ""]})
	if pop >= 60:
		var jobs: int = world.demand_model.jobs_c + world.demand_model.jobs_i + world.demand_model.landmark_jobs
		var workers: int = world.demand_model.worker_total
		if jobs < workers * 8 / 10:
			out.append({"id": "jobs", "title": "Many people can't find work", "text": "%d jobs for %d workers. Zone more industry and shops." % [jobs, workers]})
	if world.services.burial_shortage:
		out.append({"id": "burial", "title": "The city needs more burial places", "text": "Build a cemetery or crematorium to protect public health."})
	var age_group: String = world.aging.needs_warning(world.civics.age_need_shortfalls)
	if not age_group.is_empty():
		var advice: Dictionary = {
			"children": "Build schools and add playgrounds or sports fields.",
			"adults": "Make jobs easier to reach and add entertainment venues or hold an event.",
			"elderly": "Build clinics and quiet parks. Add day centres or care homes when available.",
		}
		out.append({"id": "age_needs", "title": "%s need more support" % age_group.capitalize(), "text": advice[age_group]})
	if world.civics.garbage_stress > 0.25:
		out.append({"id": "rubbish", "title": "Garbage is piling up", "text": "Nobody collects all of it. Build a landfill away from homes, or a recycling centre."})
	elif world.options.resources_run_out and world.services.active_landfills().any(
		func(site: Dictionary) -> bool: return world.services.landfill_fraction(site) >= 0.75
	):
		out.append({"id": "landfill_full", "title": "A landfill is running out of room", "text": "Build a recycling centre or another landfill before it fills."})
	if (pop >= 900 or (pop >= 100 and world.fires.fires_total > 0)) and engines_missing(world):
		out.append({"id": "fire", "title": "No fire station", "text": "A single fire can burn down a whole street. Build a fire station."})
	if world.civics.dirty_water > 0.3:
		out.append({"id": "dirty_water", "title": "The tap water is dirty", "text": "People get ill from it. Build a water treatment plant, or move pumps away from factories and landfills."})
	if pop >= 500 and world.traffic.freight_late > LATE_DELIVERIES:
		out.append({"id": "deliveries", "title": "Deliveries are stuck in traffic", "text": "Shops and factories pay up to %d in 100 less tax because trucks arrive late. Widen the full roads in the Traffic window, or give trucks another way." % roundi(Goods.LATE_COST * world.traffic.freight_late * 100.0)})
	var gone: float = float(world.demand_model.staying_away.get("homes", 0.0))
	if pop >= 200 and gone >= 0.08 and MovingOut.average_tax(world, Zones.Category.RESIDENTIAL) > 10.0:
		out.append({"id": "leaving", "title": "People are moving away", "text": "About %d in 100 homes will stand empty, mostly because of high taxes. Lower them in City Hall and people come back." % roundi(gone * 100.0)})
	if pop >= 500 and world.civics.rating < 30.0:
		out.append({"id": "rating", "title": "People are unhappy with you", "text": "Some of them are leaving. What bothers them most: %s." % worst_opinion(world)})
	if not world.demand_model.held_back.is_empty():
		var key: String = world.demand_model.held_back[0]
		out.append({"id": "held_back_" + key, "title": "Growth is held back", "text": str(DemandModel.LIMIT_HELP.get(key, "")) + " Open Demand (or press N) for details."})
	if waits.has("clean_air"):
		out.append({"id": "clean_air", "title": "Laboratories want clean air", "text": "%d high-tech jobs could come, but the air over your industry is too dirty. Zone medium or high industry away from the factories." % roundi(world.demand_model.get_kind_demand("high_tech"))})
	var full: String = nowhere_to_build(world)
	if full != "":
		out.append({"id": "no_plots", "title": "Nowhere left to build", "text": "The city wants more %s, but every zoned plot is taken. Zone new land, or zone old streets denser." % full})
	var worn: int = world.utilities.count_worn_out(world.month_count)
	if worn > 0:
		out.append({"id": "old_plant", "title": "An old power plant is failing", "text": "It makes less power every year. Build a new one and bulldoze the old one."})
	return out


## What the city wants most while no plot for it is empty: "homes", "shops and offices", "industry", or "" when there is room.
static func nowhere_to_build(world: SimWorld) -> String:
	var d: DemandModel = world.demand_model
	if d.pop_total < 200 or d.force_high:
		return ""
	var best: float = 0.25
	var out: String = ""
	for item: Array in [["homes", Zones.Category.RESIDENTIAL, d.bar_r], ["shops and offices", Zones.Category.COMMERCIAL, d.bar_c], ["industry", Zones.Category.INDUSTRIAL, d.bar_i]]:
		if float(item[2]) > best and int(d.empty_plots.get(item[1], 1)) == 0:
			best = float(item[2])
			out = str(item[0])
	return out


static func engines_missing(world: SimWorld) -> bool:
	return world.milestones.is_unlocked("fire_station") and world.fires.engines(world) == 0


static func worst_opinion(world: SimWorld) -> String:
	var worst: String = "everything"
	var points: float = 0.0
	for k_v: Variant in world.civics.opinions.keys():
		if float(world.civics.opinions[k_v]) < points:
			points = float(world.civics.opinions[k_v])
			worst = str(k_v).to_lower()
	return worst


func _build_ui() -> void:
	if _box != null:
		return
	# Under the build menu and the windows, over the city.
	layer = 0
	_box = VBoxContainer.new()
	_box.theme = UiTheme.get_theme()
	_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_box.grow_vertical = Control.GROW_DIRECTION_END
	_box.offset_right = -EDGE
	_box.offset_top = UiTheme.WINDOW_TOP
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
