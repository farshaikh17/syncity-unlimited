class_name ExtensionList
extends VBoxContainer
## The "make it bigger" part of a public building's details: what can be added, what it does and what it costs.

signal added(tile: Vector2i)

var _world: SimWorld


## Fills the list for the building on this tile. Hides itself when that building can't be extended.
func show_for(world: SimWorld, tile: Vector2i) -> void:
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
	add_child(UiTheme.label("Add sections" if bool((options[0] as Dictionary).get("stack", false)) else "Make it bigger", 14, UiTheme.MUTED))
	for def: Dictionary in options:
		_add_option(tile, b, def)


func _add_option(tile: Vector2i, b: Dictionary, def: Dictionary) -> void:
	var id: String = str(def["id"])
	var have: int = Extensions.count(b, id)
	var why: String = Extensions.problem(_world, tile, id)
	var row: HBoxContainer = HBoxContainer.new()
	add_child(row)
	var texts: VBoxContainer = VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 0)
	row.add_child(texts)
	var level: bool = Extensions.is_level(def)
	var cost: int = Extensions.price(_world, b, def)
	var upkeep: int = Extensions.monthly(_world, b, def)
	texts.add_child(UiTheme.label("%s  %d" % [str(def["name"]), have] if level else "%s  %d of %d" % [str(def["name"]), have, int(def["max"])], 13))
	var mats: String = _world.deposits.materials_text(_world, def)
	var note: Label = UiTheme.label("%s, %s a month%s" % [str(def["text"]), UiTheme.money(upkeep), ("\n" + mats) if not mats.is_empty() else ""], 12, UiTheme.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(170, 0)
	texts.add_child(note)
	if not level and have >= int(def["max"]):
		row.add_child(UiTheme.label("Built", 13, UiTheme.GOOD))
		return
	var add: Button = UiTheme.button(UiTheme.money(cost), func() -> void:
		_world.command_bus.extend(tile, id)
		added.emit(tile)
	)
	add.disabled = not why.is_empty()
	add.tooltip_text = why if not why.is_empty() else ("Upgrade to level %d" % (have + 1) if level else "Add this section to the tower" if bool(def.get("stack", false)) else "Build it beside this one")
	add.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(add)
