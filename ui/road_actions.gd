class_name RoadActions
extends VBoxContainer
## "Change this road": everything that can be done to the clicked road, in one place with a picture and a plain name. A change that
## fits this stretch happens at once; one that needs a drag or a choice of place picks up the tool for it.

signal changed(tile: Vector2i)
signal tool_wanted(label: String)
signal lanes_wanted(node: Vector2i)

const CARD: Vector2 = Vector2(90, 87)
## Choices that wait behind one card: group -> {"label", "picture", "tip"}.
const GROUPS: Dictionary = {
	"middle": {"label": "Middle of road", "picture": "reshape", "tip": "Park strip, trees, cycle path or parking. Under a flyover too"},
	"walk": {"label": "Footpath", "picture": "footpath", "tip": "Widen it, and put trees, benches, a statue or a fountain on it"},
	"street": {"label": "Benches and flowers", "picture": "walk_benches", "tip": "Put benches or flower beds beside this stretch, or clear it"},
	"transit": {"label": "Tram or metro", "picture": "tram", "tip": "Public transport along this road"},
}
const UNDER_NAMES: Dictionary = {"park": "Park strip", "trees": "Trees", "cycle": "Cycle path", "pavement": "Middle walkway", "parking": "Parking"}

var _world: SimWorld
var _tile: Vector2i
var _more: bool = false
var _group: String = "" # the set of choices that is open, "" for the first page
var _grid: GridContainer
var _preview: Label
var _preview_default: String
var _bridge_choice: OptionButton


func show_for(world: SimWorld, tile: Vector2i) -> void:
	_world = world
	if tile != _tile:
		_more = false
		_group = ""
	_tile = tile
	visible = true
	_rebuild()


## What the panel offers for a tile, the common choices first: [{"id", "label", "picture", "price", "tip", "more", "group"}].
static func offers(world: SimWorld, tile: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rg: RoadGraph = world.road_graph
	if rg.is_junction(tile):
		if LaneControl.can_control(rg, tile):
			out.append(_offer("lanes:%d,%d" % [tile.x, tile.y], "Lanes and turns", "lanes", 0, "Choose which way each lane turns"))
			out.append(_offer("control:lights", "Traffic lights", "junction_lights", int(RoadBuilder.JUNCTION_COST["lights"]), "Passes more cars"))
			out.append(_offer("control:stop", "Stop signs", "junction_stop", int(RoadBuilder.JUNCTION_COST["stop"]), "For quiet junctions"))
		var bridge: Dictionary = Footbridges.plan(rg, tile)
		if str(bridge["problem"]).is_empty():
			out.append(_offer("footbridge", "Footbridge" if bool(bridge["add"]) else "Remove footbridge", "footbridge", int(bridge["cost"]), "People cross overhead"))
		out.append(_offer("tool:Flyover", "Flyover", "flyover", -1, "Drag along the road, over this junction"))
		out.append(_offer("tool:Roundabout", "Roundabout", "roundabout", -1, "Click to place it", true))
		return out
	for node: Vector2i in turn_ends(rg, tile):
		out.append(_offer("lanes:%d,%d" % [node.x, node.y], "Turns, %s end" % _side(tile, node), "lanes", 0, "Lanes and turns at the junction %s of here" % _side(tile, node)))
	out.append(_offer("tool:Flyover", "Flyover", "flyover", -1, "Drag along the road to build one over it"))
	var under: bool = RoadReshape.covered(rg, tile)
	for use: String in RoadReshape.USES:
		var todo: Dictionary = RoadReshape.plan(rg, tile, tile, use)
		if str(todo["problem"]).is_empty():
			var where: String = "Under the flyover, along this stretch" if under else "Takes a lane from each side of this stretch"
			out.append(_offer("middle:" + use, str(UNDER_NAMES[use]), "median_" + use, int(todo["cost"]), where))
	if str(RoadReshape.plan(rg, tile, tile, "open")["problem"]).is_empty():
		out.append(_offer("middle:open", "Lanes back", "median_open", 0, "Gives the middle back to cars"))
	var bus: Dictionary = BusLanes.plan(rg, tile, tile)
	if str(bus["problem"]).is_empty():
		out.append(_offer("bus", "Bus lane" if bool(bus["add"]) else "Remove bus lane", "bus_lane", 0, "Buses pass the queue, cars lose a lane"))
	_footpath_offers(rg, tile, out)
	_furniture_offers(world, tile, out)
	out.append(_offer("tool:Footpath", "Footpath beside", "footpath", -1, "Drag on the squares next to the road"))
	out.append(_offer("tool:Tram", "Tram", "tram", -1, "Click the stops"))
	out.append(_offer("tool:Metro", "Metro", "metro", -1, "Click the stations"))
	out.append(_offer("tool:Turn one-way", "Turn one-way", "flip", -1, "For one-way streets", true))
	out.append(_offer("tool:Truck ban", "Truck ban", "trucks", -1, "Keeps trucks off", true))
	if RoadGraph.is_highway(rg.get_road_type(tile)):
		out.append(_offer("tool:Highway toll", "Highway toll", "toll", -1, "Earns money", true))
	return out


## Widening first; once a side is wide, what to stand on it.
static func _footpath_offers(rg: RoadGraph, tile: Vector2i, out: Array[Dictionary]) -> void:
	var sides: Array[int] = SideWalks.sides_of(rg, tile)
	var wide: int = int(rg.extras.side.get(tile, 0))
	var open: Array[int] = []
	for dir: int in sides:
		if (wide & (1 << dir)) == 0:
			var todo: Dictionary = SideWalks.plan(rg, tile, [dir], "plain")
			if str(todo["problem"]).is_empty():
				open.append(dir)
				out.append(_offer("walk:plain:%d" % dir, "Widen %s side" % SideWalks.NAMES[dir], "walk_side_%d" % dir, int(todo["cost"]), "Footpath takes the outside lane on the %s side" % SideWalks.NAMES[dir]))
	if open.size() == 2:
		var both: Dictionary = SideWalks.plan(rg, tile, open, "plain")
		if str(both["problem"]).is_empty():
			out.append(_offer("walk:plain:%d,%d" % [open[0], open[1]], "Both sides", "walk_both", int(both["cost"]), "Widen both footpaths", true))
	if (wide & 15) == 0:
		return
	for use: String in SideWalks.DECOR:
		var todo: Dictionary = SideWalks.plan(rg, tile, [], use)
		if str(todo["problem"]).is_empty():
			var label: String = str((SideWalks.DECOR[use] as Dictionary)["label"])
			out.append(_offer("walk:%s:" % use, label, "walk_" + use, int(todo["cost"]), "On the widened footpath of this stretch"))
	out.append(_offer("walk:remove:", "Restore lane", "walk_remove", 0, "Gives the lane back to cars"))


## Benches and flower beds beside this stretch.
static func _furniture_offers(world: SimWorld, tile: Vector2i, out: Array[Dictionary]) -> void:
	if not StreetFurniture.fits(world.road_graph, tile):
		return
	var pictures: Dictionary = {"benches": "walk_benches", "flowers": "median_park", "none": "walk_remove"}
	var count: String = "%d of %d road squares used" % [StreetFurniture.used(world.road_graph), StreetFurniture.limit(world)]
	for use: String in StreetFurniture.USES:
		var todo: Dictionary = StreetFurniture.plan(world, tile, use)
		if str(todo["problem"]).is_empty():
			var tip: String = "Removes benches, bins and planters from this stretch" if use == "none" else "Along this stretch. " + count
			out.append(_offer("furnish:" + use, str((StreetFurniture.USES[use] as Dictionary)["label"]), str(pictures[use]), int(todo["cost"]), tip))
	if str(StreetFurniture.plan(world, tile, "auto")["problem"]).is_empty():
		out.append(_offer("furnish:auto", "As it was", "walk_plain", 0, "Lets the street furnish itself again"))


## The junctions at the two ends of this stretch where turns can be set.
static func turn_ends(rg: RoadGraph, tile: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var eid: int = rg.get_edge_for_tile(tile)
	if eid < 0:
		return out
	var path: Array = rg.edges[eid]["tiles"] as Array
	for node: Vector2i in [path[0], path[path.size() - 1]]:
		if not out.has(node) and LaneControl.can_control(rg, node):
			out.append(node)
	return out


static func _side(from: Vector2i, to: Vector2i) -> String:
	var d: Vector2i = to - from
	if absi(d.x) >= absi(d.y):
		return "east" if d.x > 0 else "west"
	return "south" if d.y > 0 else "north"


## price -1: it picks up a tool, so the price depends on where it goes.
static func _offer(id: String, label: String, picture: String, price: int, tip: String, more: bool = false) -> Dictionary:
	var group: String = "middle" if id.begins_with("middle:") else ("walk" if id.begins_with("walk:") or id == "tool:Footpath" else ("street" if id.begins_with("furnish:") else ("transit" if id == "tool:Tram" or id == "tool:Metro" else "")))
	return {"id": id, "label": label, "picture": picture, "price": price, "tip": tip, "more": more, "group": group}


func choose(id: String) -> void:
	var bus: CommandBus = _world.command_bus
	var rest: String = id.substr(id.find(":") + 1)
	if id.begins_with("lanes:"):
		var xy: PackedStringArray = rest.split(",")
		lanes_wanted.emit(Vector2i(int(xy[0]), int(xy[1])))
		return
	if id.begins_with("group:") or id == "back":
		_group = "" if id == "back" else rest
		_rebuild()
		return
	if id.begins_with("tool:"):
		tool_wanted.emit(rest)
		return
	if id.begins_with("control:"):
		bus.set_junction(_tile, rest)
	elif id.begins_with("middle:"):
		bus.reshape_road(_tile, _tile, rest)
	elif id == "footbridge":
		bus.toggle_footbridge(_tile)
	elif id.begins_with("walk:"):
		var parts: PackedStringArray = id.split(":")
		var dirs: Array = []
		for d: String in parts[2].split(",", false):
			dirs.append(int(d))
		bus.widen_footpath(_tile, dirs, parts[1])
	elif id.begins_with("furnish:"):
		bus.furnish_street(_tile, rest)
	elif id == "bus":
		bus.toggle_bus_lane(_tile, _tile)
	changed.emit(_tile)


func _rebuild() -> void:
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()
	add_theme_constant_override("separation", UiTheme.SPACE_8)
	var heading: String = "Change this road" if _group.is_empty() else str(GROUPS[_group]["label"])
	add_child(UiTheme.label(heading, UiTheme.FONT_SECTION))
	if _group.is_empty() and not _world.road_graph.is_junction(_tile):
		var name_row: HBoxContainer = HBoxContainer.new()
		add_child(name_row)
		var street: LineEdit = LineEdit.new()
		street.name = "StreetName"
		street.placeholder_text = "Street name"
		street.text = str(_world.street_names.get(_tile, ""))
		street.max_length = 48
		street.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_row.add_child(street)
		var rename: Callable = func() -> void:
			if _world.rename_street(_tile, street.text):
				changed.emit(_tile)
		var rename_button: Button = UiTheme.button("Rename", rename, "Name this stretch of road between junctions; empty removes the name")
		UiTheme.enable_keyboard(rename_button)
		name_row.add_child(rename_button)
		street.text_submitted.connect(func(_words: String) -> void: rename.call())

	if _world.road_graph.get_level(_tile) == RoadGraph.LEVEL_BRIDGE and _group.is_empty():
		add_child(UiTheme.label("Change bridge type", UiTheme.FONT_EMPHASIS))
		_bridge_choice = OptionButton.new()
		BridgeChoice.fill(_bridge_choice, _world.road_graph, _world.road_graph.get_road_type(_tile), str(_world.road_graph.extras.bridge_style.get(_tile, BridgeTypes.DEFAULT)), _tile)
		add_child(_bridge_choice)
		add_child(UiTheme.button("Change bridge", func() -> void:
			var id: String = str(_bridge_choice.get_item_metadata(_bridge_choice.selected))
			if _world.command_bus.change_bridge_style(_tile, id):
				changed.emit(_tile)
			else:
				_preview.text = _world.last_action_error))

	_preview_default = "Point to a card to see what changes."
	_preview = UiTheme.label(_preview_default, UiTheme.FONT_SMALL, UiTheme.MUTED)
	_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview.custom_minimum_size = Vector2(280, 43)
	add_child(_preview)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 5)
	_grid.add_theme_constant_override("v_separation", 5)
	add_child(_grid)
	var all: Array[Dictionary] = offers(_world, _tile)
	var hidden: int = 0
	var shown: Array[String] = []
	if not _group.is_empty():
		var back: Button = UiTheme.button("Back", func() -> void: choose.call_deferred("back"), "Return to all road options")
		UiTheme.enable_keyboard(back)
		add_child(back)
		move_child(back, _grid.get_index())
	var waiting: Dictionary = {}
	for offer: Dictionary in all:
		var needs: String = _tool_of(str(offer["id"]))
		var opens: int = Beginner.opens_at(_world, needs)
		if opens > 0:
			waiting[needs] = opens
			continue
		var group: String = str(offer["group"])
		if not _group.is_empty():
			if group == _group:
				_grid.add_child(_card(offer))
		elif bool(offer["more"]) and not _more:
			hidden += 1
		elif group.is_empty():
			_grid.add_child(_card(offer))
		elif not shown.has(group):
			shown.append(group)
			var head: Dictionary = GROUPS[group] as Dictionary
			_grid.add_child(_card(_offer("group:" + group, str(head["label"]), str(head["picture"]), -1, str(head["tip"]))))
	if not waiting.is_empty() and _group.is_empty():
		var note: Label = UiTheme.label(Beginner.coming(waiting), UiTheme.FONT_SMALL, UiTheme.MUTED)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size = Vector2(280, 0)
		add_child(note)
	if hidden > 0:
		add_child(UiTheme.button("More options", func() -> void:
			_more = true
			_rebuild.call_deferred()
		))


## The menu tool an offer belongs to, for beginner mode.
static func _tool_of(id: String) -> String:
	if id.begins_with("tool:"):
		return id.trim_prefix("tool:")
	if id.begins_with("lanes:"):
		return "Turning lanes"
	if id.begins_with("middle:") or id.begins_with("walk:") or id.begins_with("furnish:"):
		return "Reshape road"
	if id.begins_with("control:"):
		return "Traffic lights"
	return {"footbridge": "Footbridge", "bus": "Bus lane"}.get(id, "")


func _card(offer: Dictionary) -> Button:
	var btn: Button = Button.new()
	UiTheme.enable_keyboard(btn)
	btn.custom_minimum_size = CARD
	var price: int = int(offer["price"])
	var detail: String = str(offer["tip"])
	if price > 0:
		detail += " · " + UiTheme.money(price)
	btn.tooltip_text = detail
	btn.mouse_entered.connect(func() -> void: _preview.text = detail)
	btn.mouse_exited.connect(func() -> void: _preview.text = _preview_default)
	btn.focus_entered.connect(func() -> void: _preview.text = detail)
	btn.focus_exited.connect(func() -> void: _preview.text = _preview_default)
	btn.set_meta("label", str(offer["label"]))
	UiTheme.flat(btn)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", UiTheme.SPACE_0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 3
	box.offset_right = -3
	box.offset_top = 3
	btn.add_child(box)
	var picture: CardPicture = CardPicture.create(str(offer["picture"]))
	picture.custom_minimum_size = Vector2(0, 40)
	box.add_child(picture)
	var words: Array[String] = [str(offer["label"]), UiTheme.money(price) if price > 0 else ""]
	for text: String in words:
		if text.is_empty():
			continue
		var l: Label = UiTheme.label(text, UiTheme.FONT_SMALL, UiTheme.MUTED if text.begins_with("$") else UiTheme.TEXT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(l)
	var id: String = str(offer["id"])
	btn.pressed.connect(func() -> void: choose.call_deferred(id))
	return btn
