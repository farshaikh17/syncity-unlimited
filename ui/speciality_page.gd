class_name SpecialityPage
extends VBoxContainer
## The City Hall page about what the city is known for: level, output, income and the best next step for each speciality.

const COLORS: Dictionary = {
	"tourism": Color(1.0, 0.72, 0.36), "food": Color(0.62, 0.86, 0.42), "high_tech": Color(0.36, 0.82, 0.86),
	"trade": Color(0.96, 0.62, 0.34), "learning": Color(0.76, 0.66, 1.0),
}

var _world: SimWorld


func refresh(world: SimWorld) -> void:
	_world = world
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()
	var sp: Specialisations = world.specialisations
	add_child(_wrapped("What your city is known for. Each one grows with its own buildings, earns money every month, and draws the matching companies in.", UiTheme.MUTED))
	add_child(UiTheme.label("Earned last month: %s" % UiTheme.money(sp.last_income), UiTheme.FONT_EMPHASIS, UiTheme.GOOD if sp.last_income > 0 else UiTheme.MUTED))
	for id: String in Specialisations.TRACKS:
		_add_track(sp, id)


func _add_track(sp: Specialisations, id: String) -> void:
	var def: Dictionary = Specialisations.track(id)
	var level: int = sp.level(id)
	var amount: float = float(sp.amounts.get(id, 0.0))
	add_child(HSeparator.new())
	var head: HBoxContainer = HBoxContainer.new()
	add_child(head)
	var title: Label = UiTheme.label(str(def["name"]), UiTheme.FONT_SECTION, COLORS[id] as Color)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UiTheme.label("Level %d of %d" % [level, Specialisations.MAX_LEVEL], UiTheme.FONT_BODY, UiTheme.TEXT if level > 0 else UiTheme.MUTED))

	var steps: Array = def["levels"] as Array
	var goal: float = float(steps[mini(level, steps.size() - 1)])
	var bar: ProgressBar = ProgressBar.new()
	bar.max_value = goal
	bar.value = minf(amount, goal)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 8)
	bar.add_theme_stylebox_override("fill", UiTheme.box(COLORS[id] as Color, 3, 0))
	bar.add_theme_stylebox_override("background", UiTheme.box(Color(0, 0, 0, 0.35), 3, 0))
	add_child(bar)
	var now: String = "%s %s, earning %s" % [UiTheme.number(roundi(amount)), str(def["unit"]), UiTheme.money(roundi(float(sp.incomes.get(id, 0.0))))]
	if level < Specialisations.MAX_LEVEL:
		now += ". Next level at %s" % UiTheme.number(roundi(goal))
	add_child(UiTheme.label(now, UiTheme.FONT_SMALL))
	var chain: String = _chain_text(sp, id)
	if not chain.is_empty():
		add_child(_wrapped(chain, UiTheme.MUTED))
	add_child(_wrapped(sp.advice(_world, id), UiTheme.ACCENT.lightened(0.35)))

	var on: bool = sp.promoted == id
	var cost: String = UiTheme.money(Specialisations.promote_cost(_world.demand_model.pop_total))
	var btn: Button = UiTheme.button("Stop promoting" if on else "Promote it, %s a month" % cost, func() -> void: _world.command_bus.promote("" if on else id))
	btn.tooltip_text = "The city can promote one speciality at a time. It then brings in 30% more."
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


static func _wrapped(text: String, color: Color) -> Label:
	var l: Label = UiTheme.label(text, UiTheme.FONT_SMALL, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(470, 0)
	return l
