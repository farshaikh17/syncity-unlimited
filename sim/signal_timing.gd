class_name SignalTiming
extends RefCounted

# GDScript not run in Godot

const MIN_GREEN_S: float = 8.0
const MAX_GREEN_S: float = 45.0
const YELLOW_S: float = 3.0
const ALL_RED_S: float = 1.5
const PED_WALK_S: float = 12.0
const PED_CLEAR_S: float = 4.0
const SECONDS_PER_CAR: float = 1.8
const WAIT_AGE_WEIGHT: float = 0.08
const MAX_CARS_CAP: int = 100000
const MAX_PHASES: int = 4
const PHASE_OVERHEAD_S: float = YELLOW_S + ALL_RED_S
const PED_PHASE_TOTAL_S: float = PED_WALK_S + PED_CLEAR_S + ALL_RED_S
const MAX_WAIT_BOUND_S: float = float(MAX_PHASES - 1) * (MAX_GREEN_S + PHASE_OVERHEAD_S)
const MAX_WAIT_BOUND_WITH_PED_S: float = MAX_WAIT_BOUND_S + PED_PHASE_TOTAL_S

const ALL_STREAMS: Array[String] = ["N_SR", "S_SR", "N_L", "S_L", "E_SR", "W_SR", "E_L", "W_L"]

const PHASE_DEFS: Array[Dictionary] = [
	{"name": "NS_THROUGH", "streams": ["N_SR", "S_SR"]},
	{"name": "NS_LEFT", "streams": ["N_L", "S_L"]},
	{"name": "EW_THROUGH", "streams": ["E_SR", "W_SR"]},
	{"name": "EW_LEFT", "streams": ["E_L", "W_L"]},
]

static func streams_conflict(a: String, b: String) -> bool:
	if a == b:
		return false
	var a_ns: bool = a == "N_SR" or a == "S_SR" or a == "N_L" or a == "S_L"
	var b_ns: bool = b == "N_SR" or b == "S_SR" or b == "N_L" or b == "S_L"
	if a_ns != b_ns:
		return true
	var a_left: bool = a.ends_with("_L")
	var b_left: bool = b.ends_with("_L")
	return a_left != b_left

static func _clean_int(raw: Variant) -> int:
	if raw is bool:
		return 0
	if raw is int:
		return clampi(int(raw), 0, MAX_CARS_CAP)
	if raw is float:
		var f: float = float(raw)
		if is_finite(f) and f > 0.0:
			return mini(MAX_CARS_CAP, int(f))
	return 0

static func compute_plan(
	waiting_cars: Dictionary,
	enabled_streams: Array[String] = [],
	include_ped_phase: bool = false,
	wait_ages_s: Dictionary = {},
	emergency_approach: String = ""
) -> Dictionary:
	var enabled: Dictionary = {}
	if enabled_streams.is_empty():
		for s: String in ALL_STREAMS:
			enabled[s] = true
	else:
		for s: String in enabled_streams:
			if ALL_STREAMS.has(s):
				enabled[s] = true
	if enabled.is_empty():
		return {"valid": false, "error": "no_enabled_streams", "steps": [], "cycle_duration_s": 0.0}
	var clean_waiting: Dictionary = {}
	var clean_age: Dictionary = {}
	for s: String in ALL_STREAMS:
		clean_waiting[s] = _clean_int(waiting_cars.get(s, 0))
		var raw_age: Variant = wait_ages_s.get(s, 0.0)
		var age_val: float = 0.0
		if raw_age is int or raw_age is float:
			var fa: float = float(raw_age)
			if is_finite(fa) and fa > 0.0:
				age_val = minf(10000.0, fa)
		clean_age[s] = age_val
	var active_phases: Array[Dictionary] = []
	var any_demand: bool = false
	for pdef: Dictionary in PHASE_DEFS:
		var p_streams: Array[String] = []
		for s_var: Variant in (pdef["streams"] as Array):
			var s: String = str(s_var)
			if enabled.has(s):
				p_streams.append(s)
		if p_streams.is_empty():
			continue
		var demand: int = 0
		var max_age: float = 0.0
		for s: String in p_streams:
			demand = maxi(demand, int(clean_waiting[s]))
			max_age = maxf(max_age, float(clean_age[s]))
		if demand > 0:
			any_demand = true
		active_phases.append({"name": str(pdef["name"]), "streams": p_streams, "demand": demand, "max_age_s": max_age})
	var preempted_phase: String = ""
	if not emergency_approach.is_empty() and enabled.has(emergency_approach):
		for i: int in range(active_phases.size()):
			var ap: Dictionary = active_phases[i]
			if (ap["streams"] as Array).has(emergency_approach):
				preempted_phase = str(ap["name"])
				if int(ap["demand"]) == 0:
					ap["demand"] = 1
					any_demand = true
				active_phases.remove_at(i)
				active_phases.insert(0, ap)
				break
	var steps: Array[Dictionary] = []
	var total_cycle_s: float = 0.0
	for ap: Dictionary in active_phases:
		var demand: int = int(ap["demand"])
		if any_demand and demand == 0:
			continue
		var age_bonus: float = maxf(0.0, float(ap["max_age_s"]) - 60.0) * WAIT_AGE_WEIGHT
		var green_s: float = clampf(MIN_GREEN_S + (float(demand) + age_bonus) * SECONDS_PER_CAR, MIN_GREEN_S, MAX_GREEN_S)
		var step_total: float = green_s + YELLOW_S + ALL_RED_S
		steps.append({
			"phase_name": str(ap["name"]),
			"green_streams": ap["streams"],
			"demand_cars": demand,
			"age_bonus_cars": age_bonus,
			"green_s": green_s,
			"yellow_s": YELLOW_S,
			"all_red_s": ALL_RED_S,
			"start_s": total_cycle_s,
			"end_s": total_cycle_s + step_total,
		})
		total_cycle_s += step_total
	if include_ped_phase:
		steps.append({
			"phase_name": "PED_ALL_WALK",
			"green_streams": [],
			"ped_walk": true,
			"demand_cars": 0,
			"age_bonus_cars": 0.0,
			"green_s": PED_WALK_S,
			"yellow_s": PED_CLEAR_S,
			"all_red_s": ALL_RED_S,
			"start_s": total_cycle_s,
			"end_s": total_cycle_s + PED_PHASE_TOTAL_S,
		})
		total_cycle_s += PED_PHASE_TOTAL_S
	return {
		"valid": true,
		"steps": steps,
		"cycle_duration_s": total_cycle_s,
		"max_wait_bound_s": MAX_WAIT_BOUND_WITH_PED_S if include_ped_phase else MAX_WAIT_BOUND_S,
		"include_ped_phase": include_ped_phase,
		"preempted_phase": preempted_phase,
	}

static func query_state_at_time(plan: Dictionary, t_s: float) -> Dictionary:
	if not bool(plan.get("valid", false)) or not is_finite(t_s):
		return {"green": [], "yellow": [], "ped_walk": false, "phase_name": "NONE"}
	var cyc: float = float(plan["cycle_duration_s"])
	if cyc <= 0.0:
		return {"green": [], "yellow": [], "ped_walk": false, "phase_name": "NONE"}
	var t: float = fposmod(t_s, cyc)
	for st_var: Variant in (plan["steps"] as Array):
		var st: Dictionary = st_var
		var s0: float = float(st["start_s"])
		var s1: float = float(st["end_s"])
		if t >= s0 and t < s1:
			var local_t: float = t - s0
			if bool(st.get("ped_walk", false)):
				if local_t < float(st["green_s"]):
					return {"green": [], "yellow": [], "ped_walk": true, "phase_name": "PED_ALL_WALK"}
				if local_t < float(st["green_s"]) + float(st["yellow_s"]):
					return {"green": [], "yellow": [], "ped_walk": false, "phase_name": "PED_CLEAR"}
				return {"green": [], "yellow": [], "ped_walk": false, "phase_name": "ALL_RED"}
			if local_t < float(st["green_s"]):
				return {"green": (st["green_streams"] as Array).duplicate(), "yellow": [], "ped_walk": false, "phase_name": str(st["phase_name"])}
			if local_t < float(st["green_s"]) + float(st["yellow_s"]):
				return {"green": [], "yellow": (st["green_streams"] as Array).duplicate(), "ped_walk": false, "phase_name": str(st["phase_name"])}
			return {"green": [], "yellow": [], "ped_walk": false, "phase_name": "ALL_RED"}
	return {"green": [], "yellow": [], "ped_walk": false, "phase_name": "ALL_RED"}


## Converts turn counts into waiting cars per stream for SignalTiming.
static func turns_to_waiting_cars(turns: PackedFloat32Array) -> Dictionary:
	var out: Dictionary = {}
	if turns.size() < 16:
		return out
	# Arm 0 is North: Ahead is South (2), Right is West (3), Left is East (1)
	out["N_SR"] = _clean_int(turns[0 * 4 + 2] + turns[0 * 4 + 3])
	out["N_L"] = _clean_int(turns[0 * 4 + 1])
	# Arm 1 is East: Ahead is West (3), Right is North (0), Left is South (2)
	out["E_SR"] = _clean_int(turns[1 * 4 + 3] + turns[1 * 4 + 0])
	out["E_L"] = _clean_int(turns[1 * 4 + 2])
	# Arm 2 is South: Ahead is North (0), Right is East (1), Left is West (3)
	out["S_SR"] = _clean_int(turns[2 * 4 + 0] + turns[2 * 4 + 1])
	out["S_L"] = _clean_int(turns[2 * 4 + 3])
	# Arm 3 is West: Ahead is East (1), Right is South (2), Left is North (0)
	out["W_SR"] = _clean_int(turns[3 * 4 + 1] + turns[3 * 4 + 2])
	out["W_L"] = _clean_int(turns[3 * 4 + 0])
	return out


## Determines which approach streams exist based on incoming arms at a junction.
static func enabled_streams_for_junction(rg: RoadGraph, node: Vector2i) -> Array[String]:
	var out: Array[String] = []
	var at: Dictionary = LaneControl.arms(rg, node)
	if at.has(0) and LaneControl.comes_in(rg, node, int(at[0])):
		out.append("N_SR")
		if at.has(1):
			out.append("N_L")
	if at.has(1) and LaneControl.comes_in(rg, node, int(at[1])):
		out.append("E_SR")
		if at.has(2):
			out.append("E_L")
	if at.has(2) and LaneControl.comes_in(rg, node, int(at[2])):
		out.append("S_SR")
		if at.has(3):
			out.append("S_L")
	if at.has(3) and LaneControl.comes_in(rg, node, int(at[3])):
		out.append("W_SR")
		if at.has(0):
			out.append("W_L")
	return out


## Measures the throughput efficiency gain of an adaptive signal plan (1.0 to 1.30).
static func signal_efficiency(plan: Dictionary) -> float:
	if not bool(plan.get("valid", false)):
		return 1.0
	var total_s: float = float(plan.get("cycle_duration_s", 0.0))
	if total_s <= 0.0:
		return 1.0
	var green_time: float = 0.0
	var total_demand: int = 0
	for st_v: Variant in plan.get("steps", []) as Array:
		var st: Dictionary = st_v as Dictionary
		var d: int = int(st.get("demand_cars", 0))
		var g: float = float(st.get("green_s", 0.0))
		if d > 0:
			green_time += g
			total_demand += d
	if total_demand == 0:
		return 1.0
	var ratio: float = green_time / total_s
	return clampf(0.95 + ratio * 0.4, 1.0, 1.30)


## Calculates optimal signal timing for a junction with traffic lights based on current traffic and turns.
static func auto_tune_junction(world: SimWorld, node: Vector2i) -> Dictionary:
	var rg: RoadGraph = world.road_graph
	if not rg.is_junction(node) or rg.junction_control(node) != "lights":
		return {}
	var turns: PackedFloat32Array = LaneControl.count_turns(world, node)
	var waiting: Dictionary = turns_to_waiting_cars(turns)
	var enabled: Array[String] = enabled_streams_for_junction(rg, node)
	var has_ped: bool = rg.extras.footbridge.has(node) or int(world.foot_layer.get_value(node.x, node.y)) > 20
	var plan: Dictionary = compute_plan(waiting, enabled, has_ped)
	if not bool(plan.get("valid", false)):
		return {}
	var eff: float = signal_efficiency(plan)
	rg.extras.signal_plans[node] = plan
	rg.extras.signal_efficiency[node] = eff
	rg.refresh_junction(node)
	return plan


## Automatically tunes all traffic-light junctions across the city.
static func auto_tune_all(world: SimWorld) -> int:
	var rg: RoadGraph = world.road_graph
	var count: int = 0
	for node_v: Variant in rg.nodes.keys():
		var node: Vector2i = node_v as Vector2i
		if rg.is_junction(node) and rg.junction_control(node) == "lights":
			if not auto_tune_junction(world, node).is_empty():
				count += 1
	return count


## Daily step: periodically re-tunes signal timings as traffic shifts.
static func auto_tune_step(world: SimWorld) -> void:
	var rg: RoadGraph = world.road_graph
	if world.traffic.is_stepping():
		return
	var lights: Array[Vector2i] = []
	for node_v: Variant in rg.nodes.keys():
		var node: Vector2i = node_v as Vector2i
		if rg.is_junction(node) and rg.junction_control(node) == "lights":
			lights.append(node)
	if lights.is_empty():
		return
	lights.sort()
	var pick: Vector2i = lights[(world.tick_count * 5) % lights.size()]
	auto_tune_junction(world, pick)

