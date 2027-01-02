class_name UndoHistory
extends RefCounted
## Undo and redo for building: roads, zones (with their streets) and services or utilities, and bulldozing.
## Before a command runs it notes what is there; after it succeeds it keeps what changed and what it cost.
## Undoing takes away exactly what that command added and gives back what it cost. Redo runs the same command again.
## Taxes, policies, loans and the like are not part of it: they cannot be undone.

signal changed()

const MAX_STEPS: int = 50
const TYPES: Array = [CommandBus.CommandType.PLACE_ROAD, CommandBus.CommandType.ZONE_AREA, CommandBus.CommandType.PLACE_SERVICE,
	CommandBus.CommandType.PLACE_ROUNDABOUT, CommandBus.CommandType.PLACE_RAMP, CommandBus.CommandType.PLACE_INTERCHANGE, CommandBus.CommandType.SET_LANES,
	CommandBus.CommandType.WIDEN_ROADS, CommandBus.CommandType.RESHAPE, CommandBus.CommandType.FLYOVER, CommandBus.CommandType.PATH, CommandBus.CommandType.FOOTBRIDGE,
	CommandBus.CommandType.SANCTUARY,
	CommandBus.CommandType.WATERFRONT,
	CommandBus.CommandType.PLANT_TREES, CommandBus.CommandType.FURNISH, CommandBus.CommandType.BRIDGE_STYLE,
	CommandBus.CommandType.SET_JUNCTION, CommandBus.CommandType.FLIP_ONE_WAY, CommandBus.CommandType.TRUCK_BAN,
	CommandBus.CommandType.BUS_LANE, CommandBus.CommandType.TOLL, CommandBus.CommandType.SIDEWALK,
	CommandBus.CommandType.TRANSIT,
	CommandBus.CommandType.BULLDOZE]
## Transit commands that change lines or stops (a ticket price or transfer discount is a setting and is not undone).
const TRANSIT_OPS: Array[String] = ["build_line", "set_line", "edit_stops", "remove_line", "bus_stop"]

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
	if int(cmd["type"]) == CommandBus.CommandType.TRANSIT:
		if TRANSIT_OPS.has(str((cmd.get("payload", {}) as Dictionary).get("op", ""))):
			_before["transit"] = SaveLoad._dump_object(_world.transit)
		else:
			_before = {}
	if int(cmd["type"]) == CommandBus.CommandType.SANCTUARY:
		_before["sanctuary"] = _world.sanctuary_layer.to_bytes().duplicate()
	if int(cmd["type"]) == CommandBus.CommandType.WATERFRONT:
		_before["waterfront"] = _world.waterfront.layer.raw_bytes().duplicate()
		_before["waterfront_upkeep"] = _world.waterfront.upkeep_per_month
	if int(cmd["type"]) == CommandBus.CommandType.PLANT_TREES:
		_before["forest"] = _world.wide.forest.raw_bytes().duplicate()
	if int(cmd["type"]) == CommandBus.CommandType.ZONE_AREA:
		_before["occupied"] = _world.tile_to_building.duplicate()
	if int(cmd["type"]) == CommandBus.CommandType.PLACE_SERVICE:
		var payload: Dictionary = cmd.get("payload", {})
		if str(payload.get("service_id", "")) in ["power_line", "water_pipe"]:
			_before["conduits"] = _conduit_snapshot(Rect2i(payload.get("tile", Vector2i(-1, -1)), Vector2i.ONE))
	if int(cmd["type"]) == CommandBus.CommandType.BULLDOZE:
		var rect: Rect2i = cmd.get("payload", {}).get("rect", Rect2i()) as Rect2i
		_before["conduits"] = _conduit_snapshot(rect)
		_before["services"] = _world.services.service_buildings.duplicate(true)
		_before["utilities"] = _world.utilities.utility_buildings.duplicate(true)
		_before["buildings"] = _buildings_in_rect(rect)
		var hospitals: Dictionary = {}
		for sid: Variant in _world.hospital_growth.hospitals:
			hospitals[sid] = (_world.hospital_growth.hospitals[sid] as HospitalGrowth).to_dict()
		_before["hospitals"] = hospitals


## Conduits live in their own grids, not in utility_buildings.
func _conduit_snapshot(rect: Rect2i) -> Dictionary:
	var result: Dictionary = {}
	var clipped: Rect2i = rect.intersection(Rect2i(0, 0, _world.width, _world.height))
	for y: int in range(clipped.position.y, clipped.end.y):
		for x: int in range(clipped.position.x, clipped.end.x):
			result[Vector2i(x, y)] = [int(_world.utilities.power_lines.get_value(x, y)), int(_world.utilities.water_pipes.get_value(x, y))]
	return result


func _conduit_changes(before: Dictionary) -> Dictionary:
	var changes: Dictionary = {}
	for tile: Vector2i in before:
		var old: Array = before[tile]
		if old[0] != int(_world.utilities.power_lines.get_value(tile.x, tile.y)) or old[1] != int(_world.utilities.water_pipes.get_value(tile.x, tile.y)):
			changes[tile] = old
	return changes


func _on_dispatched(cmd: Dictionary) -> void:
	if _before.is_empty() or not TYPES.has(int(cmd["type"])):
		return
	var b: Dictionary = _before
	_before = {}
	if int(cmd["type"]) == CommandBus.CommandType.TRANSIT:
		_record_transit(cmd, b)
		return
	if int(cmd["type"]) == CommandBus.CommandType.BULLDOZE:
		_record_bulldoze(cmd, b)
		return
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
	entry["conduits"] = _conduit_changes(b.get("conduits", {}))
	if (entry["conduits"] as Dictionary).is_empty() and zone_changes.is_empty() and road_changes.is_empty() and new_srv.is_empty() and not b.has("sanctuary") and not b.has("waterfront") and forest_changes.is_empty():
		return
	if b.has("sanctuary"):
		entry["sanctuary"] = b["sanctuary"]
	if b.has("waterfront"):
		entry["waterfront"] = b["waterfront"]
		entry["waterfront_upkeep"] = b["waterfront_upkeep"]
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


## A transit command keeps the whole transit network as it was, because lines, stops and tracks all change together.
func _record_transit(cmd: Dictionary, b: Dictionary) -> void:
	var cost: int = int(b["funds"]) - _world.funds
	var now: Dictionary = SaveLoad._dump_object(_world.transit)
	var old: Dictionary = b["transit"] as Dictionary
	if cost == 0 and str(now.get("lines")) == str(old.get("lines")) and str(now.get("pending_stops")) == str(old.get("pending_stops")):
		return
	var op: String = str((cmd.get("payload", {}) as Dictionary).get("op", ""))
	var entry: Dictionary = {"cmd": cmd, "cost": cost, "label": "bus stop" if op == "bus_stop" else "transit line change",
		"materials": {}, "zones": {}, "roads": {}, "centers": [], "buildings": [], "land": {}, "transit": old}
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
		CommandBus.CommandType.BRIDGE_STYLE:
			return "bridge type"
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
		CommandBus.CommandType.FURNISH:
			return "street benches and flowers"
		CommandBus.CommandType.SANCTUARY:
			return "sanctuary change"
		CommandBus.CommandType.WATERFRONT:
			return "waterfront"
		CommandBus.CommandType.PLANT_TREES:
			return "planted trees"
		CommandBus.CommandType.SET_JUNCTION:
			return "junction control"
		CommandBus.CommandType.FLIP_ONE_WAY:
			return "one-way change"
		CommandBus.CommandType.TRUCK_BAN:
			return "truck ban"
		CommandBus.CommandType.BUS_LANE:
			return "bus lane"
		CommandBus.CommandType.TOLL:
			return "toll"
		CommandBus.CommandType.SIDEWALK:
			return "footpath"
		CommandBus.CommandType.ZONE_AREA:
			return "zone"
		CommandBus.CommandType.BULLDOZE:
			return "bulldoze"
	return "building"


## Records what a bulldoze took away, so Ctrl+Z can put it all back: roads, zones, services, utilities and grown buildings, plus the money.
func _record_bulldoze(cmd: Dictionary, b: Dictionary) -> void:
	var entry: Dictionary = {"cmd": cmd, "cost": int(b["funds"]) - _world.funds, "label": "bulldoze"}
	# Goods taken from the city's own stock as building materials come back with the money.
	var used: Dictionary = {}
	var stock_before: Dictionary = b.get("stock", {}) as Dictionary
	for k_v: Variant in stock_before.keys():
		var gone: int = int(stock_before[k_v]) - int(_world.deposits.stock.get(k_v, 0))
		if gone > 0:
			used[k_v] = gone
	entry["materials"] = used
	# Every zone tile that changed: tile index -> old zone type, to repaint on undo.
	var zones_now: PackedByteArray = _world.zone_layer.raw_bytes()
	var zones_before: PackedByteArray = b.get("zones", PackedByteArray()) as PackedByteArray
	var zone_changes: Dictionary = {}
	if zones_now != zones_before:
		for i: int in range(mini(zones_now.size(), zones_before.size())):
			if zones_now[i] != zones_before[i]:
				zone_changes[i] = int(zones_before[i])
	# Every road tile that differs: the type it had ("" for none) and its height, direction, junction control and so on.
	var road_changes: Dictionary = {}
	var old_roads: Dictionary = b.get("roads", {}) as Dictionary
	var old_extras: RoadExtras = b.get("extras", null)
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
	# Services that stood in the rect and are now gone: keep their full data to put them back.
	var srv_before: Dictionary = b.get("services", {}) as Dictionary
	var srv_removed: Array = []
	for sid_v: Variant in srv_before.keys():
		if not _world.services.service_buildings.has(int(sid_v)):
			srv_removed.append(srv_before[sid_v])
	entry["services_removed"] = srv_removed
	var hospitals: Dictionary = {}
	var old_hospitals: Dictionary = b.get("hospitals", {}) as Dictionary
	for site: Dictionary in srv_removed:
		var sid: int = int(site["id"])
		if old_hospitals.has(sid):
			hospitals[sid] = old_hospitals[sid]
	entry["hospitals_removed"] = hospitals
	# Utilities that stood in the rect and are now gone.
	var util_before: Dictionary = b.get("utilities", {}) as Dictionary
	var util_removed: Array = []
	for uid_v: Variant in util_before.keys():
		if not _world.utilities.utility_buildings.has(int(uid_v)):
			util_removed.append(util_before[uid_v])
	entry["utilities_removed"] = util_removed
	# Grown buildings that stood in the rect and are now gone.
	var bld_before: Dictionary = b.get("buildings", {}) as Dictionary
	var bld_removed: Array = []
	for bid_v: Variant in bld_before.keys():
		if not _world.buildings.has(int(bid_v)):
			bld_removed.append(bld_before[bid_v])
	entry["buildings_removed"] = bld_removed
	entry["land"] = _world.last_land_change
	entry["conduits"] = _conduit_changes(b.get("conduits", {}))
	if (entry["conduits"] as Dictionary).is_empty() and zone_changes.is_empty() and road_changes.is_empty() and srv_removed.is_empty() and util_removed.is_empty() and bld_removed.is_empty():
		return
	entry["zones"] = zone_changes
	entry["roads"] = road_changes
	entry["centers"] = old_extras.centers
	entry["buildings"] = []
	entry["land"] = _world.last_land_change
	_undo.append(entry)
	while _undo.size() > MAX_STEPS:
		_undo.pop_front()
	if not _replaying:
		_redo.clear()
	changed.emit()


## Every building whose tile falls inside `rect`, with its full data and the lot it stands on.
func _buildings_in_rect(rect: Rect2i) -> Dictionary:
	var out: Dictionary = {}
	var clipped: Rect2i = rect.intersection(Rect2i(0, 0, _world.width, _world.height))
	if not clipped.has_area():
		return out
	var lots: Dictionary = _world.lot_subdivider.lots
	var tile_to_lot: PackedInt32Array = _world.lot_subdivider.tile_to_lot
	var w: int = _world.width
	var bid: int
	var lid: int
	var origin: Vector2i
	var size: Vector2i
	for y: int in range(clipped.position.y, clipped.end.y):
		for x: int in range(clipped.position.x, clipped.end.x):
			bid = int(_world.tile_to_building[y * w + x])
			if bid < 0 or out.has(bid):
				continue
			var bdata: Dictionary = _world.buildings[bid].duplicate(true)
			lid = int(bdata.get("lot_id", -1))
			if lots.has(lid):
				bdata["_lot"] = lots[lid].duplicate(true)
			var lot_tiles: Dictionary = {}
			origin = bdata.get("origin", Vector2i(-1, -1)) as Vector2i
			size = bdata.get("size", Vector2i(1, 1)) as Vector2i
			for yy: int in range(origin.y, origin.y + size.y):
				for xx: int in range(origin.x, origin.x + size.x):
					if xx >= 0 and xx < w and yy >= 0 and yy < _world.height:
						lot_tiles["%d,%d" % [xx, yy]] = int(tile_to_lot[yy * w + xx])
			bdata["_lot_tiles"] = lot_tiles
			out[bid] = bdata
	return out


## Puts back buildings that a bulldoze removed, on their lots and tiles.
func _restore_buildings(removed: Array) -> void:
	var lots: Dictionary = _world.lot_subdivider.lots
	var tile_to_lot: PackedInt32Array = _world.lot_subdivider.tile_to_lot
	var w: int = _world.width
	var h: int = _world.height
	for data_v: Variant in removed:
		var data: Dictionary = data_v as Dictionary
		var bid: int = int(data.get("id", -1))
		if bid < 0:
			continue
		var restored: Dictionary = data.duplicate(true)
		restored.erase("_lot")
		restored.erase("_lot_tiles")
		_world.buildings[bid] = restored
		var lid: int = int(data.get("lot_id", -1))
		if lid >= 0:
			if data.has("_lot"):
				lots[lid] = data["_lot"]
			if lots.has(lid):
				var lot: Dictionary = lots[lid] as Dictionary
				lot["building_id"] = bid
		var origin: Vector2i = data.get("origin", Vector2i(-1, -1)) as Vector2i
		var size: Vector2i = data.get("size", Vector2i(1, 1)) as Vector2i
		for y: int in range(origin.y, origin.y + size.y):
			for x: int in range(origin.x, origin.x + size.x):
				if x >= 0 and x < w and y >= 0 and y < h:
					var idx: int = y * w + x
					_world.tile_to_building[idx] = bid
					if lid >= 0:
						tile_to_lot[idx] = lid
					var lot_tiles: Dictionary = data.get("_lot_tiles", {}) as Dictionary
					var key: String = "%d,%d" % [x, y]
					if lot_tiles.has(key):
						tile_to_lot[idx] = int(lot_tiles[key])
		if int(data.get("zone_cat", Zones.Category.RESIDENTIAL)) == Zones.Category.RESIDENTIAL:
			_world.aging.register_building(bid, int(data.get("residents", 0)))
		_world.building_added.emit(bid)


## Puts back services that a bulldoze removed, on their tiles.
func _restore_services(removed: Array, hospitals: Dictionary = {}) -> void:
	var w: int = _world.width
	var h: int = _world.height
	for s_v: Variant in removed:
		var s: Dictionary = s_v as Dictionary
		var sid: int = int(s.get("id", -1))
		if sid < 0:
			continue
		_world.services.service_buildings[sid] = s
		var origin: Vector2i = s.get("origin", Vector2i(-1, -1)) as Vector2i
		var size: Vector2i = s.get("size", Vector2i(1, 1)) as Vector2i
		for y: int in range(origin.y, origin.y + size.y):
			for x: int in range(origin.x, origin.x + size.x):
				if x >= 0 and x < w and y >= 0 and y < h:
					_world.services.tile_to_service[y * w + x] = sid
	for sid: Variant in hospitals:
		_world.hospital_growth.hospitals[sid] = HospitalGrowth.from_dict(hospitals[sid] as Dictionary)
	if not removed.is_empty():
		_world.hospital_growth.restore_from_services(_world.services, _world)
	_world.services.dirty = true
	_world.services.recompute(_world)
	_world.services_changed.emit()


## Puts back utilities that a bulldoze removed, on their tiles.
func _restore_utilities(removed: Array) -> void:
	var w: int = _world.width
	var h: int = _world.height
	for u_v: Variant in removed:
		var u: Dictionary = u_v as Dictionary
		var uid: int = int(u.get("id", -1))
		if uid < 0:
			continue
		_world.utilities.utility_buildings[uid] = u
		var kind: String = str(u.get("kind", ""))
		var origin: Vector2i = u.get("origin", Vector2i(-1, -1)) as Vector2i
		var size: Vector2i = u.get("size", Vector2i(1, 1)) as Vector2i
		for y: int in range(origin.y, origin.y + size.y):
			for x: int in range(origin.x, origin.x + size.x):
				if x >= 0 and x < w and y >= 0 and y < h:
					_world.utilities.tile_to_utility[y * w + x] = uid
		if kind == "power_line":
			_world.utilities.power_lines.set_value(origin.x, origin.y, 1.0)
		elif kind == "water_pipe":
			_world.utilities.water_pipes.set_value(origin.x, origin.y, 1.0)
	_world.utilities.dirty = true
	_world.utilities.recompute(_world)
	_world.utilities_changed.emit()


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
	var type: int = int(entry["cmd"]["type"])
	if type == CommandBus.CommandType.BULLDOZE:
		# Bulldoze took things away: roads first so the lots still touch the street,
		# then zones, then the buildings, services and utilities that stood on them,
		# then the money.
		var zones: Dictionary = entry.get("zones", {}) as Dictionary
		_restore_roads(entry.get("roads", {}) as Dictionary, entry.get("centers", []) as Array)
		_restore_zones(zones)
		_restore_buildings(entry.get("buildings_removed", []) as Array)
		_world.demand_model.recompute(_world.buildings, _world.tuning)
		_restore_services(entry.get("services_removed", []) as Array, entry.get("hospitals_removed", {}) as Dictionary)
		_restore_utilities(entry.get("utilities_removed", []) as Array)
	else:
		for origin_v: Variant in (entry["buildings"] as Array):
			_world._handle_bulldoze({"rect": Rect2i(origin_v as Vector2i, Vector2i(1, 1))})
		_restore_roads(entry["roads"] as Dictionary, entry["centers"] as Array)
	var land: Dictionary = entry.get("land", {}) as Dictionary
	if not land.is_empty():
		Earthworks.apply(_world, land)
		TerrainTools.commit_change(_world, land)
	if type != CommandBus.CommandType.BULLDOZE:
		var zones: Dictionary = entry["zones"] as Dictionary
		_restore_zones(zones)
	var conduits: Dictionary = entry.get("conduits", {})
	if not conduits.is_empty():
		for tile: Vector2i in conduits:
			var old: Array = conduits[tile]
			_world.utilities.power_lines.set_value(tile.x, tile.y, float(old[0]))
			_world.utilities.water_pipes.set_value(tile.x, tile.y, float(old[1]))
		_world.utilities.recompute(_world)
		_world.utilities_changed.emit()
	if entry.has("transit"):
		SaveLoad._restore_object(_world.transit, entry["transit"] as Dictionary)
		_world.transit._access_cache.clear()
		_world.transit.mark_stops(_world)
		_world.traffic.dirty = true
	if entry.has("sanctuary"):
		_world.sanctuary_layer.from_bytes(entry["sanctuary"])
	if entry.has("waterfront"):
		_world.waterfront.layer.from_bytes(entry["waterfront"] as PackedByteArray)
		_world.waterfront.upkeep_per_month = int(entry["waterfront_upkeep"])
		_world.services_changed.emit()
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
