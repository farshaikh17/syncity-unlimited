class_name CommandBus
extends RefCounted
## Central dispatcher for player commands so mutations are deterministic, recorded, and testable.

enum CommandType { PLACE_ROAD, ZONE_AREA, BULLDOZE, PLACE_SERVICE, SET_TAX, SET_POLICY, SET_FUNDING, TAKE_LOAN, SET_DEAL, PLACE_ROUNDABOUT, PLACE_RAMP, TRANSIT, EXTEND, PROMOTE, SET_JUNCTION, FLIP_ONE_WAY, PLACE_INTERCHANGE, TRUCK_BAN, BUS_LANE, SET_LANES, WIDEN_ROADS, HOMES, PROJECT, LEND, MISSION, EVENT, RESHAPE, TOLL, FLYOVER, PATH, FOOTBRIDGE, SIDEWALK, SANCTUARY, RESEARCH, FIRE_ADVISOR, HIRE_ADVISOR, WATERFRONT, PLANT_TREES, PARK, UPGRADE_SERVICE, DISASTER }

signal command_dispatched(command: Dictionary)
## Just before the handler runs, so a listener can note what is there (the undo history does).
signal command_about_to_run(command: Dictionary)

## Called before each command, so the city can finish the day it is in the middle of.
var before_dispatch: Callable
## While planning: takes a command before it reaches the city. null from it lets the command through.
var interceptor: Callable

var _handlers: Dictionary = {}
var _history: Array[Dictionary] = []


func register_handler(command_type: CommandType, handler: Callable) -> void:
	_handlers[command_type] = handler


func dispatch(command_type: CommandType, payload: Dictionary = {}) -> bool:
	if not _handlers.has(command_type):
		push_warning("CommandBus: no handler registered for command type %d" % command_type)
		return false
	if interceptor.is_valid():
		var taken: Variant = interceptor.call(command_type, payload)
		if taken != null:
			return bool(taken)
	var cmd: Dictionary = {
		"type": command_type,
		"payload": payload.duplicate(true),
	}
	if before_dispatch.is_valid():
		before_dispatch.call()
	command_about_to_run.emit(cmd)
	var handler: Callable = _handlers[command_type] as Callable
	if not bool(handler.call(cmd["payload"])):
		return false
	_history.append(cmd)
	command_dispatched.emit(cmd)
	return true


func place_road(start: Vector2i, end: Vector2i, road_type: String = "street") -> bool:
	return dispatch(CommandType.PLACE_ROAD, {"start": start, "end": end, "road_type": road_type})


## With `streets`, a large new zone gets its own small streets, which cost what streets always cost.
## `turned` makes those streets run the other way.
func zone_area(rect: Rect2i, zone_type: int, streets: bool = false, turned: bool = false) -> bool:
	return dispatch(CommandType.ZONE_AREA, {"rect": rect, "zone_type": zone_type, "streets": streets, "turned": turned})


func bulldoze(rect: Rect2i) -> bool:
	return dispatch(CommandType.BULLDOZE, {"rect": rect})


func place_service(tile: Vector2i, service_id: String) -> bool:
	return dispatch(CommandType.PLACE_SERVICE, {"tile": tile, "service_id": service_id})


## Adds an extension to the public building that stands on this tile.
func extend(tile: Vector2i, extension_id: String) -> bool:
	return dispatch(CommandType.EXTEND, {"tile": tile, "id": extension_id})


## Pays to promote one thing the city is known for; an empty name stops it.
func promote(track: String) -> bool:
	return dispatch(CommandType.PROMOTE, {"track": track})


func set_tax_rate(zone_cat: int, tier: int, pct: float) -> bool:
	return dispatch(CommandType.SET_TAX, {"zone_cat": zone_cat, "tier": tier, "pct": pct})


func set_policy(policy_id: String, on: bool) -> bool:
	return dispatch(CommandType.SET_POLICY, {"id": policy_id, "on": on})


func set_funding(department: String, level: float) -> bool:
	return dispatch(CommandType.SET_FUNDING, {"department": department, "level": level})


func take_loan(amount: int) -> bool:
	return dispatch(CommandType.TAKE_LOAN, {"amount": amount})


func set_deal(kind: String, count: int) -> bool:
	return dispatch(CommandType.SET_DEAL, {"kind": kind, "count": count})


func place_shaped_road(start: Vector2i, end: Vector2i, road_type: String, shape: String, one_way: bool = false, level: String = "ground", via: Vector2i = Vector2i(-1, -1), upgrade: bool = false) -> bool:
	return dispatch(CommandType.PLACE_ROAD, {"start": start, "end": end, "road_type": road_type, "shape": shape, "one_way": one_way, "level": level, "via": via, "upgrade": upgrade})


func place_roundabout(center: Vector2i, radius: int = 1, road_type: String = "road") -> bool:
	return dispatch(CommandType.PLACE_ROUNDABOUT, {"center": center, "radius": radius, "road_type": road_type})


func place_ramp(tile: Vector2i) -> bool:
	return dispatch(CommandType.PLACE_RAMP, {"tile": tile})


func toggle_truck_ban(tile: Vector2i) -> bool:
	return dispatch(CommandType.TRUCK_BAN, {"tile": tile})


func toll_click(tile: Vector2i) -> bool:
	return dispatch(CommandType.TOLL, {"tile": tile})


func set_toll_price(price: int) -> bool:
	return dispatch(CommandType.TOLL, {"price": price})


## Adds a bus lane along the road from one tile to another, or takes it away if there is one. The same tile twice is one stretch.
func build_flyover(from: Vector2i, to: Vector2i) -> bool:
	return dispatch(CommandType.FLYOVER, {"from": from, "to": to})


func build_path(from: Vector2i, to: Vector2i, kind: String) -> bool:
	return dispatch(CommandType.PATH, {"from": from, "to": to, "kind": kind})


func reshape_road(from: Vector2i, to: Vector2i, use: String) -> bool:
	return dispatch(CommandType.RESHAPE, {"from": from, "to": to, "use": use})


func toggle_bus_lane(from: Vector2i, to: Vector2i) -> bool:
	return dispatch(CommandType.BUS_LANE, {"from": from, "to": to})


## Sets which way each lane of a junction may turn: four lists of LaneControl movements, one per arm. An empty list gives it back to the game.
func set_lanes(tile: Vector2i, lanes: Array) -> bool:
	return dispatch(CommandType.SET_LANES, {"tile": tile, "lanes": lanes})


## Widens every full street and road the city can pay for, the fullest first.
func widen_full_roads() -> bool:
	return dispatch(CommandType.WIDEN_ROADS)


func place_interchange(tile: Vector2i, rotation: int, kind: String = "diamond") -> bool:
	return dispatch(CommandType.PLACE_INTERCHANGE, {"tile": tile, "rotation": rotation, "kind": kind})


## Widens the footpath of a stretch into the outside lane, or changes what stands on it, see SideWalks.
func widen_footpath(from: Vector2i, dirs: Array, use: String) -> bool:
	return dispatch(CommandType.SIDEWALK, {"from": from, "dirs": dirs, "use": use})


func toggle_footbridge(tile: Vector2i) -> bool:
	return dispatch(CommandType.FOOTBRIDGE, {"tile": tile})


func set_junction(tile: Vector2i, control: String) -> bool:
	return dispatch(CommandType.SET_JUNCTION, {"tile": tile, "control": control})


func flip_one_way(tile: Vector2i) -> bool:
	return dispatch(CommandType.FLIP_ONE_WAY, {"tile": tile})


## Improve or clear the slums, or rent homes next door.
func homes_action(what: String, places: int = 0) -> bool:
	return dispatch(CommandType.HOMES, {"what": what, "places": places})


## Pay for the next stage of a mega project.
func start_stage(project_id: String) -> bool:
	return dispatch(CommandType.PROJECT, {"id": project_id})


## Pay to hold a festival, concert or match.
func hold_event(id: String) -> bool:
	return dispatch(CommandType.EVENT, {"id": id})


## Take a mission on; an empty id drops the one in hand.
func mission(id: String) -> bool:
	return dispatch(CommandType.MISSION, {"id": id})


## Lend to a city, or buy or sell a share of a regional venture.
func lend(what: String, who: String, amount: int = 0) -> bool:
	return dispatch(CommandType.LEND, {"what": what, "who": who, "amount": amount})


func build_transit_line(mode: String, stops: Array, vehicles: int = -1, line_name: String = "", place: String = "middle") -> bool:
	return dispatch(CommandType.TRANSIT, {"op": "build_line", "place": place, "mode": mode, "stops": stops, "vehicles": vehicles if vehicles > 0 else 2, "name": line_name})


func set_transit_line(id: int, changes: Dictionary) -> bool:
	var payload: Dictionary = changes.duplicate()
	payload["op"] = "set_line"
	payload["id"] = id
	return dispatch(CommandType.TRANSIT, payload)


func set_ticket_price(mode: String, fare: float) -> bool:
	return dispatch(CommandType.TRANSIT, {"op": "ticket_price", "mode": mode, "fare": fare})


func remove_transit_line(id: int) -> bool:
	return dispatch(CommandType.TRANSIT, {"op": "remove_line", "id": id})


## Paint or unpaint a rectangular area as a nature sanctuary.
func paint_sanctuary(rect: Rect2i, sanctuary: bool = true) -> bool:
	return dispatch(CommandType.SANCTUARY, {"rect": rect, "sanctuary": sanctuary})


func get_history() -> Array[Dictionary]:
	return _history.duplicate(true)


func start_research(branch: String) -> bool:
	return dispatch(CommandType.RESEARCH, {"branch": branch})


## Fire an adviser: it falls silent until a new one is hired.
func fire_advisor(id: int) -> bool:
	return dispatch(CommandType.FIRE_ADVISOR, {"id": id})


## Hire (or rehire) an adviser at the given cost: it speaks again with a fresh emphasis.
func hire_advisor(id: int, cost: int) -> bool:
	return dispatch(CommandType.HIRE_ADVISOR, {"id": id, "cost": cost})


## Paint one tile of waterfront (beach, promenade, marina and so on) on a shore tile.
func place_waterfront(tile: Vector2i, kind: int) -> bool:
	return dispatch(CommandType.WATERFRONT, {"tile": tile, "kind": kind})


## Plant a single tree, a dragged row, or a painted forest stroke in one undoable command.
func plant_trees(tiles: Array[Vector2i], kind: int = WideWorld.TREE_SINGLE) -> bool:
	return dispatch(CommandType.PLANT_TREES, {"tiles": tiles, "kind": kind})


## Drag and create a park area of any size with paths and lawn.
func place_park(start: Vector2i, finish: Vector2i, seed_val: int = 0) -> bool:
	return dispatch(CommandType.PARK, {"op": "place", "start": start, "finish": finish, "seed": seed_val})


## Edit features inside an existing park: add, move, upgrade or remove.
func edit_park(sid: int, op: String, params: Dictionary = {}) -> bool:
	var payload: Dictionary = params.duplicate(true)
	payload["op"] = op
	payload["sid"] = sid
	return dispatch(CommandType.PARK, payload)


## Upgrade a service building (e.g. passenger station to grand station, ferry terminal to car ferry/harbour/cruise port).
func upgrade_service(sid: int) -> bool:
	return dispatch(CommandType.UPGRADE_SERVICE, {"sid": sid})


## Triggers a disaster immediately or with standard warning days.
func trigger_disaster(kind: String, tile: Vector2i = Vector2i(-1, -1), strength: float = 1.0) -> bool:
	return dispatch(CommandType.DISASTER, {"op": "trigger", "kind": kind, "tile": tile, "strength": strength})


## Sets the natural disaster frequency (0 = off, 1 = rare, 2 = sometimes, 3 = often).
func set_disaster_frequency(frequency: int) -> bool:
	return dispatch(CommandType.DISASTER, {"op": "frequency", "frequency": frequency})

