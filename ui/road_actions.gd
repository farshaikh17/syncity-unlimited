class_name RoadActions
extends VBoxContainer
## "Change this road": everything that can be done to the clicked road, in one place with a picture and a plain name. A change that
## fits this stretch happens at once; one that needs a drag or a choice of place picks up the tool for it.

signal changed(tile: Vector2i)
signal tool_wanted(label: String)
signal lanes_wanted(node: Vector2i)

const CARD: Vector2 = Vector2(90, 78)
const UNDER_NAMES: Dictionary = {"park": "Park strip", "trees": "Trees", "cycle": "Cycle path", "pavement": "Middle walkway", "parking": "Parking"}

static var _tip_seen: bool = false

var _world: SimWorld
var _tile: Vector2i
var _more: bool = false
var _grid: GridContainer


func show_for(world: SimWorld, tile: Vector2i) -> void:
	_world = world
	if tile != _tile:
		_more = false
	_tile = tile
	visible = true
	_rebuild()


## What the panel offers for a tile, the common choices first: [{"id", "label", "picture", "price", "tip", "more"}].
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
			out.append(_offer("middle:" + use, str(UNDER_NAMES[use]), "reshape", int(todo["cost"]), where))
	if str(RoadReshape.plan(rg, tile, tile, "open")["problem"]).is_empty():
		out.append(_offer("middle:open", "Lanes back", "reshape", 0, "Gives the middle back to cars"))
	var bus: Dictionary = BusLanes.plan(rg, tile, tile)
	if str(bus["problem"]).is_empty():
		out.append(_offer("bus", "Bus lane" if bool(bus["add"]) else "Remove bus lane", "bus_lane", 0, "Buses pass the queue, cars lose a lane"))
	out.append(_offer("tool:Footpath", "Footpath beside", "footpath", -1, "Drag on the squares next to the road"))
	out.append(_offer("tool:Tram", "Tram", "tram", -1, "Click the stops", true))
	out.append(_offer("tool:Metro", "Metro", "metro", -1, "Click the stations", true))
	out.append(_offer("tool:Turn one-way", "Turn one-way", "flip", -1, "For one-way streets", true))
	out.append(_offer("tool:Truck ban", "Truck ban", "trucks", -1, "Keeps trucks off", true))
	if RoadGraph.is_highway(rg.get_road_type(tile)):
		out.append(_offer("tool:Highway toll", "Highway toll", "toll", -1, "Earns money", true))
	return out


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
	return {"id": id, "label": label, "picture": picture, "price": price, "tip": tip, "more": more}


func choose(id: String) -> void:
	var bus: CommandBus = _world.command_bus
	var rest: String = id.substr(id.find(":") + 1)
	if id.begins_with("lanes:"):
		var xy: PackedStringArray = rest.split(",")
		lanes_wanted.emit(Vector2i(int(xy[0]), int(xy[1])))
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
	elif id == "bus":
		bus.toggle_bus_lane(_tile, _tile)
	changed.emit(_tile)


func _rebuild() -> void:
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()
	add_child(UiTheme.label("Change this road", 16))
	if not _tip_seen:
		_tip_seen = true
		var tip: Label = UiTheme.label("Tip: click a picture. Hold the mouse over one to see what it does.", 12, UiTheme.MUTED)
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tip.custom_minimum_size = Vector2(280, 0)
		add_child(tip)
	_grid = GridContainer.new()
	_grid.columns = 3
	add_child(_grid)
	var hidden: int = 0
	for offer: Dictionary in offers(_world, _tile):
		if bool(offer["more"]) and not _more:
			hidden += 1
			continue
		_grid.add_child(_card(offer))
	if hidden > 0:
		add_child(UiTheme.button("More options", func() -> void:
			_more = true
			_rebuild.call_deferred()
		))


func _card(offer: Dictionary) -> Button:
	var btn: Button = Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = CARD
	btn.tooltip_text = str(offer["tip"])
	btn.set_meta("label", str(offer["label"]))
	UiTheme.flat(btn)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.add_child(box)
	var picture: CardPicture = CardPicture.create(str(offer["picture"]))
	picture.custom_minimum_size = Vector2(0, 40)
	box.add_child(picture)
	var price: int = int(offer["price"])
	var words: Array[String] = [str(offer["label"]), UiTheme.money(price) if price > 0 else ""]
	for text: String in words:
		if text.is_empty():
			continue
		var l: Label = UiTheme.label(text, 11)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.clip_text = true
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(l)
	var id: String = str(offer["id"])
	btn.pressed.connect(func() -> void: choose.call_deferred(id))
	return btn
