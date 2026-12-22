class_name InfoViewBar
extends CanvasLayer
## Left-side panel for toggling heatmap info views.

var _overlay: InfoViewOverlay
var _buttons: Dictionary = {}


func setup(p_overlay: InfoViewOverlay) -> void:
	_overlay = p_overlay
	_build_ui()


func _build_ui() -> void:
	if not _buttons.is_empty():
		return
	var panel: PanelContainer = PanelContainer.new()
	panel.anchor_left = 0.0
	panel.anchor_top = 0.0
	panel.offset_left = 8
	panel.offset_top = 56
	add_child(panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	panel.add_child(vbox)

	var modes: Array[Array] = [
		["Normal", InfoViewOverlay.ViewMode.NONE],
		["Zones", InfoViewOverlay.ViewMode.ZONES],
		["Power", InfoViewOverlay.ViewMode.POWER],
		["Water", InfoViewOverlay.ViewMode.WATER],
		["Land Value", InfoViewOverlay.ViewMode.LAND_VALUE],
		["Pollution", InfoViewOverlay.ViewMode.POLLUTION],
		["Traffic", InfoViewOverlay.ViewMode.TRAFFIC],
		["Crime", InfoViewOverlay.ViewMode.CRIME],
		["Police", InfoViewOverlay.ViewMode.POLICE],
		["Fire", InfoViewOverlay.ViewMode.FIRE],
		["Health", InfoViewOverlay.ViewMode.HEALTH],
		["Education", InfoViewOverlay.ViewMode.EDUCATION],
	]
	for item: Array in modes:
		var label: String = str(item[0])
		var mode: InfoViewOverlay.ViewMode = item[1] as InfoViewOverlay.ViewMode
		var btn: Button = Button.new()
		btn.text = label
		btn.toggle_mode = true
		btn.button_pressed = (mode == InfoViewOverlay.ViewMode.NONE)
		btn.pressed.connect(func() -> void:
			if _overlay != null:
				_overlay.set_mode(mode)
			_sync_buttons(mode)
		)
		vbox.add_child(btn)
		_buttons[mode] = btn


func _sync_buttons(active_mode: InfoViewOverlay.ViewMode) -> void:
	for k: Variant in _buttons.keys():
		(_buttons[k] as Button).button_pressed = (k == active_mode)
