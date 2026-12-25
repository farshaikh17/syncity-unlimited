class_name PlanBar
extends CanvasLayer
## The Plan button (key P) and, while planning, what the plan costs and does, with Build and Discard.

signal message(text: String)

var plan: PlanMode
var _world: SimWorld
var _tool: ToolController
var _camera: CameraRig
var _view: PlanView
var _button: Button
var _panel: PanelContainer
var _text: Label
var _effect: Label
var _build: Button
var _undo_last: Button


func setup(p_world: SimWorld, p_tool: ToolController, p_camera: CameraRig, p_view: PlanView) -> void:
	if plan != null:
		plan.discard_hook()
		plan = null
	_world = p_world
	_tool = p_tool
	_camera = p_camera
	_view = p_view
	_view.mesh = null
	_build_ui()
	_refresh()


func start() -> void:
	if plan != null or _world == null:
		return
	plan = PlanMode.new(_world)
	plan.changed.connect(_refresh)
	_tool.setup(plan.draft, _camera)
	_refresh()


func build() -> void:
	if plan == null or plan.cost() > _world.funds:
		return
	var failed: int = plan.build()
	message.emit("The plan is built." if failed == 0 else "Built, but %d changes no longer fit." % failed)
	_end()


func discard() -> void:
	if plan == null:
		return
	plan.discard_hook()
	_end()


func _end() -> void:
	plan = null
	_tool.setup(_world, _camera)
	_view.mesh = null
	_refresh()


func _remove_last() -> void:
	plan.remove_last()
	_tool.setup(plan.draft, _camera) # a fresh copy of the city
	_refresh()


func _show_effect() -> void:
	var e: Dictionary = plan.effect()
	var was: Dictionary = e["before"]
	var will: Dictionary = e["after"]
	_effect.text = "Journey to work %.1f → %.1f min\nFull roads %d%% → %d%%\nWorkers with a job %d%% → %d%%\nRiders a day %d → %d" % [
		was["minutes"], will["minutes"], roundi(was["full"]), roundi(will["full"]), roundi(was["jobs"]), roundi(will["jobs"]), roundi(was["riders"]), roundi(will["riders"])]
	_effect.visible = true


func _unhandled_key_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k == null or not k.pressed or k.echo or not visible:
		return
	if k.keycode == KEY_P and not (k.ctrl_pressed or k.meta_pressed or k.alt_pressed):
		# Never throws a plan away: with changes in it, only Build or Discard end it.
		if plan == null:
			start()
		elif plan.commands.is_empty():
			discard()
		get_viewport().set_input_as_handled()
	elif plan != null and k.keycode == KEY_Z and (k.ctrl_pressed or k.meta_pressed) and not k.shift_pressed:
		_remove_last() # not the undo of the real city
		get_viewport().set_input_as_handled()


func _refresh() -> void:
	if _panel == null:
		return
	_button.visible = plan == null
	_panel.visible = plan != null
	_effect.visible = false
	if plan == null:
		return
	var cost: int = plan.cost()
	var upkeep: int = plan.upkeep_change()
	_text.text = "Planning. Nothing is spent until you press Build.\n%d change%s · cost %s · upkeep %s%s a month" % [
		plan.commands.size(), "" if plan.commands.size() == 1 else "s", UiTheme.money(cost), "+" if upkeep >= 0 else "-", UiTheme.money(absi(upkeep))]
	_build.disabled = plan.commands.is_empty() or cost > _world.funds
	_build.text = "Not enough money" if cost > _world.funds else "Build"
	_undo_last.disabled = plan.commands.is_empty()
	_view.show_plan(_world, plan.draft)


func _build_ui() -> void:
	if _panel != null:
		return
	layer = 3
	_button = UiTheme.button("Plan", start, "Try changes first: see cost and effect, then build or discard (P)")
	_button.theme = UiTheme.get_theme()
	UiTheme.dock_button(_button, UiTheme.RADIUS_BUTTON)
	_button.custom_minimum_size = Vector2(78, 36)
	_button.anchor_left = 1.0
	_button.anchor_right = 1.0
	_button.anchor_top = 1.0
	_button.anchor_bottom = 1.0
	_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_button.offset_right = -UiTheme.SCREEN_EDGE
	_button.offset_bottom = -UiTheme.SCREEN_EDGE - 70.0
	add_child(_button)
	var btn_ref: WeakRef = weakref(_button)
	UiTheme.add_listener(func() -> void:
		var b: Button = btn_ref.get_ref() as Button
		if b != null:
			b.theme = UiTheme.get_theme()
			UiTheme.dock_button(b, UiTheme.RADIUS_BUTTON))
	_panel = PanelContainer.new()
	_panel.theme = UiTheme.get_theme()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.offset_top = 52.0
	add_child(_panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_panel.add_child(box)
	_text = UiTheme.label("", 14)
	box.add_child(_text)
	_effect = UiTheme.label("", 13)
	box.add_child(_effect)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	row.add_child(UiTheme.button("See the effect", _show_effect, "Counts the traffic as it would be. A big city takes a moment"))
	_build = UiTheme.button("Build", build, "Spend the money and make every planned change")
	row.add_child(_build)
	_undo_last = UiTheme.button("Remove last", _remove_last, "Take the last change out of the plan (Ctrl+Z)")
	row.add_child(_undo_last)
	row.add_child(UiTheme.button("Discard", discard, "Forget the plan. Nothing was spent"))
