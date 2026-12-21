class_name BudgetPanel
extends CanvasLayer
## Toggleable budget summary and per-zone/tier tax rate sliders (0..20%).

var _sim_world: SimWorld
var _panel: PanelContainer
var _summary_label: Label
var _sliders: Dictionary = {}


func setup(p_world: SimWorld) -> void:
	_sim_world = p_world
	_build_ui()
	_sim_world.month_passed.connect(func(_m: int, _t: int) -> void: refresh())
	refresh()


func toggle_visible() -> void:
	if _panel != null:
		_panel.visible = not _panel.visible
		refresh()


func refresh() -> void:
	if _sim_world == null or _summary_label == null:
		return
	var b: BudgetSystem = _sim_world.budget
	_summary_label.text = "Income: +$%d  |  Roads: -$%d  Utilities: -$%d  Services: -$%d  |  Net: $%d" % [
		b.last_tax_income, b.last_road_upkeep, b.last_utility_upkeep, b.last_service_upkeep, b.last_net
	]
	for key_v: Variant in _sliders.keys():
		var pair: Array = key_v as Array
		var slider: HSlider = _sliders[key_v] as HSlider
		slider.set_value_no_signal(_sim_world.demand_model.get_tax_rate(int(pair[0]), int(pair[1])))


func _build_ui() -> void:
	if _panel != null:
		return
	_panel = PanelContainer.new()
	_panel.visible = false
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -220
	_panel.offset_right = 220
	_panel.offset_top = -170
	_panel.offset_bottom = 170
	add_child(_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	_panel.add_child(vbox)
	var title: Label = Label.new()
	title.text = "City Budget & Tax Rates (0-20%)"
	vbox.add_child(title)

	_summary_label = Label.new()
	vbox.add_child(_summary_label)

	var cats: Array[Array] = [
		[Zones.Category.RESIDENTIAL, "Res"],
		[Zones.Category.COMMERCIAL, "Com"],
		[Zones.Category.INDUSTRIAL, "Ind"],
	]
	for c_info: Array in cats:
		var cat: int = int(c_info[0])
		var cname: String = str(c_info[1])
		for tier: int in range(1, 4):
			var row: HBoxContainer = HBoxContainer.new()
			var lbl: Label = Label.new()
			lbl.custom_minimum_size = Vector2(90, 0)
			lbl.text = "%s T%d" % [cname, tier]
			row.add_child(lbl)
			var slider: HSlider = HSlider.new()
			slider.custom_minimum_size = Vector2(220, 20)
			slider.min_value = 0.0
			slider.max_value = 20.0
			slider.step = 1.0
			var val_lbl: Label = Label.new()
			val_lbl.text = "9%"
			slider.value_changed.connect(func(val: float) -> void:
				val_lbl.text = "%d%%" % int(val)
				if _sim_world != null:
					_sim_world.command_bus.set_tax_rate(cat, tier, val)
			)
			row.add_child(slider)
			row.add_child(val_lbl)
			vbox.add_child(row)
			_sliders[[cat, tier]] = slider
