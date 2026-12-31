class_name TestDemandPanel
extends RefCounted
## The demand screen tells the player what each kind of work wants, what holds growth back, and lets them tax offices and farming.


static func run(assert_fn: Callable) -> void:
	var w: SimWorld = ShowcaseBuilder.build_showcase_world()
	var panel: DemandPanel = DemandPanel.new()
	panel.setup(w)
	panel.toggle_visible()
	assert_fn.call(panel.is_open(), "The demand screen opens")
	assert_fn.call(panel._body.get_child_count() >= 4, "It shows the stage line, the wants and the limits")
	assert_fn.call(DemandPanel.wish_text(500.0) == "wants many more" and DemandPanel.wish_text(-500.0) == "far too many" and DemandPanel.wish_text(0.0) == "about right", "Wishes are put in plain words")
	var d: DemandModel = w.demand_model
	var rows: Array[Dictionary] = DemandPanel.summary_rows(d)
	assert_fn.call(rows.size() == 3 and rows[0]["wish"] == d.raw_r and rows[1]["wish"] == d.raw_c and rows[2]["wish"] == d.raw_i, "Drop-down shows all three actual aggregate demands")
	assert_fn.call(rows[0]["bar"] == d.bar_r and rows[1]["bar"] == d.bar_c and rows[2]["bar"] == d.bar_i, "Drop-down retains the three normalized demand bars")
	assert_fn.call(panel._body.get_parent() is ScrollContainer, "Detailed demand and tax controls stay reachable by scrolling")
	var top: TopBar = TopBar.new()
	top.setup(w)
	panel.close()
	top.demand_toggled.connect(panel.toggle_visible)
	top._demand_button.pressed.emit()
	assert_fn.call(panel.is_open() and top._demand_button.focus_mode == Control.FOCUS_ALL, "Demand is a keyboard-accessible button opening the real panel")
	top._demand_button.pressed.emit()
	assert_fn.call(not panel.is_open(), "Pressing Demand again closes the drop-down")
	top.free()
	d.held_back = ["offices"] as Array[String]
	var notes: Array[String] = DemandPanel.held_back_notes(d)
	assert_fn.call(notes.size() == 1 and notes[0] == str(DemandModel.LIMIT_HELP["offices"]), "A held-back limit says what to build")
	var ok: bool = w.command_bus.dispatch(CommandBus.CommandType.SET_TAX, {"kind": "offices", "pct": 13.0})
	assert_fn.call(ok and is_equal_approx(float(d.kind_tax["offices"]), 13.0), "The office tax is set through the command bus")
	d.held_back = ["offices"] as Array[String]
	var found: bool = false
	for warning: Dictionary in Notices.find_warnings(w):
		if str(warning["id"]) == "held_back_offices":
			found = true
	assert_fn.call(found, "A notice appears when a limit holds growth back")
	# New approved compact drop-down preserves the existing detailed view and uses
	# the real per-kind wishes rather than copying commercial demand to offices.
	var zones: Array[Dictionary] = DemandPanel.zone_rows(d)
	assert_fn.call(zones.size() == 4 and zones[1]["bar"] == clampf(d.get_kind_demand("shops") / d.demand_normalizer(), -1.0, 1.0) and zones[3]["bar"] == clampf(d.get_kind_demand("offices") / d.demand_normalizer(), -1.0, 1.0), "Four demand indices use the actual normalized model")
	var needs: Array[Dictionary] = DemandPanel.needs_rows(w)
	var power: Dictionary = w.utilities.get_balance(w, "power_plant")
	var surplus: int = int(power["supply"]) - int(power["use"])
	assert_fn.call(needs.size() == 4 and needs[0]["value"] == ("%d units surplus" % surplus if surplus >= 0 else "%d units short" % -surplus), "Needs summary shows actual power balance")
	var wants: Array[String] = DemandPanel.people_wants(w)
	assert_fn.call(wants.size() <= 3 and not wants.is_empty(), "Up to three real priorities from the warning system")
	assert_fn.call(not panel._show_details, "Compact summary is the default")
	panel._details_button.pressed.emit()
	assert_fn.call(panel._show_details and panel._scroll.custom_minimum_size.x == 620.0, "One click exposes detailed jobs, tax and limit controls")
	panel._details_button.pressed.emit()
	assert_fn.call(not panel._show_details and panel._scroll.custom_minimum_size.x == 356.0, "One click restores compact summary")
	var empty: SimWorld = SimWorld.new(13, 32, 32)
	var empty_needs: Array[Dictionary] = DemandPanel.needs_rows(empty)
	assert_fn.call(empty_needs[1]["value"] == "No residents yet" and empty_needs[2]["value"] == "No occupied homes", "An empty city does not advertise invented coverage")
	empty.cheats.unlimited_power = true
	assert_fn.call(DemandPanel.needs_rows(empty)[0]["value"] == "Unlimited", "Power cheat reported honestly instead of a billion-unit surplus")
	panel.refresh()
	panel.free()
