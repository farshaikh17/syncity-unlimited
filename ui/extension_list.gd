class_name ExtensionList
extends VBoxContainer
## The "make it bigger" part of a public building's details: what can be added, what it does and what it costs.

signal added(tile: Vector2i)
signal preview_requested(tile: Vector2i, id: String, spot: Vector2i)
signal preview_cleared

var _world: SimWorld


## Fills the list for the building on this tile. Hides itself when that building can't be extended.
func show_for(world: SimWorld, tile: Vector2i) -> void:
	preview_cleared.emit()
	_world = world
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()
	var b: Dictionary = Extensions.building_at(world, tile)
	var options: Array[Dictionary] = Extensions.options_for(str(b.get("def_id", "")))
	visible = not options.is_empty()
	if not visible:
		return
	add_child(HSeparator.new())
	add_child(UiTheme.label("Upgrades", UiTheme.FONT_SECTION))
	var hint: Label = UiTheme.label("Choose a side, then hover over Buy to preview the upgrade on the building.", UiTheme.FONT_CAPTION, UiTheme.MUTED)
	if bool(options[0].get("stack", false)):
		hint.text = "Hover over Buy to preview the new section on the tower."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(hint)
	var rows: VBoxContainer = self
	if options.size() > 3:
		var scroll: ScrollContainer = ScrollContainer.new()
		scroll.custom_minimum_size.y = 240
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		add_child(scroll)
		rows = VBoxContainer.new()
		rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(rows)
	for def: Dictionary in options:
		_add_option(rows, tile, b, def)


func _add_option(rows: VBoxContainer, tile: Vector2i, b: Dictionary, def: Dictionary) -> void:
	var id: String = str(def["id"])
	var have: int = Extensions.count(b, id)
	var why: String = Extensions.problem(_world, tile, id)
	var row: HBoxContainer = HBoxContainer.new()
	rows.add_child(row)
	var texts: VBoxContainer = VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", UiTheme.SPACE_0)
	row.add_child(texts)
	texts.add_child(UiTheme.label("%s  %d of %d" % [str(def["name"]), have, int(def["max"])], UiTheme.FONT_SMALL))
	var mats: String = _world.deposits.materials_text(_world, def)
	var note: Label = UiTheme.label("%s, %s a month%s" % [str(def["text"]), UiTheme.money(int(def["upkeep"])), ("\n" + mats) if not mats.is_empty() else ""], UiTheme.FONT_CAPTION, UiTheme.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(170, 0)
	texts.add_child(note)
	if have >= int(def["max"]):
		row.add_child(UiTheme.label("Built", UiTheme.FONT_SMALL, UiTheme.GOOD))
		return
	var controls: VBoxContainer = VBoxContainer.new()
	controls.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(controls)
	var side: OptionButton = null
	var stacked: bool = bool(def.get("stack", false))
	if not stacked:
		side = OptionButton.new()
		side.add_item("Choose side")
		side.set_item_metadata(0, Extensions.AUTO_SPOT)
		var spots: Dictionary = Extensions.side_spots(_world, b)
		for key: String in spots:
			side.add_item(key)
			side.set_item_metadata(side.item_count - 1, spots[key])
		if side.item_count == 1:
			side.set_item_text(0, "No space")
			side.disabled = true
		side.tooltip_text = "Position relative to the building's street-facing front"
		controls.add_child(side)
	var chosen: Callable = func() -> Vector2i:
		if stacked or side.disabled:
			return Extensions.AUTO_SPOT
		return side.get_selected_metadata() as Vector2i
	var total: int = int(def["cost"]) + _world.deposits.materials_bill(_world, def)
	var add: Button = UiTheme.button("Buy " + UiTheme.money(total), func() -> void:
		preview_cleared.emit()
		_world.command_bus.extend(tile, id, chosen.call() as Vector2i)
		added.emit(tile)
	)
	add.disabled = not why.is_empty() or not stacked
	if not why.is_empty():
		note.text += "\n" + why
	add.tooltip_text = why if not why.is_empty() else ("Preview this upgrade, then click to buy" if stacked else "Choose a side before buying")
	controls.add_child(add)
	var preview: Callable = func() -> void:
		var spot: Vector2i = chosen.call() as Vector2i
		if not stacked and spot == Extensions.AUTO_SPOT and not side.disabled:
			spot = side.get_item_metadata(1) as Vector2i
		preview_requested.emit(tile, id, spot)
	row.mouse_entered.connect(preview)
	row.mouse_exited.connect(func() -> void: preview_cleared.emit())
	add.mouse_entered.connect(preview)
	add.mouse_exited.connect(func() -> void: preview_cleared.emit())
	add.focus_entered.connect(preview)
	add.focus_exited.connect(func() -> void: preview_cleared.emit())
	if not stacked:
		side.mouse_entered.connect(preview)
		side.mouse_exited.connect(func() -> void: preview_cleared.emit())
		side.item_selected.connect(func(index: int) -> void:
			add.disabled = index == 0 or not why.is_empty()
			add.tooltip_text = why if not why.is_empty() else ("Choose a side before buying" if index == 0 else "Preview this upgrade, then click to buy")
			preview.call()
		)
