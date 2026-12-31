class_name SightsPage
extends VBoxContainer
## The City Hall page about special buildings: what each one in the city does, and what the ones not built yet would do.

## Effect keys in data/services.json and how to say them in plain words.
const EFFECTS: Array[Dictionary] = [
	{"key": "attraction", "text": "Draws visitors (%d sight points)"},
	{"key": "hotel_beds", "text": "%d beds for visitors"},
	{"key": "landmark_jobs", "text": "Adds %d jobs for your people"},
	{"key": "demand_c", "text": "Raises the wish for shops and hotels"},
	{"key": "limit_shops", "text": "Room for %d more shops"},
	{"key": "limit_offices", "text": "Room for %d more office jobs"},
	{"key": "limit_industry", "text": "Room for %d more factory jobs"},
	{"key": "limit_homes", "text": "Room for %d more people to move in"},
	{"key": "trade_capacity", "text": "Trade with neighbours: %d units a month"},
]


## The plain sentences for one building definition. Empty when it has no such effect.
static func effect_lines(def: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for e: Dictionary in EFFECTS:
		var v: float = float(def.get(str(e["key"]), 0.0))
		if v <= 0.0:
			continue
		var text: String = str(e["text"])
		out.append(text % roundi(v) if text.contains("%d") else text)
	if bool(def.get("wonder", false)):
		out.append("A wonder: only one in the whole region")
	return out


func refresh(world: SimWorld) -> void:
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()
	add_child(_wrapped("Special buildings bring visitors, jobs and room to grow. Here is what yours are doing.", UiTheme.MUTED))
	var built: Dictionary = {}
	for s_v: Variant in world.services.service_buildings.values():
		built[str((s_v as Dictionary)["def_id"])] = int(built.get(str((s_v as Dictionary)["def_id"]), 0)) + 1
	add_child(UiTheme.label("Built", UiTheme.FONT_SECTION, UiTheme.ACCENT.lightened(0.3)))
	var any_built: bool = false
	var later: Array[String] = []
	for id_v: Variant in world.services.defs.keys():
		var id: String = str(id_v)
		var def: Dictionary = world.services.get_def(id)
		var lines: Array[String] = effect_lines(def)
		if lines.is_empty() or (str(def.get("category", "")) != "landmark" and float(def.get("attraction", 0.0)) <= 0.0):
			continue
		if built.has(id):
			any_built = true
			_add_building(str(def.get("name", id)), int(built[id]), lines)
		else:
			later.append(id)
	if not any_built:
		add_child(_wrapped("Nothing special yet. Open the Special or Rewards menu to see what you can build.", UiTheme.MUTED))
	add_child(HSeparator.new())
	add_child(UiTheme.label("Not built yet", UiTheme.FONT_SECTION, UiTheme.ACCENT.lightened(0.3)))
	for id: String in later:
		var def: Dictionary = world.services.get_def(id)
		_add_building(str(def.get("name", id)), 0, effect_lines(def))


func _add_building(title: String, count: int, lines: Array[String]) -> void:
	var head: String = title if count <= 1 else "%s x%d" % [title, count]
	add_child(UiTheme.label(head, UiTheme.FONT_EMPHASIS, UiTheme.TEXT if count > 0 else UiTheme.MUTED))
	for l: String in lines:
		add_child(_wrapped("  " + l, UiTheme.MUTED))


static func _wrapped(text: String, color: Color) -> Label:
	var l: Label = UiTheme.label(text, UiTheme.FONT_SMALL, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(470, 0)
	return l
