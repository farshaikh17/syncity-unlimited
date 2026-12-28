class_name LaneChoice
extends RefCounted

# GDScript not run in Godot

const MIN_LANES: int = 1
const MAX_LANES: int = 4
const MIN_ROADS: int = 3
const MAX_ROADS: int = 5
const EPSILON: float = 0.000001
const RIGHT_TURN_MAX_DEG: float = 145.0
const STRAIGHT_MAX_DEG: float = 215.0
const DEDICATED_LANE_BONUS: float = 0.5
const LANE_CHANGE_COST: float = 0.85

const BIT_U: int = 1
const BIT_L: int = 2
const BIT_S: int = 4
const BIT_R: int = 8

const MOVE_ORDER_RHT: Dictionary = {"U": -1, "L": 0, "S": 1, "R": 2}
const MOVE_ORDER_LHT: Dictionary = {"R": 0, "S": 1, "L": 2, "U": 3}
const MOVE_BITS: Dictionary = {"U": BIT_U, "L": BIT_L, "S": BIT_S, "R": BIT_R}

static func _norm_angle(a: float) -> float:
	return fposmod(a, TAU)

static func _classify_turn(delta_rad: float) -> String:
	var deg: float = rad_to_deg(delta_rad)
	if deg < RIGHT_TURN_MAX_DEG:
		return "R"
	if deg <= STRAIGHT_MAX_DEG:
		return "S"
	return "L"

static func _canonical_seq(is_lht: bool) -> Array[String]:
	if is_lht:
		return ["R", "S", "L", "U"]
	return ["U", "L", "S", "R"]

static func _sort_moves(raw: String, is_lht: bool) -> String:
	var out: String = ""
	for m: String in _canonical_seq(is_lht):
		if raw.contains(m):
			out += m
	return out

static func lane_bitmask(moves_str: String) -> int:
	var mask: int = 0
	for i: int in range(moves_str.length()):
		var ch: String = moves_str.substr(i, 1)
		mask |= int(MOVE_BITS.get(ch, 0))
	return mask

static func _default_moves_for_lanes(lanes: int, avail: Array[String], is_lht: bool, allow_u_turn: bool) -> Array[String]:
	var has_l: bool = avail.has("L")
	var has_s: bool = avail.has("S")
	var has_r: bool = avail.has("R")
	var all_str: String = _sort_moves("".join(avail), is_lht)
	var res: Array[String] = []
	if lanes == 1:
		res = [all_str]
	elif has_l and has_s and has_r:
		if lanes == 2:
			res = ["LS", "SR"]
		elif lanes == 3:
			res = ["L", "S", "SR"]
		else:
			res = ["L", "S", "S", "R"]
	elif has_l and has_r and not has_s:
		if lanes == 2:
			res = ["L", "R"]
		elif lanes == 3:
			res = ["L", "LR", "R"]
		else:
			res = ["L", "L", "R", "R"]
	elif has_l and has_s and not has_r:
		if lanes == 2:
			res = ["LS", "S"]
		elif lanes == 3:
			res = ["L", "S", "S"]
		else:
			res = ["L", "LS", "S", "S"]
	elif has_s and has_r and not has_l:
		if lanes == 2:
			res = ["S", "SR"]
		elif lanes == 3:
			res = ["S", "S", "R"]
		else:
			res = ["S", "S", "SR", "R"]
	else:
		for _i: int in range(lanes):
			res.append(all_str)
	if is_lht:
		res.reverse()
		for i: int in range(res.size()):
			res[i] = _sort_moves(res[i], true)
	if allow_u_turn and avail.has("U"):
		var inner_idx: int = (lanes - 1) if is_lht else 0
		res[inner_idx] = _sort_moves("U" + res[inner_idx], is_lht)
	return res

static func _validate_lane_assignments(lanes_moves: Array[String], avail: Array[String], is_lht: bool) -> Dictionary:
	if lanes_moves.is_empty():
		return {"valid": false, "error": "empty_lanes", "banned_moves": avail.duplicate()}
	var order: Dictionary = MOVE_ORDER_LHT if is_lht else MOVE_ORDER_RHT
	var norm_lanes: Array[String] = []
	var masks: Array[int] = []
	for idx: int in range(lanes_moves.size()):
		var unique_sorted: String = _sort_moves(lanes_moves[idx], is_lht)
		if unique_sorted.is_empty():
			return {"valid": false, "error": "lane_empty:" + str(idx), "banned_moves": avail.duplicate()}
		for k: int in range(unique_sorted.length()):
			var ch: String = unique_sorted.substr(k, 1)
			if not avail.has(ch):
				return {"valid": false, "error": "unavailable_move:" + ch + "_on_lane_" + str(idx), "banned_moves": avail.duplicate()}
		norm_lanes.append(unique_sorted)
		masks.append(lane_bitmask(unique_sorted))
	for i: int in range(norm_lanes.size() - 1):
		var max_left: int = -99
		for k: int in range(norm_lanes[i].length()):
			max_left = maxi(max_left, int(order[norm_lanes[i].substr(k, 1)]))
		var min_right: int = 99
		for k: int in range(norm_lanes[i + 1].length()):
			min_right = mini(min_right, int(order[norm_lanes[i + 1].substr(k, 1)]))
		if max_left > min_right:
			return {"valid": false, "error": "crossing_lanes:" + str(i) + "_" + str(i + 1), "banned_moves": []}
	var covered: String = "".join(norm_lanes)
	var banned: Array[String] = []
	for m: String in _canonical_seq(is_lht):
		if avail.has(m) and not covered.contains(m):
			banned.append(m)
	return {"valid": true, "lanes": norm_lanes, "lane_bitmasks": masks, "banned_moves": banned}

static func build_default(
	road_angles_rad: PackedFloat64Array,
	approach_index: int,
	lane_count: int,
	is_left_hand_traffic: bool = false,
	allow_u_turn: bool = false
) -> Dictionary:
	var n_roads: int = road_angles_rad.size()
	if n_roads < MIN_ROADS or n_roads > MAX_ROADS:
		return {"valid": false, "error": "road_count_out_of_range:" + str(n_roads)}
	if lane_count < MIN_LANES or lane_count > MAX_LANES:
		return {"valid": false, "error": "lane_count_out_of_range:" + str(lane_count)}
	if approach_index < 0 or approach_index >= n_roads:
		return {"valid": false, "error": "approach_index_out_of_range:" + str(approach_index)}
	for a: float in road_angles_rad:
		if not is_finite(a):
			return {"valid": false, "error": "non_finite_angle"}
	var app_ang: float = _norm_angle(road_angles_rad[approach_index])
	var exit_groups: Dictionary = {"U": [], "L": [], "S": [], "R": []}
	if allow_u_turn:
		(exit_groups["U"] as Array).append(approach_index)
	var deltas: Array[Dictionary] = []
	for idx: int in range(n_roads):
		if idx == approach_index:
			continue
		var delta: float = _norm_angle(road_angles_rad[idx] - app_ang)
		if delta < EPSILON or absf(delta - TAU) < EPSILON:
			return {"valid": false, "error": "duplicate_road_angle"}
		deltas.append({"delta": delta, "idx": idx})
	deltas.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["delta"]) < float(b["delta"]))
	for d: Dictionary in deltas:
		(exit_groups[_classify_turn(float(d["delta"]))] as Array).append(int(d["idx"]))
	var avail: Array[String] = []
	for m: String in _canonical_seq(is_left_hand_traffic):
		if not (exit_groups[m] as Array).is_empty():
			avail.append(m)
	var defaults: Array[String] = _default_moves_for_lanes(lane_count, avail, is_left_hand_traffic, allow_u_turn)
	var check_res: Dictionary = _validate_lane_assignments(defaults, avail, is_left_hand_traffic)
	if not bool(check_res["valid"]):
		return {"valid": false, "error": str(check_res["error"])}
	return {
		"valid": true,
		"road_count": n_roads,
		"approach_index": approach_index,
		"lane_count": lane_count,
		"is_left_hand_traffic": is_left_hand_traffic,
		"allow_u_turn": allow_u_turn,
		"available_moves": avail,
		"exit_groups": exit_groups,
		"lanes": check_res["lanes"],
		"lane_bitmasks": check_res["lane_bitmasks"],
		"banned_moves": check_res["banned_moves"],
		"is_player_customized": false,
	}

static func apply_player_override(
	config: Dictionary,
	new_lanes_moves: Array[String],
	allow_banned_turns: bool = true
) -> Dictionary:
	if config.is_empty() or not bool(config.get("valid", false)):
		return {"valid": false, "error": "invalid_base_config"}
	if new_lanes_moves.size() != int(config["lane_count"]):
		return {"valid": false, "error": "lane_count_mismatch"}
	var is_lht: bool = bool(config.get("is_left_hand_traffic", false))
	var avail: Array[String] = []
	for m: Variant in (config["available_moves"] as Array):
		avail.append(str(m))
	var val: Dictionary = _validate_lane_assignments(new_lanes_moves, avail, is_lht)
	if not bool(val["valid"]):
		return {"valid": false, "error": str(val["error"])}
	var banned: Array[String] = val["banned_moves"]
	if not allow_banned_turns and not banned.is_empty():
		return {"valid": false, "error": "banned_turn_not_allowed"}
	var out: Dictionary = config.duplicate(true)
	out["lanes"] = val["lanes"]
	out["lane_bitmasks"] = val["lane_bitmasks"]
	out["banned_moves"] = banned
	out["is_player_customized"] = true
	return out

static func pick_lane_for_turn(
	config: Dictionary,
	target_move: String,
	lane_queues: PackedInt32Array = PackedInt32Array(),
	current_lane: int = -1
) -> int:
	if config.is_empty() or not bool(config.get("valid", false)):
		return -1
	var lanes: Array = config["lanes"]
	var best_idx: int = -1
	var best_score: float = INF
	for idx: int in range(lanes.size()):
		var mv: String = str(lanes[idx])
		if not mv.contains(target_move):
			continue
		var q: float = 0.0
		if idx < lane_queues.size():
			q = maxf(0.0, float(lane_queues[idx]))
		var dedicated_pen: float = 0.0 if mv.length() == 1 else DEDICATED_LANE_BONUS
		var weave_pen: float = 0.0
		if current_lane >= 0 and current_lane < lanes.size():
			weave_pen = float(abs(idx - current_lane)) * LANE_CHANGE_COST
		var score: float = q + dedicated_pen + weave_pen
		if score < best_score - EPSILON:
			best_score = score
			best_idx = idx
	return best_idx
