class_name HighwayRamp
extends RefCounted

# GDScript not run in Godot

const TILE_SIZE_M: float = 8.0
const EPSILON: float = 0.000001
const HIGHWAY_CLEARANCE_HEIGHT_M: float = 6.0
const MIN_CLEARANCE_HEIGHT_M: float = 5.0
const MAX_CLEARANCE_HEIGHT_M: float = 16.0
const MAX_CAR_SLOPE_GRADE: float = 0.08
const PREFERRED_RAMP_GRADE: float = 0.06
const MAX_VERTICAL_CURVATURE_K: float = 0.008
const HIGHWAY_HALF_WIDTH_M: float = 11.25
const SURFACE_ROAD_HALF_WIDTH_M: float = 7.0
const RAMP_LANE_WIDTH_M: float = 3.75
const RAMP_SHOULDER_WIDTH_M: float = 1.25
const RAMP_LATERAL_CLEARANCE_M: float = 5.0
const GORE_NOSE_LENGTH_M: float = 10.0
const MIN_CROSSING_ANGLE_RAD: float = deg_to_rad(45.0)
const DEFAULT_RAMP_SAMPLES: int = 24
const MAX_RAMP_SAMPLES: int = 128


static func _snap_val(v: float, step: float) -> float:
	return round(v / step) * step


static func _smoothstep_z(u: float) -> float:
	return 3.0 * u * u - 2.0 * u * u * u


static func _smoothstep_dz_du(u: float) -> float:
	return 6.0 * u * (1.0 - u)


static func _smoothstep_d2z_du2(u: float) -> float:
	return 6.0 - 12.0 * u


static func build_ramp(
	start_pos: Vector3,
	end_pos: Vector3,
	start_dir_2d: Vector2,
	end_dir_2d: Vector2,
	ramp_lanes: int = 1,
	samples: int = DEFAULT_RAMP_SAMPLES
) -> Dictionary:
	if not (start_pos.is_finite() and end_pos.is_finite() and start_dir_2d.is_finite() and end_dir_2d.is_finite()):
		return {"valid": false, "error": "non_finite_input"}
	var dx: float = end_pos.x - start_pos.x
	var dy: float = end_pos.y - start_pos.y
	var dz: float = end_pos.z - start_pos.z
	var chord_2d: float = Vector2(dx, dy).length()
	if chord_2d < EPSILON:
		return {"valid": false, "error": "zero_horizontal_length"}
	var s_len: float = start_dir_2d.length()
	var e_len: float = end_dir_2d.length()
	if s_len < EPSILON or e_len < EPSILON:
		return {"valid": false, "error": "zero_direction_vector"}

	var sd: Vector2 = start_dir_2d / s_len
	var ed: Vector2 = end_dir_2d / e_len
	var lanes: int = clampi(ramp_lanes, 1, 2)
	var segs: int = clampi(samples, 4, MAX_RAMP_SAMPLES)
	var tangent_scale: float = chord_2d * 0.65
	var m0: Vector2 = sd * tangent_scale
	var m1: Vector2 = ed * tangent_scale

	var xy_pts: PackedVector2Array = PackedVector2Array()
	var cum_s: PackedFloat64Array = PackedFloat64Array([0.0])
	for k: int in range(segs + 1):
		var t: float = float(k) / float(segs)
		var t2: float = t * t
		var t3: float = t2 * t
		var px: float = (2.0 * t3 - 3.0 * t2 + 1.0) * start_pos.x + (t3 - 2.0 * t2 + t) * m0.x + (-2.0 * t3 + 3.0 * t2) * end_pos.x + (t3 - t2) * m1.x
		var py: float = (2.0 * t3 - 3.0 * t2 + 1.0) * start_pos.y + (t3 - 2.0 * t2 + t) * m0.y + (-2.0 * t3 + 3.0 * t2) * end_pos.y + (t3 - t2) * m1.y
		xy_pts.append(Vector2(px, py))
		if k > 0:
			cum_s.append(cum_s[k - 1] + (xy_pts[k] - xy_pts[k - 1]).length())

	var horiz_len: float = cum_s[segs]
	if horiz_len < EPSILON:
		return {"valid": false, "error": "degenerate_curve"}

	var points_3d: PackedVector3Array = PackedVector3Array()
	var grades: PackedFloat64Array = PackedFloat64Array()
	var cum_3d: PackedFloat64Array = PackedFloat64Array([0.0])
	var max_grade: float = 0.0
	var max_vcurve: float = 0.0
	for k: int in range(segs + 1):
		var u: float = cum_s[k] / horiz_len
		var z: float = start_pos.z + dz * _smoothstep_z(u)
		points_3d.append(Vector3(xy_pts[k].x, xy_pts[k].y, z))
		var ag: float = absf(dz) * _smoothstep_dz_du(u) / horiz_len
		var vc: float = absf(dz) * absf(_smoothstep_d2z_du2(u)) / (horiz_len * horiz_len)
		grades.append(ag)
		if ag > max_grade:
			max_grade = ag
		if vc > max_vcurve:
			max_vcurve = vc
		if k > 0:
			var ds2d: float = cum_s[k] - cum_s[k - 1]
			var dz_step: float = points_3d[k].z - points_3d[k - 1].z
			cum_3d.append(cum_3d[k - 1] + Vector2(ds2d, dz_step).length())
			if ds2d > EPSILON:
				var sg: float = absf(dz_step) / ds2d
				if sg > max_grade:
					max_grade = sg

	var half_lane_w: float = float(lanes) * RAMP_LANE_WIDTH_M * 0.5
	var half_total_w: float = half_lane_w + RAMP_SHOULDER_WIDTH_M
	var left_edge: PackedVector3Array = PackedVector3Array()
	var right_edge: PackedVector3Array = PackedVector3Array()
	var left_shoulder: PackedVector3Array = PackedVector3Array()
	var right_shoulder: PackedVector3Array = PackedVector3Array()
	for k: int in range(segs + 1):
		var tv: Vector2 = (xy_pts[1] - xy_pts[0]) if k == 0 else ((xy_pts[segs] - xy_pts[segs - 1]) if k == segs else (xy_pts[k + 1] - xy_pts[k - 1]))
		var tl: float = tv.length()
		var n2: Vector2 = Vector2(-tv.y / tl, tv.x / tl) if tl > EPSILON else Vector2(0.0, 1.0)
		var p3: Vector3 = points_3d[k]
		left_edge.append(Vector3(p3.x + n2.x * half_lane_w, p3.y + n2.y * half_lane_w, p3.z))
		right_edge.append(Vector3(p3.x - n2.x * half_lane_w, p3.y - n2.y * half_lane_w, p3.z))
		left_shoulder.append(Vector3(p3.x + n2.x * half_total_w, p3.y + n2.y * half_total_w, p3.z))
		right_shoulder.append(Vector3(p3.x - n2.x * half_total_w, p3.y - n2.y * half_total_w, p3.z))

	return {
		"valid": true,
		"drivable": max_grade <= MAX_CAR_SLOPE_GRADE + 0.0001,
		"comfort_ok": max_vcurve <= MAX_VERTICAL_CURVATURE_K + 0.000001,
		"ramp_lanes": lanes, "shoulder_width_m": RAMP_SHOULDER_WIDTH_M,
		"horizontal_length_m": horiz_len, "length_3d_m": cum_3d[segs],
		"cum_distances_3d": cum_3d, "height_delta_m": dz,
		"avg_grade": absf(dz) / horiz_len, "max_grade": max_grade,
		"max_vertical_curvature": max_vcurve, "max_allowed_grade": MAX_CAR_SLOPE_GRADE,
		"min_required_length_m": (1.5 * absf(dz)) / MAX_CAR_SLOPE_GRADE if absf(dz) > EPSILON else 0.0,
		"points": points_3d, "grades": grades,
		"left_edge": left_edge, "right_edge": right_edge,
		"left_shoulder": left_shoulder, "right_shoulder": right_shoulder,
	}


static func sample_ramp(ramp: Dictionary, distance_3d_m: float) -> Dictionary:
	if not bool(ramp.get("valid", false)):
		return {"valid": false, "error": "invalid_ramp"}
	var pts: PackedVector3Array = ramp["points"]
	var cum: PackedFloat64Array = ramp["cum_distances_3d"]
	var gr: PackedFloat64Array = ramp["grades"]
	var total: float = cum[cum.size() - 1]
	var d: float = clampf(distance_3d_m, 0.0, total)
	for i: int in range(cum.size() - 1):
		if d <= cum[i + 1] + EPSILON or i == cum.size() - 2:
			var seg: float = maxf(EPSILON, cum[i + 1] - cum[i])
			var t: float = clampf((d - cum[i]) / seg, 0.0, 1.0)
			var dv: Vector3 = pts[i + 1] - pts[i]
			return {
				"valid": true, "distance_m": d, "position": pts[i].lerp(pts[i + 1], t),
				"tangent": dv.normalized() if dv.length() > EPSILON else Vector3.RIGHT,
				"grade": lerpf(gr[i], gr[i + 1], t),
			}
	return {"valid": false, "error": "sample_failed"}


static func _jpt(center: Vector2, uh: Vector2, ur: Vector2, along_h: float, along_r: float, z: float) -> Vector3:
	return Vector3(center.x + uh.x * along_h + ur.x * along_r, center.y + uh.y * along_h + ur.y * along_r, z)


static func build_diamond_junction(
	center_2d: Vector2,
	highway_angle_rad: float = 0.0,
	road_angle_rad: float = PI * 0.5,
	highway_height_m: float = HIGHWAY_CLEARANCE_HEIGHT_M,
	ground_height_m: float = 0.0,
	ramp_lanes: int = 1,
	right_hand_traffic: bool = true,
	snap_to_grid: bool = true
) -> Dictionary:
	if not (center_2d.is_finite() and is_finite(highway_angle_rad) and is_finite(road_angle_rad) and is_finite(highway_height_m) and is_finite(ground_height_m)):
		return {"valid": false, "error": "non_finite_input"}
	var clearance: float = highway_height_m - ground_height_m
	if clearance < MIN_CLEARANCE_HEIGHT_M - EPSILON:
		return {"valid": false, "error": "insufficient_clearance"}
	if clearance > MAX_CLEARANCE_HEIGHT_M + EPSILON:
		return {"valid": false, "error": "excessive_height"}

	var uh: Vector2 = Vector2(cos(highway_angle_rad), sin(highway_angle_rad))
	var ur: Vector2 = Vector2(cos(road_angle_rad), sin(road_angle_rad))
	var cross_ang: float = acos(clampf(absf(uh.dot(ur)), -1.0, 1.0))
	if cross_ang < MIN_CROSSING_ANGLE_RAD - EPSILON:
		return {"valid": false, "error": "crossing_angle_too_shallow"}

	var center: Vector2 = Vector2(_snap_val(center_2d.x, TILE_SIZE_M), _snap_val(center_2d.y, TILE_SIZE_M)) if snap_to_grid else center_2d
	var lanes: int = clampi(ramp_lanes, 1, 2)
	var skew_factor: float = 1.0 / maxf(0.7, sin(cross_ang))
	var req_ramp_len: float = (1.5 * clearance) / PREFERRED_RAMP_GRADE
	var ramp_run_along_hw: float = ceil((req_ramp_len + SURFACE_ROAD_HALF_WIDTH_M * skew_factor + 4.0) / TILE_SIZE_M) * TILE_SIZE_M
	var ramp_terminal_offset: float = ceil((HIGHWAY_HALF_WIDTH_M + RAMP_LATERAL_CLEARANCE_M) / TILE_SIZE_M) * TILE_SIZE_M
	var nh: Vector2 = Vector2(-uh.y, uh.x)
	var side_sign: float = -1.0 if right_hand_traffic else 1.0
	if ur.dot(nh) < 0.0:
		ur = -ur
	var gore_lat: float = HIGHWAY_HALF_WIDTH_M - float(lanes) * RAMP_LANE_WIDTH_M * 0.5
	var term_hw_offset: float = SURFACE_ROAD_HALF_WIDTH_M * skew_factor + 2.0

	var defs: Array[Dictionary] = [
		{"name": "off_ramp_pos", "p0": _jpt(center, uh, ur, -ramp_run_along_hw, side_sign * gore_lat, highway_height_m), "p1": _jpt(center, uh, ur, -term_hw_offset, side_sign * ramp_terminal_offset, ground_height_m), "d": uh},
		{"name": "on_ramp_pos", "p0": _jpt(center, uh, ur, term_hw_offset, side_sign * ramp_terminal_offset, ground_height_m), "p1": _jpt(center, uh, ur, ramp_run_along_hw, side_sign * gore_lat, highway_height_m), "d": uh},
		{"name": "off_ramp_neg", "p0": _jpt(center, uh, ur, ramp_run_along_hw, -side_sign * gore_lat, highway_height_m), "p1": _jpt(center, uh, ur, term_hw_offset, -side_sign * ramp_terminal_offset, ground_height_m), "d": -uh},
		{"name": "on_ramp_neg", "p0": _jpt(center, uh, ur, -term_hw_offset, -side_sign * ramp_terminal_offset, ground_height_m), "p1": _jpt(center, uh, ur, -ramp_run_along_hw, -side_sign * gore_lat, highway_height_m), "d": -uh},
	]

	var ramps: Array[Dictionary] = []
	var gore_noses: Array[Dictionary] = []
	var all_drivable: bool = true
	var all_comfort_ok: bool = true
	var worst_grade: float = 0.0
	for d: Dictionary in defs:
		var rname: String = str(d["name"])
		var dvec: Vector2 = d["d"]
		var r: Dictionary = build_ramp(d["p0"] as Vector3, d["p1"] as Vector3, dvec, dvec, lanes)
		r["name"] = rname
		if not bool(r["valid"]) or not bool(r["drivable"]):
			all_drivable = false
		if not bool(r.get("comfort_ok", false)):
			all_comfort_ok = false
		if bool(r["valid"]) and float(r["max_grade"]) > worst_grade:
			worst_grade = float(r["max_grade"])
		ramps.append(r)
		var is_off: bool = rname.contains("off_ramp")
		var anchor: Vector3 = (d["p0"] if is_off else d["p1"]) as Vector3
		var sgn_dir: float = 1.0 if is_off else -1.0
		var lat_s: float = side_sign if rname.contains("_pos") else -side_sign
		gore_noses.append({
			"ramp_name": rname, "tip": anchor,
			"base_inner": anchor + Vector3(dvec.x * sgn_dir * GORE_NOSE_LENGTH_M, dvec.y * sgn_dir * GORE_NOSE_LENGTH_M, 0.0),
			"base_outer": anchor + Vector3(dvec.x * sgn_dir * GORE_NOSE_LENGTH_M + ur.x * lat_s * 2.2, dvec.y * sgn_dir * GORE_NOSE_LENGTH_M + ur.y * lat_s * 2.2, 0.0),
		})

	return {
		"valid": true, "all_drivable": all_drivable, "all_comfort_ok": all_comfort_ok,
		"center": center, "clearance_m": clearance, "highway_height_m": highway_height_m,
		"ground_height_m": ground_height_m, "crossing_angle_rad": cross_ang,
		"skew_factor": skew_factor, "worst_ramp_grade": worst_grade, "ramp_lanes": lanes,
		"footprint_along_hw_m": 2.0 * (ramp_run_along_hw + TILE_SIZE_M),
		"footprint_along_road_m": 2.0 * (ramp_terminal_offset + 2.0 * TILE_SIZE_M),
		"right_hand_traffic": right_hand_traffic, "gore_noses": gore_noses, "ramps": ramps,
	}
