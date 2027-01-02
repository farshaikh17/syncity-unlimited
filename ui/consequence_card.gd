class_name ConsequenceCard
extends ConfirmationDialog
## Shows the proposed placement before it can spend any money.

signal build_confirmed(service_id: String, tile: Vector2i)
signal bulldoze_confirmed(rect: Rect2i)
signal cancelled()

const BENEFIT_LABELS: Dictionary = {
	"power": "Power",
	"water": "Water",
	"jobs": "Jobs",
	"visitors": "Visitors a month",
	"land_value": "Land value",
	"happiness": "Happiness",
	"homes_reached": "Homes reached",
}

var _service_id: String
var _tile: Vector2i
var _bulldoze_rect: Rect2i


func _ready() -> void:
	title = "Confirm placement"
	ok_button_text = "Build"
	cancel_button_text = "Cancel"
	dialog_autowrap = true
	exclusive = true
	force_native = false
	confirmed.connect(_confirm)
	canceled.connect(_cancel)
	get_cancel_button().pressed.connect(_cancel)
	_paint()
	UiTheme.add_listener(_paint)


func _exit_tree() -> void:
	UiTheme.remove_listener(_paint)


## Only this confirmation window owns this theme. The existing confirm/cancel signals are unchanged.
func _paint() -> void:
	var local := Theme.new()
	var panel: StyleBoxFlat = WheelStyle.box(WheelStyle.ground(), 8, 18.0, true)
	panel.shadow_color = Color(0, 0, 0, 0.35)
	panel.shadow_size = 14
	panel.shadow_offset = Vector2(0, 6)
	local.set_stylebox("panel", "AcceptDialog", panel)
	local.set_constant("buttons_separation", "AcceptDialog", 12)
	var band: StyleBoxFlat = WheelStyle.box(WheelStyle.accent(), 8, 0.0, true)
	band.expand_margin_top = 32.0
	local.set_stylebox("embedded_border", "Window", band)
	local.set_stylebox("embedded_unfocused_border", "Window", band)
	local.set_constant("title_height", "Window", 32)
	local.set_font("title_font", "Window", WheelStyle.title_font())
	local.set_font_size("title_font_size", "Window", 20)
	local.set_color("title_color", "Window", WheelStyle.on_accent())
	local.set_color("title_outline_modulate", "Window", Color.TRANSPARENT)
	theme = local
	var sample: Label = WheelStyle.label("", 16, WheelStyle.ink())
	var content: Label = get_label()
	content.add_theme_font_override("font", sample.get_theme_font("font"))
	content.add_theme_font_size_override("font_size", 16)
	content.add_theme_color_override("font_color", WheelStyle.ink())
	sample.free()
	_paint_button(get_ok_button(), "main")
	_paint_button(get_cancel_button(), "quiet")


func _paint_button(button: Button, kind: String) -> void:
	var sample: Button = WheelStyle.button(button.text, kind, 16)
	for state: String in ["normal", "pressed", "hover", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, sample.get_theme_stylebox(state))
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(key, sample.get_theme_color(key))
	button.add_theme_font_override("font", sample.get_theme_font("font"))
	button.add_theme_font_size_override("font_size", 16)
	button.custom_minimum_size = Vector2(120.0, 42.0)
	UiTheme.enable_keyboard(button)
	sample.free()


func present(service_id: String, tile: Vector2i, result: Dictionary) -> void:
	_bulldoze_rect = Rect2i()
	ok_button_text = "Build"
	_service_id = service_id
	_tile = tile
	title = "Build " + str(result.get("name", "building"))
	var lines: PackedStringArray = [
		"Cost  " + UiTheme.money(int(result["price"])),
		"Monthly upkeep  " + UiTheme.money(int(result["monthly_upkeep"])),
	]
	for key: String in BENEFIT_LABELS:
		var amount: int = int(result["benefits"].get(key, 0))
		if amount != 0:
			lines.append("%s  %s" % [BENEFIT_LABELS[key], UiTheme.number(amount)])
	for risk: Dictionary in result["risks"]:
		lines.append("%s (%s) could damage %s." % [risk["name"], risk["chance"], risk["what"]])
	dialog_text = "\n".join(lines)
	popup_centered(Vector2i(460, 0))
	get_cancel_button().grab_focus()


func present_bulldoze(rect: Rect2i, clearance: int) -> void:
	_service_id = ""
	_bulldoze_rect = rect
	title = "Confirm demolition"
	ok_button_text = "Demolish"
	# The current bulldoze command refunds nothing. Its only charge is full-landfill clearance.
	dialog_text = "Remove the selected %d tiles? Buildings and infrastructure may be demolished.\nRefund  %s\nClearance cost  %s" % [rect.get_area(), UiTheme.money(0), UiTheme.money(clearance)]
	popup_centered(Vector2i(460, 0))
	get_cancel_button().grab_focus()


func _confirm() -> void:
	if _bulldoze_rect.has_area():
		var rect: Rect2i = _bulldoze_rect
		_bulldoze_rect = Rect2i()
		bulldoze_confirmed.emit(rect)
		return
	if _service_id.is_empty():
		return
	var service_id: String = _service_id
	_service_id = ""
	build_confirmed.emit(service_id, _tile)


func _cancel() -> void:
	if _service_id.is_empty() and not _bulldoze_rect.has_area():
		return
	_service_id = ""
	_bulldoze_rect = Rect2i()
	hide()
	cancelled.emit()
