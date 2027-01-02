class_name TestGraphs
extends RefCounted
## The graph screen must list every statistic the city keeps and draw them over 1, 10 and 100 years.


static func run(assert_fn: Callable) -> void:
	_test_cost_history(assert_fn)
	var w: SimWorld = SimWorld.new(5, 64, 64)
	w.tick(w.ticks_per_month * 30)
	assert_fn.call(w.history.size() >= 24, "The city has kept at least 24 months of history (%d)" % w.history.size())
	var panel: GraphPanel = GraphPanel.new()
	panel.setup(w)
	panel.toggle_visible()
	assert_fn.call(panel.is_open() and panel._rows.size() >= 20, "The graph screen lists 20 or more statistics (%d)" % panel._rows.size())
	for i: int in range(GraphPanel.RANGES.size()):
		panel.select_range(i)
		assert_fn.call(panel._chart.values.size() > 0, "Range '%s' draws a chart" % GraphPanel.RANGES[i]["label"])
	panel.select_range(0)
	assert_fn.call(panel._chart.values.size() == 12, "One year shows twelve months")
	panel.select_range(1)
	assert_fn.call(panel._chart.values.size() == mini(120, w.history.size()), "Ten years shows up to 120 months")
	panel.select_stat("funds")
	assert_fn.call(panel._title.text == "Money" and panel._summary.text.contains("lowest"), "Choosing a statistic retitles the chart and summarises it")
	assert_fn.call(GraphPanel.format_value("funds", 1234.0) == "$1,234" and GraphPanel.format_value("unemployment", 4.25) == "4.2%" or GraphPanel.format_value("unemployment", 4.25) == "4.3%", "Values are written the way the player reads them")
	var nb: Vector2 = GraphPanel.Chart.nice_bounds(3.0, 97.0)
	assert_fn.call(nb.x <= 3.0 and nb.y >= 97.0 and nb.y - nb.x <= 120.0, "Chart edges are round numbers that contain the data")
	var money_bounds: Vector2 = Vector2(-5000000.0, 5020000.0)
	var gutter: float = GraphPanel.Chart.axis_left("funds", money_bounds)
	for i: int in range(5):
		var text: String = GraphPanel.format_value("funds", lerpf(money_bounds.x, money_bounds.y, float(i) / 4.0))
		assert_fn.call(UiTheme.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x <= gutter - 8.0, "Complete money-axis label fits: " + text)
	var flat: Vector2 = GraphPanel.Chart.nice_bounds(5.0, 5.0)
	assert_fn.call(flat.x < 5.0 and flat.y > 5.0, "A flat line still gets a visible range")
	var compact: Vector2 = GraphPanel.chart_size(Vector2(1280, 720))
	var large: Vector2 = GraphPanel.chart_size(Vector2(1920, 1080))
	assert_fn.call(compact.x > 620.0 and compact.x > compact.y and large.x > compact.x and large.y > compact.y, "Chart is wide at laptop size and grows on larger displays")
	panel.show_timeline(true)
	assert_fn.call(panel._timeline.visible and not panel._graphs.visible, "Timeline remains reachable with responsive chart sizing")
	panel.show_timeline(false)
	assert_fn.call(panel._graphs.visible and not panel._timeline.visible, "Returning to graphs retains the graph screen")
	panel.free()


static func _test_cost_history(check: Callable) -> void:
	var w := SimWorld.new(42, 16, 16)
	w.budget.last_tax_income = 10
	w.budget.last_farm_income = 100
	w.budget.last_road_upkeep = 5
	w.budget.last_service_upkeep = 20
	w.budget.last_net = 85
	w.history.record(w)
	check.call(w.history.get_last("costs")[-1] == 25.0, "History records real booked expenses, not taxes minus net")
	check.call(w.history.get_last("net")[-1] == 85.0, "History retains net separately from running costs")
