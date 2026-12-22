class_name BudgetPanel
extends CanvasLayer
## Monthly income and costs, and the nine tax rates (0..20%).

const CATEGORIES: Array[Dictionary] = [
	{"cat": Zones.Category.RESIDENTIAL, "label": "Homes", "color": UiTheme.RESIDENTIAL},
	{"cat": Zones.Category.COMMERCIAL, "label": "Shops", "color": UiTheme.COMMERCIAL},
	{"cat": Zones.Category.INDUSTRIAL, "label": "Industry", "color": UiTheme.INDUSTRIAL},
]
const WEALTH: Array[String] = ["Low wealth", "Middle wealth", "High wealth"]

var _sim_world: SimWorld
var _panel: PanelContainer
var _amounts: Dictionary = {} # row name -> Label
var _sliders: Dictionary = {} # [category, tier] -> HSlider
var _percents: Dictionary = {} # [category, tier] -> Label


func setup(p_world: SimWorld) -> void:
	_sim_world = p_world
	_build_ui()
	_panel.visible = false
	_sim_world.month_passed.connect(func(_m: int, _t: int) -> void:
		if _panel.visible:
			refresh())


func toggle_visible() -> void:
	if _panel != null:
		_panel.visible = not _panel.visible
		refresh()


func refresh() -> void:
	if _sim_world == null or _panel == null:
		return
	var b: BudgetSystem = _sim_world.budget
	_set_amount("Taxes", b.last_tax_income)
	_set_amount("Roads", -b.last_road_upkeep)
	_set_amount("Power and water", -b.last_utility_upkeep)
	_set_amount("Services and parks", -b.last_service_upkeep)
	_set_amount("Result last month", b.last_net)
	for key_v: Variant in _sliders.keys():
		var pair: Array = key_v as Array
		var rate: float = _sim_world.demand_model.get_tax_rate(int(pair[0]), int(pair[1]))
		(_sliders[key_v] as HSlider).set_value_no_signal(rate)
		(_percents[key_v] as Label).text = "%d%%" % int(rate)


func _set_amount(row: String, amount: int) -> void:
	var lbl: Label = _amounts[row] as Label
	lbl.text = ("+" if amount > 0 else "") + UiTheme.money(amount)
	lbl.add_theme_color_override("font_color", UiTheme.GOOD if amount > 0 else (UiTheme.BAD if amount < 0 else UiTheme.MUTED))


func _build_ui() -> void:
	if _panel != null:
		return
	layer = 5
	_panel = PanelContainer.new()
	_panel.theme = UiTheme.get_theme()
	_panel.add_theme_stylebox_override("panel", UiTheme.box(Color(UiTheme.PANEL, 0.98), 10, 16))
	_panel.visible = false
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.custom_minimum_size = Vector2(430, 0)
	_panel.add_child(box)

	var head: HBoxContainer = HBoxContainer.new()
	box.add_child(head)
	var title: Label = UiTheme.label("Budget", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UiTheme.button("Close", toggle_visible))

	for row_name: String in ["Taxes", "Roads", "Power and water", "Services and parks", "Result last month"]:
		var row: HBoxContainer = HBoxContainer.new()
		var lbl: Label = UiTheme.label(row_name, 15)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		var amount: Label = UiTheme.label("", 15)
		row.add_child(amount)
		_amounts[row_name] = amount
		box.add_child(row)
	box.add_child(HSeparator.new())
	box.add_child(UiTheme.label("Taxes. 9% is normal. Above that, fewer people and companies want to come.", 13, UiTheme.MUTED))

	for c: Dictionary in CATEGORIES:
		box.add_child(UiTheme.label(str(c["label"]), 15, c["color"] as Color))
		for tier: int in range(1, 4):
			box.add_child(_make_tax_row(int(c["cat"]), tier))


func _make_tax_row(cat: int, tier: int) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var lbl: Label = UiTheme.label(WEALTH[tier - 1], 13, UiTheme.MUTED)
	lbl.custom_minimum_size = Vector2(110, 0)
	row.add_child(lbl)
	var slider: HSlider = HSlider.new()
	slider.custom_minimum_size = Vector2(230, 20)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE
	slider.max_value = 20.0
	slider.step = 1.0
	var percent: Label = UiTheme.label("9%", 14)
	percent.custom_minimum_size = Vector2(42, 0)
	slider.value_changed.connect(func(val: float) -> void:
		percent.text = "%d%%" % int(val)
		if _sim_world != null:
			_sim_world.command_bus.set_tax_rate(cat, tier, val))
	row.add_child(slider)
	row.add_child(percent)
	_sliders[[cat, tier]] = slider
	_percents[[cat, tier]] = percent
	return row
