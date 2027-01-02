class_name ResignPanel
extends CanvasLayer
## Letters from the state about the city's money. Two warnings come as notices; the last letter stops the city and asks the mayor to
## resign and leave.

signal letter_arrived(kind: String)
signal leave_requested()
signal go_back_requested()

var _world: SimWorld
var _notices: Notices
var _root: Control
var _text: Label
var _back: Button


func setup(world: SimWorld, notices: Notices) -> void:
	_world = world
	_notices = notices
	_build_ui()
	_root.visible = false
	_world.budget.state_letter.connect(_on_letter)
	# A city that was left after the last letter still has that letter on the desk.
	if _world.budget.bankruptcy_triggered and _world.budget.bankruptcy_enabled:
		_show_letter()


func is_open() -> bool:
	return _root != null and _root.visible


func _on_letter(kind: String) -> void:
	letter_arrived.emit(kind)
	match kind:
		"worried":
			_notices.show_notice("A letter from the state", "The city can't pay its debts. Earn more than you spend within a year, or you will be asked to resign. See City Hall, Loans.", UiTheme.BAD)
		"last_warning":
			_notices.show_notice("Last warning from the state", "Half a year is left to stop losing money. Cut costs, raise taxes a little, or sell something in World.", UiTheme.BAD)
		"resign":
			_show_letter()


func _show_letter() -> void:
	var b: BudgetSystem = _world.budget
	_text.text = "Dear mayor,\n\n%s has been unable to pay its way for a year. It owes %s on %d loans and has %s in the bank.\n\nThe state asks you to resign and leave the city. Thank you for your service." % [_world.city_name, UiTheme.money(b.debt_left()), b.loans.size(), UiTheme.money(_world.funds)]
	_back.visible = not SaveFiles.find_rescue_path(_world.city_name).is_empty()
	_root.visible = true


func _build_ui() -> void:
	if _root != null:
		return
	layer = 15
	_root = Control.new()
	_root.theme = UiTheme.get_theme()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.03, 0.03, 0.02, 0.6)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiTheme.window_box(UiTheme.SPACE_28))
	center.add_child(panel)
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", UiTheme.SPACE_16)
	panel.add_child(col)
	col.add_child(UiTheme.label("A letter from the state", UiTheme.FONT_DISPLAY, UiTheme.BAD))
	_text = UiTheme.label("", UiTheme.FONT_SECTION)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(480, 0)
	col.add_child(_text)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTheme.SPACE_12)
	col.add_child(row)
	row.add_child(UiTheme.button("Resign and leave", func() -> void:
		_root.visible = false
		leave_requested.emit()))
	_back = UiTheme.button("Go back to before the debt", func() -> void:
		_root.visible = false
		go_back_requested.emit(), "Opens the copy that was saved when the first letter came")
	row.add_child(_back)
