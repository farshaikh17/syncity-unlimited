class_name TrafficCompare
extends RefCounted
## Before and after for a change to roads or lines: what the city looked like just before the player
## changed them, to set beside what traffic counts afterwards. Kept while the city is open, not saved.

const CHANGES: Array[CommandBus.CommandType] = [
	CommandBus.CommandType.PLACE_ROAD, CommandBus.CommandType.PLACE_ROUNDABOUT, CommandBus.CommandType.PLACE_RAMP,
	CommandBus.CommandType.PLACE_INTERCHANGE, CommandBus.CommandType.BULLDOZE, CommandBus.CommandType.TRANSIT,
	CommandBus.CommandType.SET_JUNCTION, CommandBus.CommandType.FLIP_ONE_WAY, CommandBus.CommandType.TRUCK_BAN, CommandBus.CommandType.TOLL,
	CommandBus.CommandType.BUS_LANE, CommandBus.CommandType.SET_LANES, CommandBus.CommandType.WIDEN_ROADS,
]

var before: Dictionary = {} # numbers() as they were, empty until something is changed
var _world: SimWorld
var _pending: Dictionary = {}
var _counted_from: int = 0 # the change shows in the counts once traffic.counted reaches this


func _init(world: SimWorld) -> void:
	_world = world
	world.command_bus.command_about_to_run.connect(_note)
	world.command_bus.command_dispatched.connect(_keep)


## True once traffic has been counted again since the change.
func ready() -> bool:
	return not before.is_empty() and _world.traffic.counted >= _counted_from


static func numbers(world: SimWorld) -> Dictionary:
	var minutes: float = 0.0
	var people: float = 0.0
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		var mins: float = float(b.get("last_commute_minutes", INF))
		var n: float = float(int(b["residents"]))
		if n > 0.0 and mins < INF and not bool(b["abandoned"]):
			minutes += n * mins
			people += n
	var workers: int = world.traffic.total_workers
	return {
		"minutes": minutes / maxf(1.0, people),
		"jobs": 100.0 * float(workers - world.traffic.unemployed_workers) / maxf(1.0, float(workers)),
		"riders": world.transit.total_daily_riders,
		"full": 100.0 * float(RoadWidening.state(world)["full"]),
		"upkeep": world.road_graph.total_upkeep() + world.transit.upkeep(),
	}


## Changes made before the last one has been counted are one change: "before" stays as it was before the first.
func _note(cmd: Dictionary) -> void:
	_pending = {}
	if not CHANGES.has(cmd["type"]) or _world.traffic.total_workers <= 0:
		return
	if before.is_empty() or ready():
		_pending = numbers(_world)


func _keep(cmd: Dictionary) -> void:
	if not CHANGES.has(cmd["type"]):
		return
	if not _pending.is_empty():
		before = _pending
		_pending = {}
	# A count already under way saw the roads as they were.
	_counted_from = _world.traffic.counted + (2 if _world.traffic.counting() else 1)
