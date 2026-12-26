class_name SpecialityPage
extends VBoxContainer
## The City Hall page about what the city is known for: level, output, income and the best next step for each speciality.

var _world: SimWorld


func refresh(world: SimWorld) -> void:
	_world = world
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()
	var sp: Specialisations = world.specialisations
	add_child(_wrapped("What your city is known for. Each one grows with its own buildings, earns money every month, and draws the matching companies in.", &"QuietLabel"))
	add_child(UiTheme.live_label("Earned last month: %s" % UiTheme.money(sp.last_income), 15, &"GoodLabel" if sp.last_income > 0 else &"QuietLabel"))
	for id: String in Specialisations.TRACKS:
		_add_track(sp, id)


func _add_track(sp: Specialisations, id: String) -> void:
	var def: Dictionary = Specialisations.track(id)
	var level: int = sp.level(id)
	var amount: float = float(sp.amounts.get(id, 0.0))
	add_child(HSeparator.new())
	var head: HBoxContainer = HBoxContainer.new()
	add_child(head)
	var title: Label = UiTheme.live_label(str(def["name"]), 16)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UiTheme.live_label("Level %d of %d" % [level, Specialisations.MAX_LEVEL], 14, &"" if level > 0 else &"QuietLabel"))

	var steps: Array = def["levels"] as Array
	var goal: float = float(steps[mini(level, steps.size() - 1)])
	var bar: ProgressBar = ProgressBar.new()
	bar.max_value = goal
	bar.value = minf(amount, goal)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 8)
	bar.theme_type_variation = &"TrackMeter"
	add_child(bar)
	var now: String = "%s %s, earning %s" % [UiTheme.number(roundi(amount)), str(def["unit"]), UiTheme.money(roundi(float(sp.incomes.get(id, 0.0))))]
	if level < Specialisations.MAX_LEVEL:
		now += ". Next level at %s" % UiTheme.number(roundi(goal))
	add_child(UiTheme.live_label(now, 13))
	var chain: String = _chain_text(sp, id)
	if not chain.is_empty():
		add_child(_wrapped(chain, &"QuietLabel"))
	add_child(_wrapped(sp.advice(_world, id), &"QuietLabel"))

	var on: bool = sp.promoted == id
	var cost: String = UiTheme.money(Specialisations.promote_cost(_world.demand_model.pop_total))
	var btn: Button = UiTheme.button("Stop promoting" if on else "Promote it, %s a month" % cost, func() -> void: _world.command_bus.promote("" if on else id))
	btn.tooltip_text = "The city can promote one speciality at a time. It then brings in 30% more."
	btn.custom_minimum_size.y = 44
	UiTheme.enable_keyboard(btn)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_child(btn)


## The steps of the supply chain, so it is clear where it gets stuck.
static func _chain_text(sp: Specialisations, id: String) -> String:
	var c: Dictionary = sp.chain
	match id:
		"food":
			return "Grown %d, packed %d, sold in the city %d, shipped out %d" % [_n(c, "crops"), _n(c, "packed"), _n(c, "food_local") + _n(c, "crops_local"), _n(c, "food_out")]
		"high_tech":
			return "Machines made %d, shipped out %d" % [_n(c, "chips"), _n(c, "chips_out")]
		"tourism":
			return "About %d more shop and hotel jobs are wished for because of visitors; neighbours' shoppers add %d" % [roundi(sp.tourist_commerce()), roundi(float(sp.last_shoppers))]
		"trade":
			return "Spare goods %d, shipped out %d, room in depots %d" % [_n(c, "goods"), _n(c, "goods_out"), _n(c, "room")]
	return ""


static func _n(c: Dictionary, key: String) -> int:
	return roundi(float(c.get(key, 0.0)))


static func _wrapped(text: String, tone: StringName) -> Label:
	var l: Label = UiTheme.live_label(text, 14, tone)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(470, 0)
	return l
