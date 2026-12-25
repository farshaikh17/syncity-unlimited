class_name PlanMode
extends RefCounted
## Planning: changes are tried on a copy of the city, so their cost and effect are known while nothing is
## spent. `build` then makes them in the real city, `discard` forgets them. No rendering.

signal changed

const EXTRA: Array[CommandBus.CommandType] = [CommandBus.CommandType.ZONE_AREA, CommandBus.CommandType.PLACE_SERVICE]

var real: SimWorld
var draft: SimWorld
var commands: Array[Dictionary] = []
var _start_funds: int = 0


func _init(world: SimWorld) -> void:
	real = world
	_fresh()
	real.command_bus.interceptor = _take


static func is_planned(type: CommandBus.CommandType) -> bool:
	return TrafficCompare.CHANGES.has(type) or EXTRA.has(type)

## What placing `service_id` at `tile` would cost, bring and risk on the draft
## city, without spending anything. Reuses Consequences: one estimator, not two.
func consequences(service_id: String, tile: Vector2i) -> Dictionary:
	return Consequences.of(draft, service_id, tile)


func cost() -> int:
	return _start_funds - draft.funds


func upkeep_change() -> int:
	return _upkeep(draft) - _upkeep(real)


## Journeys and full roads as the city is, and as it would be with the plan. New zones have no buildings yet.
func effect() -> Dictionary:
	var now: SimWorld = _copy()
	now.traffic.step(now)
	draft.traffic.step(draft)
	return {"before": TrafficCompare.numbers(now), "after": TrafficCompare.numbers(draft)}


func remove_last() -> void:
	if commands.is_empty():
		return
	var keep: Array[Dictionary] = commands.slice(0, commands.size() - 1)
	_fresh()
	for cmd: Dictionary in keep:
		draft.command_bus.dispatch(cmd["type"], cmd["payload"])
	changed.emit()


## Makes the plan real. Returns how many changes no longer fit; 0 is everything.
func build() -> int:
	discard_hook()
	var failed: int = 0
	for cmd: Dictionary in commands:
		if not real.command_bus.dispatch(cmd["type"], cmd["payload"]):
			failed += 1
	commands.clear()
	return failed


## Stop taking the real city's commands.
func discard_hook() -> void:
	real.command_bus.interceptor = Callable()


func _copy() -> SimWorld:
	real.finish_day()
	return SaveLoad.load_from_dict(SaveLoad.save_to_dict(real))


func _fresh() -> void:
	commands.clear()
	draft = _copy()
	_start_funds = draft.funds
	draft.command_bus.command_dispatched.connect(_record)


func _record(cmd: Dictionary) -> void:
	if is_planned(cmd["type"]):
		commands.append(cmd.duplicate(true))
		changed.emit()


## A window acting on the real city while planning is planned too. null leaves the command to the real city.
func _take(type: CommandBus.CommandType, payload: Dictionary) -> Variant:
	if not is_planned(type):
		return null
	var ok: bool = draft.command_bus.dispatch(type, payload)
	real.last_action_error = draft.last_action_error
	return ok


static func _upkeep(world: SimWorld) -> int:
	return world.road_graph.total_upkeep() + world.transit.upkeep() + world.services.upkeep_for("") + world.utilities.upkeep_for("power") + world.utilities.upkeep_for("water")
