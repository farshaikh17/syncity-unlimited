class_name TestAdvisors
extends RefCounted
## Advisors must give specific advice from real numbers, and the advice must point at real places and real tools.


static func run(assert_fn: Callable) -> void:
	run_new_topics(assert_fn)
	var empty: SimWorld = SimWorld.new(42)
	var advice: Array[Dictionary] = Advisors.advise(empty)
	assert_fn.call(Advisors.mood_of(advice, Advisors.Id.PLANNING) == Advisors.Severity.INFO, "On empty land the planner tells the player how to begin")

	var w: SimWorld = ShowcaseBuilder.build_showcase_world()
	advice = Advisors.advise(w)
	var seen: Dictionary = {}
	for a: Dictionary in advice:
		seen[int(a["advisor"])] = true
	assert_fn.call(seen.size() == 7, "Every one of the seven advisors has something to say about a city")

	var all_specific: bool = true
	for a: Dictionary in advice:
		var text: String = str(a["text"])
		if text.length() < 25:
			all_specific = false
		var tool: String = str(a["tool"])
		if not tool.is_empty() and tool not in ["budget", "zone", "bulldoze", "road", "park"] and AdvisorPanel.toolbar_card(tool).is_empty():
			all_specific = false
			printerr("Advice names a tool that does not exist: " + tool)
	assert_fn.call(all_specific, "All advice is written out in full and only names tools that exist")

	# Break things on purpose and check the right advisor notices.
	w.funds = -5000
	advice = Advisors.advise(w)
	assert_fn.call(Advisors.mood_of(advice, Advisors.Id.FINANCE) == Advisors.Severity.URGENT, "Debt makes the finance advisor urgent")
	var finance_text: String = ""
	for a: Dictionary in advice:
		if int(a["advisor"]) == Advisors.Id.FINANCE:
			finance_text = str(a["text"])
	assert_fn.call(finance_text.contains("$5,000") or finance_text.contains("5,000"), "Finance quotes the real amount of debt")

	var victim: Dictionary = w.buildings.values()[0] as Dictionary
	victim["has_power"] = false
	advice = Advisors.advise(w)
	var util_item: Dictionary = {}
	for a: Dictionary in advice:
		if int(a["advisor"]) == Advisors.Id.UTILITIES and str(a["text"]).contains("no power"):
			util_item = a
	assert_fn.call(not util_item.is_empty() and (util_item["tile"] as Vector2i) == (victim["origin"] as Vector2i), "A building with no power is reported, and marked on the map")

	assert_fn.call(AdvisorPanel.toolbar_card("police_station").size() == 2, "A tool name finds its build-menu card")
	assert_fn.call(AdvisorPanel.toolbar_card("nonsense").is_empty(), "An unknown tool finds no card")
	_test_live_tips(w, victim, assert_fn)
	_test_once_and_quiet(assert_fn)


static func _test_live_tips(world: SimWorld, victim: Dictionary, check: Callable) -> void:
	for building: Dictionary in world.buildings.values():
		building["has_power"] = building != victim
	var panel := AdvisorPanel.new()
	panel.setup(world)
	panel.toggle_next()
	var tips_before: int = Advisors.actionable(panel.advice).size()
	var utility_adviser: AdvisorState = world.advisors.advisor_state(Advisors.Id.UTILITIES)
	var power_problem: Problem
	for problem: Problem in utility_adviser.problems:
		if problem.id == "no_power":
			power_problem = problem
			break
	check.call(power_problem != null, "The adviser knows the unpowered building is unresolved")
	var previous_age: int = power_problem.months if power_problem != null else -1
	panel.refresh()
	check.call(power_problem != null and power_problem.months == previous_age, "Reopening or refreshing a tip does not age it within the same month")
	victim["has_power"] = true
	world.utilities_changed.emit()
	check.call(panel._due, "A utility change queues a refresh without requiring a new month")
	var previously_taken: int = FrameShare._taken_frame
	FrameShare._taken_frame = -1
	panel._process(AdvisorPanel.CHANGE_REFRESH_DELAY)
	FrameShare._taken_frame = previously_taken
	check.call(not panel.advice.any(func(item: Dictionary) -> bool: return item["problem"] == "no_power"), "Solved power advice disappears after the city change")
	check.call(Advisors.actionable(panel.advice).size() < tips_before and panel._chip_label.text.begins_with(str(Advisors.actionable(panel.advice).size())), "The visible tip count decreases with the resolved advice")
	panel.free()
	var previous_colour_blind: bool = UiTheme.colour_blind
	UiTheme.set_colour_blind(not previous_colour_blind)
	check.call(UiTheme.colour_blind != previous_colour_blind, "The theme can change after an adviser panel is freed")
	UiTheme.set_colour_blind(previous_colour_blind)


static func run_new_topics(assert_fn: Callable) -> void:
	var w: SimWorld = ShowcaseBuilder.build_showcase_world()
	w.civics.garbage_stress = 0.7
	w.civics.dirty_water = 0.3
	w.civics.health = 30.0
	var all_text: String = ""
	for a: Dictionary in Advisors.advise(w):
		all_text += str(a["text"]) + "\n"
	assert_fn.call(all_text.contains("Garbage is piling up"), "The utilities advisor reports rubbish that is piling up")
	assert_fn.call(all_text.contains("tap water is dirty"), "The health advisor reports dirty tap water with the real share")
	assert_fn.call(all_text.contains("Public health is only 30"), "The health advisor quotes public health")
	var victim: Dictionary = w.buildings.values()[0] as Dictionary
	w.fires.ignite(w, int(victim["id"]))
	var fire_text: String = ""
	for a: Dictionary in Advisors.advise(w):
		if int(a["advisor"]) == Advisors.Id.SAFETY:
			fire_text += str(a["text"])
	assert_fn.call(fire_text.contains("on fire right now"), "The safety advisor reports a fire that is burning")
	var t0: int = Time.get_ticks_usec()
	for i: int in range(20):
		Advisors.advise(w)
	var each_ms: float = float(Time.get_ticks_usec() - t0) / 20000.0
	print("  [PERF] advisors: %.2f ms per call with %d buildings" % [each_ms, w.buildings.size()])
	assert_fn.call(each_ms < 15.0, "Asking all advisors takes under 15 ms (%.2f ms)" % each_ms)

static func _test_once_and_quiet(check: Callable) -> void:
	var w: SimWorld = ShowcaseBuilder.build_showcase_world()
	w.funds = -5000
	var panel: AdvisorPanel = AdvisorPanel.new()
	panel.setup(w)
	var initial: int = w.advisors.new_tips(panel.advice).size()
	check.call(initial > 0, "A new city has new actionable tips")
	panel.toggle_next()
	check.call(panel._open_id == AdvisorPanel.NEXT and panel._shown.size() == initial, "Opening the new-tip list records the displayed messages once")
	var debt: String = "%d:debt" % Advisors.Id.FINANCE
	check.call(w.advisors.tip_seen.has(debt), "Stable problem ID records debt rather than its changing number")
	var move: Button
	for child: Node in panel._list.find_children("*", "Button", true, false):
		if (child as Button).text == "Move to to-do":
			move = child as Button
			break
	check.call(move != null, "Each new tip has a move-to-to-do button")
	if move != null:
		move.pressed.emit()
	check.call(panel._shown.size() == initial - 1, "Moving one message removes it from the new list")
	panel.close()
	check.call(w.advisors.new_tips(panel.advice).is_empty() and w.advisors.todo_tips(panel.advice).size() == initial, "Closing puts all shown unresolved tips on the to-do list")
	w.funds = -17000
	panel.refresh()
	check.call(w.advisors.new_tips(panel.advice).is_empty(), "A changed amount or severity never re-announces a known problem")
	panel.toggle_next()
	check.call(panel._open_id == AdvisorPanel.TODO and panel._title.text.contains("to-do"), "Clicking the chip opens the unresolved to-do list when no tips are new")
	w.funds = 500000
	panel.refresh()
	check.call(not w.advisors.todo_tips(panel.advice).any(func(a: Dictionary) -> bool: return a["problem"] == "debt"), "Resolved debt leaves the to-do list")
	w.funds = -2000
	panel.refresh()
	check.call(not w.advisors.new_tips(panel.advice).any(func(a: Dictionary) -> bool: return a["problem"] == "debt"), "Recurring debt stays a to-do, not a repeat notification")
	panel._directory_button.pressed.emit()
	check.call(panel._open_id == AdvisorPanel.DIRECTORY and panel._list.get_child_count() >= Advisors.NAMES.size(), "The adviser directory remains reachable")
	panel._silence_button.pressed.emit()
	check.call(not w.advisors.tips_silenced, "Permanent silence requires explicit confirmation")
	panel._silence_button.pressed.emit()
	check.call(w.advisors.tips_silenced and panel._new_button.disabled and panel._open_id == AdvisorPanel.TODO, "Confirmed silence keeps the to-do list accessible but disables new notifications")
	var data: Dictionary = SaveLoad.save_to_dict(w)
	var restored: SimWorld = SaveLoad.load_from_dict(data)
	check.call(restored.advisors.tips_silenced and restored.advisors.tip_seen.has(debt), "Silence and seen IDs survive saving and loading")
	check.call(restored.advisors.new_tips(Advisors.advise(restored)).is_empty(), "A muted city never announces new advice after reopening")
	data.erase("advisers")
	var old: SimWorld = SaveLoad.load_from_dict(data)
	check.call(not old.advisors.tips_silenced and old.advisors.tip_seen.is_empty(), "Old saves default to enabled, unseen tips")
	panel.free()
