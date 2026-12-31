class_name OptionRows
extends VBoxContainer
## The switches of a city (CityOptions), one row each. Used before a new city starts and, for the city being played, in the menu.

signal changed(key: String, value: Variant)

const CHECKS: Array[Dictionary] = [
	{"key": "beginner", "text": "Beginner mode: tools appear as the city grows", "tip": "Off: every tool is in the menus from the start. Locked ones show when they open"},
	{"key": "computer_towns", "text": "Towns run by the computer next door", "tip": "Off: only your own cities are your neighbours. Holds for all your cities in the region."},
	{"key": "resources_run_out", "text": "Coal, oil and ore can run out", "tip": "Off: mines and wells never empty the ground"},
	{"key": "small_streets", "text": "Large zones get their own small streets", "tip": "Also a button above the zone cards"},
	{"key": "homelessness", "text": "People can lose their homes", "tip": "When rent is too dear or there is no work. Off: nobody sleeps rough"},
	{"key": "road_wear", "text": "Road wear and accidents", "tip": "Busy roads need repairs and now and then have an accident. Off: never"},
	{"key": "parking", "text": "Parking", "tip": "Shops, offices and factories need room for cars; build car parks where they are short. Off: nobody needs a space"},
	{"key": "slums", "text": "Slums can appear", "tip": "People without a home put up simple homes near work. Off: none appear"},
	{"key": "weather", "text": "Weather changes: rain, snow, storms", "tip": "Off: always clear, and solar and wind plants make the same every day"},
	{"key": "fires", "text": "Buildings can catch fire", "tip": "Fire engines answer from fire stations. Off: nothing burns, and fires now burning go out"},
	{"key": "smoke", "text": "Smoke from chimneys", "tip": "Factories and power plants. Off: no smoke is drawn"},
	{"key": "can_resign", "text": "The state can ask you to resign over debt", "tip": "After two warning letters you may be asked to leave the city"},
	{"key": "unlimited_money", "text": "Unlimited money (cheat: permanently blocks new achievements in this city)", "tip": "Previously earned achievements stay. Turning this off cannot restore eligibility."},
]


func setup(values: Dictionary) -> void:
	for child: Node in get_children():
		child.queue_free()
	add_theme_constant_override("separation", UiTheme.SPACE_6)
	_pick("Growth", CityOptions.GROWTH_NAMES, int(values["growth"]), func(i: int) -> void: changed.emit("growth", i))
	_pick("Disasters", DisasterSystem.FREQUENCY_NAMES, int(values["disasters"]), func(i: int) -> void: changed.emit("disasters", i))
	_pick("Futuristic buildings", CityOptions.FUTURE_NAMES, CityOptions.FUTURE_MODES.find(str(values["future"])), func(i: int) -> void: changed.emit("future", CityOptions.FUTURE_MODES[i]))
	for item: Dictionary in CHECKS:
		var key: String = str(item["key"])
		var box: CheckBox = CheckBox.new()
		box.text = str(item["text"])
		box.tooltip_text = str(item["tip"])
		box.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.set_pressed_no_signal(bool(values[key]))
		box.toggled.connect(func(on: bool) -> void: changed.emit(key, on))
		add_child(box)


func _pick(title: String, names: Array[String], selected: int, change: Callable) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	var name_label: Label = UiTheme.label(title, UiTheme.FONT_BODY)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	var btn: OptionButton = OptionButton.new()
	for n: String in names:
		btn.add_item(n)
	btn.selected = maxi(0, selected)
	btn.item_selected.connect(change)
	row.add_child(btn)
	add_child(row)
