class_name AdvisorPanel
extends CanvasLayer
## The mayor's advisor at the top names what to fix next. Below it are the advisors down the left side. A badge shows up when something needs attention; the round button brings out all seven. Click one for specific advice,
## with a button to look at the place and another to open the right build tool.

signal look_requested(tile: Vector2i)
signal tool_requested(category: String, item_label: String)
signal budget_requested()

const NONE: int = -1
const NEXT: int = -2
const TODO: int = -3
const DIRECTORY: int = -4
const CHANGE_REFRESH_DELAY: float = 0.25
const MOOD_COLORS: Array[Color] = [Color(0.46, 0.84, 0.52), Color(0.45, 0.70, 0.95), Color(1.0, 0.77, 0.32), Color(1.0, 0.42, 0.36)]
const MOOD_WORDS: Array[String] = ["All is well", "Something to know", "Needs attention", "Urgent"]

const TIP_SUMMARIES: Dictionary = {
	"no_power_plots": ["Empty plots need power.", "Connect them to a plant."],
	"no_water_plots": ["Empty plots need water.", "Add a tower or pump."],
	"zones_no_road": ["Some zones have no road.", "Build along the edge."],
	"debt": ["The city is in debt.", "Raise taxes or trim spending."],
	"net_loss": ["The city loses money each month.", "Review the budget."],
	"net_gain": ["The city has a surplus.", "See income and costs in the budget."],
	"loans": ["Loans are still outstanding.", "Pay them down when you can."],
	"low_funds": ["Cash is running low.", "A loan can fund more building."],
	"service_cost_high": ["Services cost a lot for this city.", "Expand them as the city grows."],
	"police_coverage": ["Some buildings lack police coverage.", "Build a station near the marked area."],
	"fire_coverage": ["Some buildings lack fire coverage.", "Build a station near the marked area."],
	"burning": ["Buildings are on fire.", "Add a fire station nearby."],
	"fire_loss": ["Fires have destroyed buildings.", "Add engines or closer stations."],
	"crime_high": ["Crime is high in this area.", "Add police coverage nearby."],
	"safe": ["The streets are quiet.", "Police and fire coverage is good."],
	"health_coverage": ["Some homes are far from a clinic.", "Build a clinic nearby."],
	"school_coverage": ["Some homes lack a nearby school.", "Build a school nearby."],
	"low_health": ["Public health is low.", "Improve care, air and water."],
	"low_education": ["Education levels are low.", "Build a high school."],
	"dirty_water": ["Tap water is polluted.", "Add treatment and protect water sources."],
	"healthy": ["Clinics and schools serve the city.", "Check their coverage as the city grows."],
	"slow_commute": ["Commutes are slow.", "Improve links between homes and jobs."],
	"road_jam": ["A road is congested.", "Widen it or add another route."],
	"station_crowd": ["A transport stop is crowded.", "Add vehicles or upgrade stations."],
	"heritage_offer": ["An old building can be protected.", "Protect it, or let it change."],
	"unemployment": ["Some workers can't reach jobs.", "Connect jobs or zone them closer."],
	"flowing": ["Traffic is flowing.", "No roads are jammed."],
	"no_power": ["Some buildings have no power.", "Connect them to a power plant."],
	"no_water": ["Some tall buildings have no water.", "Connect a tower or pump."],
	"power_near_capacity": ["Power supply is nearly full.", "Build another plant."],
	"water_near_capacity": ["Water supply is nearly full.", "Add a tower or pump."],
	"rubbish_pile": ["Garbage is piling up.", "Add a landfill or recycling centre."],
	"rubbish_capacity": ["Garbage capacity is too low.", "Add a landfill or recycling centre."],
	"connected": ["Utilities are keeping up.", "Buildings have power and water."],
	"dirty_air_homes": ["Pollution is reaching homes.", "Add parks and separate heavy industry."],
	"air_pollution": ["Air pollution is building up.", "Plant parks and trees nearby."],
	"no_park": ["The city has no parks.", "Build one to improve the area."],
	"clean_air": ["The air is clean.", "Keep pollution away from homes."],
	"abandoned": ["Some buildings are abandoned.", "Inspect one to see what went wrong."],
	"demand_high": ["Demand is strong in some zones.", "Check demand and zone by serviced roads."],
	"demand_low": ["Some zones have little demand.", "Check demand before adding more."],
	"empty_land": ["The city is empty.", "Lay roads, zone and add utilities."],
	"balanced": ["Growth is steady.", "Zone beside serviced roads."],
}

var advice: Array[Dictionary] = []

var _world: SimWorld
var _advisers: Advisors
var _last_month: int = 0
var _faces: Array[AdvisorFace] = []
var _panel: PanelContainer
var _title: Label
var _list: VBoxContainer
## The advisor whose window is open, NONE, or NEXT for the mayor's advisor.
var _open_id: int = NONE
var _due: bool = false
var _refresh_delay: float = 0.0
var _column: VBoxContainer
var _all: Button
var _scroll: ScrollContainer
var _chip: PanelContainer
var _chip_label: Label
var _chip_icon: ToolIcon
var _build_dock_right: bool = false
var _shown: Dictionary = {} # New tips currently open; never repeated as new after closing.
var _new_button: Button
var _todo_button: Button
var _directory_button: Button
var _silence_button: Button
var _confirm_silence: bool = false
var _avoid_window: Control


func setup(p_world: SimWorld) -> void:
	if _world != null:
		_watch_world(false)
	_shown.clear()
	_open_id = NONE
	_world = p_world
	_advisers = p_world.advisors
	_last_month = p_world.month_count
	_build_ui()
	_panel.visible = false
	_watch_world(true)
	refresh()


func _watch_world(connect_signals: bool) -> void:
	var changes: Array[Signal] = [_world.road_tiles_changed, _world.zones_changed, _world.building_state_changed,
		_world.utilities_changed, _world.services_changed, _world.rules_changed]
	if connect_signals:
		_world.month_passed.connect(_on_month_passed)
		for changed: Signal in changes:
			changed.connect(_queue_refresh)
	else:
		_world.month_passed.disconnect(_on_month_passed)
		for changed: Signal in changes:
			changed.disconnect(_queue_refresh)


func _on_month_passed(month: int, _tick: int) -> void:
	_last_month = month
	_due = true
	_refresh_delay = 0.0


func _queue_refresh(_change: Variant = null) -> void:
	if not _due:
		_due = true
		_refresh_delay = CHANGE_REFRESH_DELAY


func _process(delta: float) -> void:
	if not _due:
		return
	_refresh_delay -= delta
	if _refresh_delay <= 0.0 and FrameShare.claim():
		refresh()


func refresh() -> void:
	_due = false
	if _world == null:
		return
	advice = _advisers.evaluate(_world, _last_month)
	for i: int in range(_faces.size()):
		_faces[i].mood = _advisers.mood_of_state(i)
		_faces[i].queue_redraw()
	_show_faces()
	if _open_id >= 0:
		_show_advisor(_open_id)
	elif _open_id == NEXT:
		_show_next()
	elif _open_id == TODO:
		_show_todo()
	elif _open_id == DIRECTORY:
		_show_directory()


## At most this many faces stay on the city, the most urgent ones first.
const FACES_SHOWN: int = 3


func _pending_tips() -> Array[Dictionary]:
	var items: Array[Dictionary] = _advisers.new_tips(advice)
	if _open_id == NEXT and not _advisers.tips_silenced:
		for a: Dictionary in Advisors.actionable(advice):
			if _shown.has(Advisors.tip_key(a)) and not items.has(a):
				items.append(a)
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["severity"]) != int(b["severity"]):
			return int(a["severity"]) > int(b["severity"])
		return Advisors.FIRST_TO_FIX.find(int(a["advisor"])) < Advisors.FIRST_TO_FIX.find(int(b["advisor"])))
	return items


func _show_faces() -> void:
	var count: int = _pending_tips().size()
	var todo: int = _advisers.todo_tips(advice).filter(func(a: Dictionary) -> bool: return not _shown.has(Advisors.tip_key(a))).size()
	if _chip_label != null:
		if _advisers.tips_silenced:
			_chip_label.text = "Advisers muted · To-do"
		elif count > 0:
			_chip_label.text = "%d new tip%s from your advisers" % [count, "" if count == 1 else "s"]
		elif todo > 0:
			_chip_label.text = "To-do list · %d" % todo
		else:
			_chip_label.text = "Advisers · All looks good"
		_place_chip.call_deferred()
	if _new_button != null:
		_new_button.text = "New tips (%d)" % count
		_new_button.disabled = _advisers.tips_silenced
		_todo_button.text = "To-do list (%d)" % todo
		_new_button.set_pressed_no_signal(_open_id == NEXT)
		_todo_button.set_pressed_no_signal(_open_id == TODO)
		_directory_button.set_pressed_no_signal(_open_id == DIRECTORY or _open_id >= 0)
		_silence_button.visible = not _advisers.tips_silenced
		_silence_button.text = "Confirm permanent silence" if _confirm_silence else "Silence new tips permanently"
	for face: AdvisorFace in _faces:
		face.visible = false


func _leave_view() -> void:
	_shown.clear()
	_confirm_silence = false


func toggle(id: int) -> void:
	if _open_id == id:
		_close()
	else:
		_leave_view()
		_show_advisor(id)


func toggle_next() -> void:
	if is_open():
		_close()
	else:
		refresh()
		if _advisers.tips_silenced or _advisers.new_tips(advice).is_empty():
			_show_todo()
		else:
			_show_next()


func _open_new() -> void:
	if _open_id == NEXT:
		_show_faces()
		return
	_leave_view()
	_show_next()


func _open_todo() -> void:
	_leave_view()
	_show_todo()


func _open_directory() -> void:
	_leave_view()
	_show_directory()


func _request_silence() -> void:
	if not _confirm_silence:
		_confirm_silence = true
		_show_faces()
		return
	_advisers.silence_tips()
	_open_todo()


func is_open() -> bool:
	return _panel != null and _panel.visible


func advice_for(id: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for a: Dictionary in advice:
		if int(a["advisor"]) == id:
			out.append(a)
	return out


## Category and label of the toolbar card that builds this thing, or an empty array.
static func toolbar_card(tool: String) -> Array[String]:
	if tool.is_empty():
		return []
	for cat_v: Variant in BottomToolbar.ITEMS.keys():
		for item: Dictionary in (BottomToolbar.ITEMS[cat_v] as Array):
			if str(item.get("service", item.get("road", ""))) == tool:
				return [str(cat_v), str(item["label"])]
	return []


func _close() -> void:
	_leave_view()
	_open_id = NONE
	_panel.visible = false
	_show_faces()


func _show_advisor(id: int) -> void:
	_open_id = id
	_panel.visible = true
	_show_faces()
	var items: Array[Dictionary] = advice_for(id)
	for item: Dictionary in Advisors.actionable(items):
		_advisers.remember_tip(item)
	_show_faces()
	var s: AdvisorState = _advisers.advisor_state(id)
	var mood: int = _advisers.mood_of_state(id)
	_title.text = "%s, %s" % [Advisors.NAMES[id], Advisors.TITLES[id]]
	_title.add_theme_color_override("font_color", WheelStyle.on_accent())
	_clear_list()
	_list.add_child(UiTheme.label(MOOD_WORDS[mood], UiTheme.FONT_SMALL, UiTheme.MUTED))
	# Agenda: what this adviser cares about most.
	_list.add_child(UiTheme.label("Agenda: %s" % [Advisors.AGENDA[id]], UiTheme.FONT_CAPTION))
	# Interruption limit: at most one proposal per PROPOSAL_MONTH_GAP game months,
	# urgent problems excepted.
	if s != null:
		var gap: int = _advisers.PROPOSAL_MONTH_GAP
		var wait: int = gap - (_last_month - s.last_proposal_month)
		var due: bool = wait <= 0
		var urgent: bool = false
		for p in s.problems:
			if p.severity == Advisors.Severity.URGENT:
				urgent = true
				break
		var limit_text: String
		if not s.proposals_enabled:
			limit_text = "Proposals: off"
		elif due or urgent:
			limit_text = "Proposals: allowed now"
		else:
			limit_text = "Proposals: next in %d month(s)" % [wait]
		_list.add_child(UiTheme.label(limit_text, UiTheme.FONT_CAPTION))
	# Fire or hire the adviser.
	if s != null:
		if s.dismissed:
			_list.add_child(UiTheme.button("Hire adviser ($%d)" % [Advisors.HIRE_COST], func() -> void:
				if _world.command_bus.hire_advisor(id, Advisors.HIRE_COST):
					refresh()))
		else:
			_list.add_child(UiTheme.button("Fire adviser", func() -> void:
				if _world.command_bus.fire_advisor(id):
					refresh()))
	if items.is_empty():
		_list.add_child(_wrapped("I have nothing to report yet. Build something and ask me again."))
	_fill(items, false)
	_show_proposal_buttons(id)


func _show_proposal_buttons(id: int) -> void:
	var s: AdvisorState = _advisers.advisor_state(id)
	if s == null or s.proposal.is_empty():
		return
	var prop: Dictionary = s.proposal
	_list.add_child(UiTheme.label("Proposal: %s at %s" % [str(prop.get("what", "")), str(prop.get("where", ""))], UiTheme.FONT_SMALL))
	_list.add_child(UiTheme.label("%s: %s" % [str(prop.get("kind", "")), str(prop.get("drawback", ""))], UiTheme.FONT_CAPTION))
	_list.add_child(UiTheme.button("Approve", func() -> void:
		if _advisers.approve(id, _world):
			refresh()
		))
	_list.add_child(UiTheme.button("Reject", func() -> void:
		if _advisers.reject_proposal(id):
			refresh()))


func _show_next() -> void:
	_open_id = NEXT
	_panel.visible = true
	_title.text = "New adviser tips"
	_title.add_theme_color_override("font_color", WheelStyle.on_accent())
	_clear_list()
	var steps: Array[Dictionary] = _pending_tips()
	for step: Dictionary in steps:
		_shown[Advisors.tip_key(step)] = true
		_advisers.remember_tip(step)
	_list.add_child(_wrapped("Close this window or move a tip to your to-do list. It will not be announced again."))
	if steps.is_empty():
		_list.add_child(_wrapped("No new tips. Check your to-do list for unresolved tasks."))
	_fill(steps, true)
	_show_faces()


func _show_todo() -> void:
	_open_id = TODO
	_panel.visible = true
	_title.text = "Adviser to-do list"
	_title.add_theme_color_override("font_color", WheelStyle.on_accent())
	_clear_list()
	var steps: Array[Dictionary] = _advisers.todo_tips(advice)
	_list.add_child(_wrapped("Unresolved advice stays here until the city fixes it."))
	if steps.is_empty():
		_list.add_child(_wrapped("No outstanding tasks."))
	_fill(steps, true)
	_show_faces()


func _show_directory() -> void:
	_open_id = DIRECTORY
	_panel.visible = true
	_title.text = "Your advisers"
	_title.add_theme_color_override("font_color", WheelStyle.on_accent())
	_clear_list()
	if _advisers.tips_silenced:
		_list.add_child(_wrapped("New tips are permanently muted for this city. Advice can still be consulted here."))
	var proposals: Button = UiTheme.button("Adviser proposals: %s" % ("on" if _advisers.all_proposals_enabled() else "off"), func() -> void:
		_advisers.set_proposals_enabled(not _advisers.all_proposals_enabled())
		_show_directory())
	_list.add_child(proposals)
	for id: int in range(Advisors.NAMES.size()):
		_list.add_child(UiTheme.button("%s · %s" % [Advisors.NAMES[id], Advisors.TITLES[id]], func() -> void: toggle(id)))
	_fit_scroll(315.0)
	_show_faces()


func _clear_list() -> void:
	for c: Node in _list.get_children():
		_list.remove_child(c)
		c.queue_free()


func _fill(items: Array[Dictionary], numbered: bool) -> void:
	var tall: float = 85.0 if numbered else 138.0
	for n: int in range(items.size()):
		var a: Dictionary = items[n]
		_list.add_child(_advice_row(a, n + 1 if numbered else 0))
		tall += 112.0 if a["tile"] != Advisors.NO_PLACE or not str(a["tool"]).is_empty() else 78.0
	_fit_scroll(tall)


func _fit_scroll(wanted: float) -> void:
	var height: float = get_viewport().get_visible_rect().size.y if is_inside_tree() else 720.0
	var max_height: float = clampf(height - _panel.position.y - UiTheme.DESK_HEIGHT - 150.0, 90.0, 430.0)
	_scroll.custom_minimum_size.y = clampf(wanted, 90.0, max_height)
	_panel.set_deferred("size", Vector2.ZERO)


func _advice_row(a: Dictionary, number: int) -> Control:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", UiTheme.SPACE_5)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTheme.SPACE_10)
	box.add_child(row)
	var adviser: int = int(a["advisor"])
	var portrait := AdvisorPortrait.new()
	portrait.adviser = adviser
	portrait.custom_minimum_size = Vector2(44, 44)
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(portrait)
	var words: VBoxContainer = VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.tooltip_text = str(a["text"])
	row.add_child(words)
	var role: String = Advisors.TITLES[adviser]
	if number > 0:
		role = "%d. %s" % [number, role]
		role += " · " + MOOD_WORDS[int(a["severity"])]
	words.add_child(UiTheme.label(role, UiTheme.FONT_SMALL, UiTheme.MUTED))
	var brief: Array = TIP_SUMMARIES.get(str(a["problem"]), [])
	if brief.is_empty():
		words.add_child(_wrapped(str(a["text"])))
	else:
		words.add_child(UiTheme.label(str(brief[0]), UiTheme.FONT_BODY))
		words.add_child(UiTheme.label(str(brief[1]), UiTheme.FONT_SMALL))
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", UiTheme.SPACE_6)
	var tile: Vector2i = a["tile"] as Vector2i
	if tile != Advisors.NO_PLACE:
		buttons.add_child(UiTheme.button("Show me", func() -> void: look_requested.emit(tile)))
	if str(a["problem"]) == "heritage_offer":
		var bid: int = int(a["building"])
		buttons.add_child(UiTheme.button("Protect it", func() -> void: _answer_heritage(bid, true)))
		buttons.add_child(UiTheme.button("Let it change", func() -> void: _answer_heritage(bid, false)))
	var tool: String = str(a["tool"])
	if tool == "budget":
		buttons.add_child(UiTheme.button("Open budget", func() -> void: budget_requested.emit()))
	else:
		var card: Array[String] = toolbar_card(tool)
		if not card.is_empty():
			buttons.add_child(UiTheme.button("Pick the %s" % card[1], func() -> void: tool_requested.emit(card[0], card[1])))
	if buttons.get_child_count() > 0:
		box.add_child(buttons)
	if _open_id == NEXT:
		box.add_child(UiTheme.button("Move to to-do", func() -> void:
			_shown.erase(Advisors.tip_key(a))
			_show_next()))
	var sep: HSeparator = HSeparator.new()
	box.add_child(sep)
	return box


func _answer_heritage(building_id: int, protect: bool) -> void:
	if _world.command_bus.decide_heritage(building_id, protect):
		refresh()


func _wrapped(text: String) -> Label:
	var l: Label = UiTheme.label(text, UiTheme.FONT_BODY)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(300, 0)
	return l


func _build_ui() -> void:
	if _column != null:
		return
	layer = 2
	var root: Control = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.get_theme()
	add_child(root)
	_column = VBoxContainer.new()
	_column.visible = false
	root.add_child(_column)

	var chip_pair: Array = UiTheme.make_frosted_panel(UiTheme.SPACE_12, UiTheme.SPACE_0, UiTheme.SPACE_16, UiTheme.SPACE_0, UiTheme.RADIUS_PANEL, false)
	_chip = chip_pair[0] as PanelContainer
	var chip_body: MarginContainer = chip_pair[1] as MarginContainer
	_chip.position = Vector2(UiTheme.SCREEN_EDGE, UiTheme.SCREEN_EDGE + 64.0 + 10.0 + 56.0 + 10.0)
	_chip.custom_minimum_size = Vector2(0.0, 44.0)
	_chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UiTheme.enable_keyboard(_chip)
	_chip.tooltip_text = "Open new adviser tips, the to-do list or the adviser directory"
	_chip.gui_input.connect(func(ev: InputEvent) -> void:
		var mb: InputEventMouseButton = ev as InputEventMouseButton
		if (mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT) or ev.is_action_pressed("ui_accept"):
			toggle_next())
	root.add_child(_chip)
	var chip_row: HBoxContainer = HBoxContainer.new()
	chip_row.add_theme_constant_override("separation", UiTheme.SPACE_8)
	chip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	chip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip_body.add_child(chip_row)
	_chip_icon = ToolIcon.create("bulb", 20.0, UiTheme.ACCENT)
	chip_row.add_child(_chip_icon)
	_chip_label = UiTheme.label("Tips from your advisers", UiTheme.FONT_BODY, UiTheme.HEADLINE)
	_chip_label.add_theme_font_override("font", UiTheme.FONT_BOLD)
	_chip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip_row.add_child(_chip_label)

	var next: Button = UiTheme.icon_button("rewards", "What next?", toggle_next, "The mayor's advisor: what to fix next")
	next.custom_minimum_size = Vector2(38, 28)
	UiTheme.dock_button(next)
	_column.add_child(next)
	## Switch the adviser proposals (reward / bribe / fix it for me) on or off.
	var proposals: Button = UiTheme.button("Adviser proposals", func() -> void: _advisers.set_proposals_enabled(not _advisers.all_proposals_enabled()), "Switch adviser proposals on or off")
	proposals.toggle_mode = true
	proposals.button_pressed = _advisers.all_proposals_enabled()
	_column.add_child(proposals)
	for i: int in range(Advisors.NAMES.size()):
		var face: AdvisorFace = AdvisorFace.new()
		face.advisor = i
		face.visible = false
		_column.add_child(face)
		_faces.append(face)
	_all = UiTheme.icon_button("people", "Advisers", func() -> void: _show_faces(), "Show all seven advisers")
	_all.toggle_mode = true
	_all.visible = false
	_column.add_child(_all)

	var panel_pair: Array = UiTheme.make_frosted_panel(UiTheme.SPACE_14, UiTheme.SPACE_14, UiTheme.SPACE_14, UiTheme.SPACE_14, UiTheme.RADIUS_PANEL, false)
	_panel = panel_pair[0] as PanelContainer
	var panel_body: MarginContainer = panel_pair[1] as MarginContainer
	_panel.visible = false
	_panel.position = Vector2(UiTheme.SCREEN_EDGE, UiTheme.SCREEN_EDGE + 64.0 + 10.0 + 56.0 + 10.0 + 52.0)
	root.add_child(_panel)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", UiTheme.SPACE_6)
	panel_body.add_child(vb)
	var header: HBoxContainer = HBoxContainer.new()
	vb.add_child(header)
	_title = UiTheme.label("", UiTheme.FONT_TITLE_SMALL)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	var close_adv: Button = UiTheme.close_button(_close)
	header.add_child(close_adv)
	WheelStyle.band_header(header, _title, close_adv)
	var tabs: HBoxContainer = HBoxContainer.new()
	vb.add_child(tabs)
	_new_button = UiTheme.button("New tips", _open_new)
	_todo_button = UiTheme.button("To-do list", _open_todo)
	_directory_button = UiTheme.button("Advisers", _open_directory)
	for button: Button in [_new_button, _todo_button, _directory_button]:
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(button)
	_silence_button = UiTheme.button("Silence new tips permanently", _request_silence, "Stop all new adviser notifications in this city. The to-do list remains available.")
	vb.add_child(_silence_button)
	var scroll: ScrollContainer = ScrollContainer.new()
	_scroll = scroll
	scroll.custom_minimum_size = Vector2(330, 120)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", UiTheme.SPACE_8)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)

	set_build_dock_right(_build_dock_right)
	UiTheme.add_listener(_restyle_advisers)


## The wheel look puts advisers behind the bulb on the top line, so the floating chip goes.
func hide_chip() -> void:
	if _chip != null:
		_chip.modulate.a = 0.0
		_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_chip.position.y = -200.0
		_chip.visible = false


## How many tips are waiting, as the chip would say it.
func new_tip_count() -> int:
	var words: String = _chip_label.text if _chip_label != null else ""
	return words.to_int() if words.contains("new tip") else 0


## Keep advice reachable without covering a build rail or its drawer.
func set_build_dock_right(right: bool) -> void:
	_build_dock_right = right
	if _chip == null or _panel == null:
		return
	var anchor: float = 0.0 if right else 1.0
	var edge: float = UiTheme.SCREEN_EDGE
	for control: Control in [_chip, _panel]:
		var width: float = maxf(control.size.x, control.get_combined_minimum_size().x)
		control.anchor_left = anchor
		control.anchor_right = anchor
		control.grow_horizontal = Control.GROW_DIRECTION_END if right else Control.GROW_DIRECTION_BEGIN
		control.offset_left = edge if right else -edge - width
		control.offset_right = edge + width if right else -edge
	_place_chip.call_deferred()


## Keep the always-available adviser entry beside, rather than on top of,
## a side-docked report when the rail moves.
func make_room_for(window: Control) -> void:
	if is_instance_valid(_avoid_window) and _avoid_window.resized.is_connected(_place_chip):
		_avoid_window.resized.disconnect(_place_chip)
	_avoid_window = window
	if is_instance_valid(_avoid_window) and _avoid_window != _panel:
		_avoid_window.resized.connect(_place_chip)
	_place_chip.call_deferred()


func _place_chip() -> void:
	if _chip == null or not _chip.is_inside_tree():
		return
	var edge: float = UiTheme.SCREEN_EDGE
	var available: float = _chip.get_viewport_rect().size.x
	var away: float = edge
	if is_instance_valid(_avoid_window) and _avoid_window != _panel and _avoid_window.is_visible_in_tree():
		var bounds: Rect2 = _avoid_window.get_global_rect()
		away = maxf(edge, bounds.end.x + edge) if _build_dock_right else maxf(edge, Notices.distance_from_right(bounds, available))
	# Keep the bulb accessible in the narrow strip beside a wide graph.
	_chip_label.show()
	var width: float = _chip.get_combined_minimum_size().x
	var room: float = available - away - BottomToolbar.RAIL_WIDTH - 2.0 * edge
	if width > room:
		_chip_label.hide()
		width = _chip.get_combined_minimum_size().x
	if not _build_dock_right:
		_chip.offset_right = -away
		_chip.offset_left = -away - width
	else:
		_chip.offset_left = away
		_chip.offset_right = away + width


func _restyle_advisers() -> void:
	_chip.theme = UiTheme.get_theme()
	_panel.theme = UiTheme.get_theme()
	_chip_icon.set_tint(UiTheme.ACCENT)
	_chip_label.add_theme_color_override("font_color", UiTheme.HEADLINE)

## The window that WindowKeeper opens and closes one at a time.
func get_window_control() -> Control:
	return _panel


func close() -> void:
	if _panel != null:
		_close()


## Small original illustrated adviser portraits, drawn at a fixed logical size.
class AdvisorPortrait extends Control:
	const SKIN: Array[Color] = [
		Color("#b57458"), Color("#e5ad86"), Color("#8e5439"), Color("#dda382"),
		Color("#a2664e"), Color("#edbd9f"), Color("#cb8a64"),
	]
	const HAIR: Array[Color] = [
		Color("#25232e"), Color("#654139"), Color("#27202b"), Color("#323036"),
		Color("#b3b2aa"), Color("#704b3e"), Color("#413037"),
	]
	const COAT: Array[Color] = [
		Color("#5d5596"), Color("#365a81"), Color("#24786c"), Color("#955233"),
		Color("#3a6683"), Color("#4d7149"), Color("#8c4c63"),
	]

	var adviser: int

	func _draw() -> void:
		var center := size * 0.5
		var skin: Color = SKIN[adviser]
		var hair: Color = HAIR[adviser]
		var coat: Color = COAT[adviser]
		draw_circle(center, 21.0, coat.lightened(0.53), true, -1.0, true)
		draw_circle(center + Vector2(0, 11), 10.0, coat, true, -1.0, true)
		draw_rect(Rect2(center + Vector2(-3, 6), Vector2(6, 7)), skin.darkened(0.16))
		draw_circle(center + Vector2(0, -5), 10.0 + float(adviser % 2), hair, true, -1.0, true)
		draw_circle(center + Vector2(0, 0), 8.4, skin, true, -1.0, true)
		draw_circle(center + Vector2(float(adviser % 3 - 1) * 3.0, -8), 6.5, hair, true, -1.0, true)
		for side: float in [-1.0, 1.0]:
			draw_circle(center + Vector2(side * 3.2, -0.5), 0.85, Color("#302832"), true, -1.0, true)
			if adviser in [0, 4]:
				draw_arc(center + Vector2(side * 3.4, -0.5), 2.6, 0, TAU, 12, hair, 0.8, true)
		draw_arc(center + Vector2(0, 2.0), 2.8, 0.3, PI - 0.3, 8, skin.darkened(0.40), 0.9, true)


## A round badge with the sign of what the adviser looks after. The dot tells how things are.
class AdvisorFace extends Control:
	const SIGNS: Array[String] = ["money", "shield", "services", "transit", "power", "parks", "planning"]

	var advisor: int = 0
	var mood: int = 0
	var _over: bool = false

	func _ready() -> void:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var icon: ToolIcon = ToolIcon.create(SIGNS[advisor], 20.0)
		icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		add_child(icon)
		mouse_entered.connect(_set_over.bind(true))
		mouse_exited.connect(_set_over.bind(false))

	func _set_over(on: bool) -> void:
		_over = on
		queue_redraw()

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.5
		draw_circle(c, r, Color(UiTheme.PANEL.lerp(Color.WHITE, 0.17 if _over else 0.0), UiTheme.BAR_ALPHA), true, -1.0, true)
		draw_arc(c, r - 0.5, 0.0, TAU, 40, UiTheme.HAIRLINE, 1.0, true)
		var dot: Vector2 = c + Vector2(0.71, -0.71) * (r - 1.0)
		draw_circle(dot, 6.5, UiTheme.PANEL, true, -1.0, true)
		draw_circle(dot, 4.5, AdvisorPanel.MOOD_COLORS[mood], true, -1.0, true)
