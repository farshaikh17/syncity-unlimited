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
	panel.refresh()
	panel.free()
