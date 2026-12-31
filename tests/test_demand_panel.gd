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
	assert_fn.call(needs.size() == 9 and needs[0]["value"] == ("%d units surplus" % surplus if surplus >= 0 else "%d units short" % -surplus), "Needs summary shows actual power balance")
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
	# Separate services must not disguise a police gap as a fire gap.
	var home: Vector2i = Vector2i(12, 12)
	empty.buildings[1] = {"origin": home, "residents": 12, "water_use": 8}
	empty.coverage_fire_layer.set_value(home.x, home.y, 50.0)
	empty.coverage_police_layer.set_value(home.x, home.y, 0.0)
	var occupied: Array[Dictionary] = DemandPanel.needs_rows(empty)
	assert_fn.call(occupied[2]["value"] == "1 home lacks reach" and occupied[5]["value"] == "All homes reached" and occupied[6]["value"] == "1 home lacks reach", "Combined and separate service counts distinguish the actual missing reach")
	var balance: Dictionary = empty.utilities.get_balance(empty, "water_source")
	assert_fn.call(occupied[4]["value"] == "%d units short" % (int(balance["use"]) - int(balance["supply"])), "Capacity shortage is shown independently of network reach")
	empty.cheats.unlimited_water = true
	assert_fn.call(DemandPanel.needs_rows(empty)[4]["value"] == "Unlimited", "Unlimited water is not presented as fabricated capacity")
	assert_fn.call(DemandPanel.people_wants(empty).has("Police coverage for more homes"), "An actual missing police service fills an unused priority slot")
	var school: int = int(w.aging.city_mix().get("children", 0))
	var funded: int = roundi(w.services.sum_bonus("school_places") * w.budget.get_funding("education")) - school
	assert_fn.call(needs[7]["value"] == ("%d seats open" % funded if funded >= 0 else "%d seats short" % -funded), "School availability uses funded places and the actual age mix")
	empty.cheats.unlimited_power = true
	assert_fn.call(DemandPanel.needs_rows(empty)[0]["value"] == "Unlimited", "Power cheat reported honestly instead of a billion-unit surplus")
	panel.refresh()
	panel.free()
