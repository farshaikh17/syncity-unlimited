class_name UndoHistory
extends RefCounted
## Undo and redo for building: roads, zones (with their streets) and services or utilities.
## Before a command runs it notes what is there; after it succeeds it keeps what changed and what it cost.
## Undoing takes away exactly what that command added and gives back what it cost. Redo runs the same command again.
## Taxes, policies, loans, bulldozing and the like are not part of it: bulldozing in particular cannot bring buildings back.

signal changed()

const MAX_STEPS: int = 50
const TYPES: Array = [CommandBus.CommandType.PLACE_ROAD, CommandBus.CommandType.ZONE_AREA, CommandBus.CommandType.PLACE_SERVICE,
	CommandBus.CommandType.PLACE_ROUNDABOUT, CommandBus.CommandType.PLACE_RAMP, CommandBus.CommandType.PLACE_INTERCHANGE, CommandBus.CommandType.SET_LANES,
	CommandBus.CommandType.WIDEN_ROADS, CommandBus.CommandType.RESHAPE, CommandBus.CommandType.FLYOVER, CommandBus.CommandType.PATH, CommandBus.CommandType.FOOTBRIDGE,
	CommandBus.CommandType.SANCTUARY,
	CommandBus.CommandType.WATERFRONT,
	CommandBus.CommandType.PLANT_TREES,
	CommandBus.CommandType.PARK]

var _world: SimWorld
var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []
var _before: Dictionary = {}
var _replaying: bool = false
var last_message: String = ""


func _init(p_world: SimWorld) -> void:
	_world = p_world
	_world.command_bus.command_about_to_run.connect(_on_about_to_run)
	_world.command_bus.command_dispatched.connect(_on_dispatched)


func can_undo() -> bool:
	return not _undo.is_empty()


func can_redo() -> bool:
	return not _redo.is_empty()


func undo_count() -> int:
	return _undo.size()


func redo_count() -> int:
	return _redo.size()


func clear() -> void:
	_undo.clear()
	_redo.clear()
	changed.emit()


func _snapshot() -> Dictionary:
	return {
		"funds": _world.funds,
		"zones": _world.zone_layer.raw_bytes().duplicate(),
		"roads": _world.road_graph.road_tiles.duplicate(),
		"extras": _world.road_graph.extras.copy(),
		"services": _world.services.service_buildings.keys(),
		"utilities": _world.utilities.utility_buildings.keys(),
		"stock": _world.deposits.stock.duplicate(),
	}


func _on_about_to_run(cmd: Dictionary) -> void:
	_before = _snapshot() if TYPES.has(int(cmd["type"])) else {}
	if int(cmd["type"]) == CommandBus.CommandType.SANCTUARY:
		_before["sanctuary"] = _world.sanctuary_layer.to_bytes().duplicate()
	if int(cmd["type"]) == CommandBus.CommandType.WATERFRONT:
		_before["waterfront"] = _world.waterfront.layer.raw_bytes().duplicate()
	if int(cmd["type"]) == CommandBus.CommandType.PLANT_TREES:
		_before["forest"] = _world.wide.forest.raw_bytes().duplicate()
	if int(cmd["type"]) == CommandBus.CommandType.ZONE_AREA:
		_before["occupied"] = _world.tile_to_building.duplicate()
	if int(cmd["type"]) == CommandBus.CommandType.PARK:
		if str((cmd["payload"] as Dictionary).get("op", "place")) != "place":
			var sid: int = int((cmd["payload"] as Dictionary).get("sid", -1))
			_before["park_sid"] = sid
			_before["park_area"] = (_world.services.service_buildings.get(sid, {}) as Dictionary).get("park_area", {}).duplicate(true)


func _on_dispatched(cmd: Dictionary) -> void:
	if _before.is_empty() or not TYPES.has(int(cmd["type"])):
		return
	var b: Dictionary = _before
	_before = {}
	var entry: Dictionary = {"cmd": cmd, "cost": int(b["funds"]) - _world.funds, "label": _label(cmd)}
	# Goods taken from the city's own stock as building materials come back with the money.
	var used: Dictionary = {}
	var stock_before: Dictionary = b["stock"] as Dictionary
	for k_v: Variant in stock_before.keys():
		var gone: int = int(stock_before[k_v]) - int(_world.deposits.stock.get(k_v, 0))
		if gone > 0:
			used[k_v] = gone
	entry["materials"] = used
	var zones_now: PackedByteArray = _world.zone_layer.raw_bytes()
	var zones_before: PackedByteArray = b["zones"] as PackedByteArray
	var zone_changes: Dictionary = {} # tile index -> old zone type
	if zones_now != zones_before:
		for i: int in range(mini(zones_now.size(), zones_before.size())):
			if zones_now[i] != zones_before[i]:
				zone_changes[i] = int(zones_before[i])
	# Every road tile that differs: the type it had ("" for none) and its height, direction, junction control and so on.
	var road_changes: Dictionary = {} # tile -> [old type, old extras]
	var old_roads: Dictionary = b["roads"] as Dictionary
	var old_extras: RoadExtras = b["extras"] as RoadExtras
	var roads_now: Dictionary = _world.road_graph.road_tiles
	var extras_now: RoadExtras = _world.road_graph.extras
	var differ: Dictionary = {}
	if roads_now != old_roads:
		for t_v: Variant in roads_now:
			if roads_now[t_v] != old_roads.get(t_v):
				differ[t_v] = true
		for t_v: Variant in old_roads:
			if not roads_now.has(t_v):
				differ[t_v] = true
	extras_now.add_changes(old_extras, differ)
	for t_v: Variant in differ:
		road_changes[t_v] = [str(old_roads.get(t_v, "")), old_extras.tile_state(t_v as Vector2i)]
	var new_srv: Array = []
	for sid_v: Variant in _world.services.service_buildings.keys():
		if not (b["services"] as Array).has(sid_v):
			new_srv.append((_world.services.service_buildings[sid_v] as Dictionary)["origin"])
	for uid_v: Variant in _world.utilities.utility_buildings.keys():
		if not (b["utilities"] as Array).has(uid_v):
			new_srv.append((_world.utilities.utility_buildings[uid_v] as Dictionary)["origin"])
	var forest_changes: Dictionary = {}
	var forest_rect: Rect2i = Rect2i()
	if b.has("forest"):
		var f_before: PackedByteArray = b["forest"] as PackedByteArray
		var f_now: PackedByteArray = _world.wide.forest.raw_bytes()
		var lo: Vector2i = Vector2i(_world.width, _world.height)
		var hi: Vector2i = Vector2i(-1, -1)
		for i: int in range(mini(f_before.size(), f_now.size())):
			if f_before[i] != f_now[i]:
				forest_changes[i] = int(f_before[i])
				var tx: int = i % _world.width
				var ty: int = i / _world.width
				lo = Vector2i(mini(lo.x, tx), mini(lo.y, ty))
				hi = Vector2i(maxi(hi.x, tx), maxi(hi.y, ty))
		if hi.x >= lo.x:
			forest_rect = Rect2i(lo, hi - lo + Vector2i.ONE)
	if zone_changes.is_empty() and road_changes.is_empty() and new_srv.is_empty() and not b.has("sanctuary") and not b.has("waterfront") and forest_changes.is_empty() and not b.has("park_area"):
		return
	if b.has("park_area"):
		entry["park_area"] = b["park_area"]
		entry["park_sid"] = b["park_sid"]
	if b.has("sanctuary"):
		entry["sanctuary"] = b["sanctuary"]
	if b.has("waterfront"):
		entry["waterfront"] = b["waterfront"]
	if not forest_changes.is_empty():
		entry["forest"] = forest_changes
		entry["forest_rect"] = forest_rect
	if b.has("occupied"):
		var occupied: PackedInt32Array = b["occupied"]
		var old_ids: Dictionary[int, int] = {}
		for index: int in zone_changes:
			if occupied[index] >= 0:
				old_ids[index] = occupied[index]
		entry["occupied"] = old_ids
	entry["zones"] = zone_changes
	entry["roads"] = road_changes
	entry["centers"] = old_extras.centers
	entry["buildings"] = new_srv
	entry["land"] = _world.last_land_change
	_undo.append(entry)
	while _undo.size() > MAX_STEPS:
		_undo.pop_front()
	if not _replaying:
		_redo.clear()
	changed.emit()


static func _label(cmd: Dictionary) -> String:
	match int(cmd["type"]):
		CommandBus.CommandType.PLACE_ROAD:
			return "road"
		CommandBus.CommandType.PLACE_ROUNDABOUT:
			return "roundabout"
		CommandBus.CommandType.PLACE_RAMP:
			return "ramp"
		CommandBus.CommandType.PLACE_INTERCHANGE:
			return "interchange"
		CommandBus.CommandType.SET_LANES:
			return "lane change"
		CommandBus.CommandType.WIDEN_ROADS:
			return "wider roads"
		CommandBus.CommandType.RESHAPE:
			return "reshaped road"
		CommandBus.CommandType.FLYOVER:
			return "flyover"
		CommandBus.CommandType.PATH:
			return "path"
		CommandBus.CommandType.FOOTBRIDGE:
			return "footbridge"
		CommandBus.CommandType.SIDEWALK:
			return "footpath"
		CommandBus.CommandType.SANCTUARY:
			return "sanctuary change"
		CommandBus.CommandType.WATERFRONT:
			return "waterfront"
		CommandBus.CommandType.PLANT_TREES:
			return "planted trees"
		CommandBus.CommandType.PARK:
			return "park"
		CommandBus.CommandType.ZONE_AREA:
			return "zone"
	return "building"


## Takes the last build away and gives its cost back. Returns what happened, in a sentence.
func undo() -> String:
	if _undo.is_empty():
		return "Nothing to undo"
	var entry: Dictionary = _undo[_undo.size() - 1]
	var problem: String = _blocked(entry)
	if problem != "":
		last_message = problem
		return problem
	_undo.pop_back()
	_world.finish_day()
	for origin_v: Variant in (entry["buildings"] as Array):
		_world._handle_bulldoze({"rect": Rect2i(origin_v as Vector2i, Vector2i(1, 1))})
	_restore_roads(entry["roads"] as Dictionary, entry["centers"] as Array)
	var land: Dictionary = entry.get("land", {}) as Dictionary
	if not land.is_empty():
		Earthworks.apply(_world, land)
		TerrainTools.commit_change(_world, land)
	var zones: Dictionary = entry["zones"] as Dictionary
	_restore_zones(zones)
	if entry.has("park_area") and entry.has("park_sid"):
		var sid: int = int(entry["park_sid"])
		if _world.services.service_buildings.has(sid):
			var s: Dictionary = _world.services.service_buildings[sid] as Dictionary
			s["park_area"] = (entry["park_area"] as Dictionary).duplicate(true)
			var p_area: ParkArea = ParkArea.from_dict(s["park_area"] as Dictionary)
			if p_area != null:
				var p_prof: Dictionary = ParkRecreation.profile(p_area, ParkRecreation.config())
				s["radius_tiles"] = int(p_prof.get("reach", s.get("radius_tiles", 6)))
				var cap: Dictionary = p_prof.get("capacity", {}) as Dictionary
				s["child_play_places"] = float(cap.get("children", 0.0))
				s["adult_leisure_places"] = float(cap.get("adults", 0.0))
				s["quiet_park_places"] = float(cap.get("elderly", 0.0))
			_world.services.dirty = true
	if entry.has("sanctuary"):
		_world.sanctuary_layer.from_bytes(entry["sanctuary"])
	if entry.has("waterfront"):
		_world.waterfront.layer.from_bytes(entry["waterfront"] as PackedByteArray)
	if entry.has("forest"):
		var fc: Dictionary = entry["forest"] as Dictionary
		for idx_v: Variant in fc.keys():
			var idx: int = int(idx_v)
			_world.wide.set_tree_kind(Vector2i(idx % _world.width, idx / _world.width), int(fc[idx_v]))
		_world.wide.forest_changed.emit(entry.get("forest_rect", Rect2i(0, 0, _world.width, _world.height)) as Rect2i)
	_world.funds += int(entry["cost"])
	var used_back: Dictionary = entry.get("materials", {}) as Dictionary
	for k_v: Variant in used_back.keys():
		_world.deposits.stock[k_v] = mini(ResourceSystem.STORE_CAP, int(_world.deposits.stock.get(k_v, 0)) + int(used_back[k_v]))
	_redo.append(entry)
	last_message = "Undid the %s." % entry["label"] + (" $%d back." % int(entry["cost"]) if int(entry["cost"]) != 0 else "")
	changed.emit()
	return last_message


## Runs the last undone command again.
func redo() -> String:
	if _redo.is_empty():
		return "Nothing to redo"
	var entry: Dictionary = _redo.pop_back()
	var cmd: Dictionary = entry["cmd"] as Dictionary
	_replaying = true
	var ok: bool = _world.command_bus.dispatch(int(cmd["type"]), cmd["payload"] as Dictionary)
	_replaying = false
	if not ok:
		_redo.append(entry)
		last_message = "Could not do it again here any more"
		changed.emit()
		return last_message
	last_message = "Did the %s again" % entry["label"]
	changed.emit()
	return last_message


## Something stops an undo when a building has grown on land the command zoned, or a road it laid is now in use by other things.
func _blocked(entry: Dictionary) -> String:
	for idx_v: Variant in (entry["zones"] as Dictionary).keys():
		var bid: int = _world.tile_to_building[int(idx_v)]
		if bid >= 0 and bid != int(entry.get("occupied", {}).get(idx_v, -1)):
			return "Buildings have grown on this zone. Bulldoze them first."
	return ""


## Puts back exactly the road tiles that were there before, with their height, direction and junction control.
func _restore_roads(changes: Dictionary, centers: Array) -> void:
	if changes.is_empty():
		return
	var rg: RoadGraph = _world.road_graph
	for t_v: Variant in changes.keys():
		var t: Vector2i = t_v as Vector2i
		if str((changes[t] as Array)[0]).is_empty() and rg.has_road(t):
			_world._handle_bulldoze({"rect": Rect2i(t, Vector2i(1, 1))})
	var put_back: Array[Vector2i] = []
	for t_v: Variant in changes.keys():
		var t: Vector2i = t_v as Vector2i
		var old: Array = changes[t] as Array
		rg.set_tile(t, str(old[0]), old[1] as Array)
		put_back.append(t)
	rg.extras.centers = centers.duplicate(true)
	rg.rebuild_graph()
	RoadBuilder.refresh_after(put_back, _world)


func _restore_zones(zones: Dictionary) -> void:
	if zones.is_empty():
		return
	var width: int = _world.width
	var by_row: Dictionary = {} # y -> Array of [x, old]
	var bounds: Rect2i = Rect2i(-1, -1, 0, 0)
	for idx_v: Variant in zones.keys():
		var idx: int = int(idx_v)
		var x: int = idx % width
		var y: int = idx / width
		if not by_row.has(y):
			by_row[y] = []
		(by_row[y] as Array).append([x, int(zones[idx_v])])
		bounds = Rect2i(x, y, 1, 1) if bounds.position.x < 0 else bounds.expand(Vector2i(x, y)).expand(Vector2i(x + 1, y + 1))
	for y_v: Variant in by_row.keys():
		var cells: Array = by_row[y_v] as Array
		cells.sort_custom(func(a: Array, c: Array) -> bool: return int(a[0]) < int(c[0]))
		var i: int = 0
		while i < cells.size():
			var j: int = i
			while j + 1 < cells.size() and int((cells[j + 1] as Array)[0]) == int((cells[j] as Array)[0]) + 1 and int((cells[j + 1] as Array)[1]) == int((cells[i] as Array)[1]):
				j += 1
			var run: Rect2i = Rect2i(int((cells[i] as Array)[0]), int(y_v), j - i + 1, 1)
			_world._paint_zone_rect(run, int((cells[i] as Array)[1]))
			i = j + 1
	_world._refresh_lots_in_rect(bounds, true)
	_world.utilities.recompute(_world)
	_world.zones_changed.emit(bounds)
	_world.utilities_changed.emit()
