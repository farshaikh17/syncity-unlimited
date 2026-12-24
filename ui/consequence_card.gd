class_name ConsequenceCard
extends CanvasLayer
## A card shown before confirming a big or risky placement: what it costs,
## what it brings and what it could damage, with Build and Cancel. Cheap,
## risk-free things keep the one-line hover text and never show this card.

signal build_confirmed(service_id: String, tile: Vector2i)
signal cancelled()

var _root: Control
var _service_id: String = ""
var _tile: Vector2i = Vector2i(-1, -1)
var _result: Dictionary = {}


func show(result: Dictionary, service_id: String, tile: Vector2i) -> void:
	_result = result
	_service_id = service_id
	_tile = tile
	_refresh()
	_root.visible = true


func hide() -> void:
	if _root != null:
		_root.visible = false


func is_open() -> bool:
	return _root != null and _root.visible


func _build_ui() -> void:
	if _root != null:
		return
	layer = 16
	_root = Control.new()
	_root.theme = UiTheme.get_theme()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.02, 0.04, 0.06, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiTheme.window_box(28))
	center.add_child(panel)
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)

	var title: Label = UiTheme.label("Confirm this building?", 24, UiTheme.TEXT)
	col.add_child(title)

	var price: int = int(_result.get("price", 0))
	var upkeep: int = int(_result.get("monthly_upkeep", 0))
	col.add_child(UiTheme.label("Price %s  ·  monthly upkeep %s" % [UiTheme.money(price), UiTheme.money(upkeep)], 16))
	if bool(_result.get("big", false)):
		col.add_child(UiTheme.label("This is a big project: confirm before building.", 14, UiTheme.WARN))

	col.add_child(UiTheme.label("What it brings", 16, UiTheme.TEXT))
	var benefits: Dictionary = _result.get("benefits", {}) as Dictionary
	for key: String in ["power", "water", "jobs", "visitors", "land_value", "happiness", "homes_reached"]:
		var value: Variant = benefits.get(key, 0)
		if value == 0 and key != "homes_reached":
			continue
		var label_text: String = _benefit_label(key)
		var color: Color = UiTheme.GOOD if float(value) > 0 else UiTheme.TEXT
		col.add_child(UiTheme.label("%s %s" % [label_text, _benefit_value(key, value)], 15, color))

	var risks: Array[Dictionary] = _result.get("risks", []) as Array[Dictionary]
	if not risks.is_empty():
		col.add_child(UiTheme.label("Risks from this place", 16, UiTheme.BAD))
		for r: Dictionary in risks:
			var chance: String = str(r.get("chance", "low"))
			var chance_color: Color = UiTheme.GOOD if chance == "low" else (UiTheme.WARN if chance == "medium" else UiTheme.BAD)
			col.add_child(UiTheme.label("%s: %s (%s chance) - %s" % [str(r.get("name", "")), str(r.get("what", "")), chance, chance], 15, chance_color))

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row)
	row.add_child(UiTheme.button("Build", func() -> void:
		hide()
		build_confirmed.emit(_service_id, _tile), "Spend the money and build it"))
	row.add_child(UiTheme.button("Cancel", func() -> void:
		hide()
		cancelled.emit(), "Keep the city as it is"))


func _refresh() -> void:
	if _root == null:
		_build_ui()
	# The labels were built from _result in _build_ui(); show() sets _result
	# first, so a fresh card always reflects the current result.


## A friendly name for a benefit key.
func _benefit_label(key: String) -> String:
	match key:
		"power": return "Power"
		"water": return "Water"
		"jobs": return "Jobs"
		"visitors": return "Visitors a month"
		"land_value": return "Land value"
		"happiness": return "Happiness"
		"homes_reached": return "Homes reached"
	return key


## A value shown with its unit where it helps.
func _benefit_value(key: String, value: Variant) -> String:
	var n: float = float(value)
	match key:
		"power", "water":
			return "%d" % int(n)
		"jobs", "homes_reached":
			return "%d" % int(n)
		"visitors":
			return "%d" % int(n)
		"land_value", "happiness":
			return "%d" % int(n)
	return str(value)
