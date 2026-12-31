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
