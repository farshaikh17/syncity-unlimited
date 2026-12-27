class_name RoadBend
extends RefCounted
## The geometry of a bent road: two straight legs joined by a true circular arc. Written by Gemini; positions are in metres.

const TILE_SIZE_M: float = 8.0
const EPSILON: float = 0.000001
const MIN_INNER_CLEARANCE_M: float = 0.5
const MIN_TURN_ANGLE_RAD: float = 0.0001
const MAX_TURN_ANGLE_RAD: float = PI - 0.05
const DEFAULT_ARC_SEGMENTS: int = 16
const MAX_ARC_SEGMENTS: int = 128

const ROAD_SPECS: Dictionary = {
	"alley": {"lanes": 1, "lane_width": 3.0, "min_radius": 6.0},
	"street": {"lanes": 2, "lane_width": 3.2, "min_radius": 8.0},
	"avenue": {"lanes": 4, "lane_width": 3.5, "min_radius": 16.0},
	"highway": {"lanes": 6, "lane_width": 3.75, "min_radius": 32.0},
	"ramp": {"lanes": 1, "lane_width": 3.75, "min_radius": 12.0},
}


static func _left_normal(d: Vector2) -> Vector2:
	return Vector2(-d.y, d.x)


static func compute_bend(
	p_start: Vector2,
	p_corner: Vector2,
	p_end: Vector2,
	road_type: String = "street",
	requested_radius: float = 0.0,
	arc_segments: int = DEFAULT_ARC_SEGMENTS
) -> Dictionary:
	if not ROAD_SPECS.has(road_type):
		return {"valid": false, "error": "unknown_road_type:" + road_type}

	var spec: Dictionary = ROAD_SPECS[road_type]
	var lanes: int = int(spec["lanes"])
	var lane_width: float = float(spec["lane_width"])
	var half_width: float = float(lanes) * lane_width * 0.5
	var min_radius: float = maxf(float(spec["min_radius"]), half_width + MIN_INNER_CLEARANCE_M)
	var segs: int = clampi(arc_segments, 2, MAX_ARC_SEGMENTS)

	var v_in: Vector2 = p_corner - p_start
	var v_out: Vector2 = p_end - p_corner
	var len_in: float = v_in.length()
	var len_out: float = v_out.length()
	if len_in < EPSILON or len_out < EPSILON:
		return {"valid": false, "error": "zero_length_segment"}

	var d_in: Vector2 = v_in / len_in
	var d_out: Vector2 = v_out / len_out
	var dot_val: float = clampf(d_in.dot(d_out), -1.0, 1.0)
	var cross_val: float = d_in.cross(d_out)
	var turn_angle: float = acos(dot_val)

	if turn_angle > MAX_TURN_ANGLE_RAD:
		return {"valid": false, "error": "hairpin_too_sharp"}

	if turn_angle < MIN_TURN_ANGLE_RAD:
		var straight_center: PackedVector2Array = PackedVector2Array([p_start, p_corner, p_end])
		var left_n: Vector2 = _left_normal(d_in)
		var straight_lanes: Array[Dictionary] = []
		for i: int in range(lanes):
			var off_l: float = half_width - float(i) * lane_width
			var off_r: float = half_width - float(i + 1) * lane_width
			var l_pts: PackedVector2Array = PackedVector2Array()
			var r_pts: PackedVector2Array = PackedVector2Array()
			for p: Vector2 in straight_center:
				l_pts.append(p + left_n * off_l)
				r_pts.append(p + left_n * off_r)
			straight_lanes.append({"lane_index": i, "left": l_pts, "right": r_pts})
		return {
			"valid": true,
			"is_straight": true,
			"road_type": road_type,
			"lanes": lanes,
			"lane_width": lane_width,
			"radius": 0.0,
			"min_radius": min_radius,
			"turn_angle_rad": 0.0,
			"turn_sign": 0,
			"tangent_length": 0.0,
			"clamped_by_length": false,
			"centerline": straight_center,
			"lane_edges": straight_lanes,
		}

	var turn_sign: int = 1 if cross_val > 0.0 else -1
	var tan_half: float = tan(turn_angle * 0.5)
	if tan_half < EPSILON:
		return {"valid": false, "error": "degenerate_angle"}

	var radius: float = maxf(min_radius, requested_radius) if requested_radius > 0.0 else min_radius
	var max_tangent: float = minf(len_in, len_out)
	var max_radius_by_len: float = max_tangent / tan_half
	var clamped_by_length: bool = false

	if max_radius_by_len < half_width + MIN_INNER_CLEARANCE_M:
		return {"valid": false, "error": "segments_too_short_for_road_width"}

	if radius > max_radius_by_len:
		radius = max_radius_by_len
		clamped_by_length = true

	if radius < min_radius - EPSILON:
		return {"valid": false, "error": "segments_too_short_for_min_radius"}

	var tangent_len: float = radius * tan_half
	var t_in: Vector2 = p_corner - d_in * tangent_len
	var t_out: Vector2 = p_corner + d_out * tangent_len

	var n_in: Vector2 = _left_normal(d_in)
	if turn_sign < 0:
		n_in = -n_in
	var center: Vector2 = t_in + n_in * radius

	var start_ang: float = atan2(t_in.y - center.y, t_in.x - center.x)
	var sweep: float = float(turn_sign) * turn_angle

	var centerline: PackedVector2Array = PackedVector2Array()
	if (t_in - p_start).length() > EPSILON:
		centerline.append(p_start)
	for k: int in range(segs + 1):
		var ang: float = start_ang + sweep * (float(k) / float(segs))
		centerline.append(Vector2(center.x + cos(ang) * radius, center.y + sin(ang) * radius))
	if (p_end - t_out).length() > EPSILON:
		centerline.append(p_end)

	var lane_edges: Array[Dictionary] = []
	var ln_in: Vector2 = _left_normal(d_in)
	var ln_out: Vector2 = _left_normal(d_out)
	for i: int in range(lanes):
		var off_l: float = half_width - float(i) * lane_width
		var off_r: float = half_width - float(i + 1) * lane_width
		lane_edges.append({
			"lane_index": i,
			"left": _build_offset_curve(p_start, p_end, t_in, t_out, ln_in, ln_out, center, start_ang, sweep, radius, turn_sign, off_l, segs),
			"right": _build_offset_curve(p_start, p_end, t_in, t_out, ln_in, ln_out, center, start_ang, sweep, radius, turn_sign, off_r, segs),
		})

	return {
		"valid": true,
		"is_straight": false,
		"road_type": road_type,
		"lanes": lanes,
		"lane_width": lane_width,
		"radius": radius,
		"min_radius": min_radius,
		"turn_angle_rad": turn_angle,
		"turn_sign": turn_sign,
		"tangent_length": tangent_len,
		"clamped_by_length": clamped_by_length,
		"center": center,
		"centerline": centerline,
		"lane_edges": lane_edges,
	}


static func _build_offset_curve(
	p_start: Vector2,
	p_end: Vector2,
	t_in: Vector2,
	t_out: Vector2,
	ln_in: Vector2,
	ln_out: Vector2,
	center: Vector2,
	start_ang: float,
	sweep: float,
	radius: float,
	turn_sign: int,
	offset: float,
	segs: int
) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	if (t_in - p_start).length() > EPSILON:
		pts.append(p_start + ln_in * offset)
	var arc_r: float = radius - float(turn_sign) * offset
	for k: int in range(segs + 1):
		var ang: float = start_ang + sweep * (float(k) / float(segs))
		pts.append(Vector2(center.x + cos(ang) * arc_r, center.y + sin(ang) * arc_r))
	if (p_end - t_out).length() > EPSILON:
		pts.append(p_end + ln_out * offset)
	return pts
