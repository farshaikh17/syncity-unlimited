class_name YardLayout
extends RefCounted

# H4. YardLayout (improved) — Deterministic Non-Overlapping Yard Zone,
# Parking Slot, and Prop Generator for Syncity Unlimited.
# GDScript not run in Godot (translated 1-to-1 from verified Python module).

const TILE_SIZE_M: float = 8.0
const MIN_PLOT_SIDE_M: float = 4.0
const MAX_PLOT_SIDE_M: float = 256.0
const DRIVEWAY_WIDTH_M: float = 3.2
const WALKWAY_WIDTH_M: float = 1.6
const PARKING_BAY_W_M: float = 2.6
const PARKING_BAY_D_M: float = 5.0
const MIN_YARD_STRIP_M: float = 1.0
const MIN_FEATURE_SPACING_M: float = 1.1
const MAX_FEATURES_PER_PLOT: int = 64
const MAX_PARKING_SLOTS_PER_PLOT: int = 40
const MASK32: int = 0xFFFFFFFF

const VALID_KINDS: Array[String] = ["homes", "shops", "offices", "industry", "service"]
const VALID_CORNER_SIDES: Array[String] = ["none", "left", "right"]

const PAVED_ZONE_KINDS: Array[String] = [
	"forecourt_paving", "service_apron", "front_walkway", "stone_driveway",
	"paved_driveway", "gravel_driveway", "parking_lot", "service_drive",
	"side_path", "gravel_strip", "terrace", "patio", "courtyard_paving",
	"loading_yard", "corner_apron",
]
const GREEN_ZONE_KINDS: Array[String] = [
	"flower_bed", "shrub_strip", "hedge_strip", "garden_bed",
	"veggie_patch", "courtyard_garden", "corner_lawn_strip",
]
const NO_PROP_ZONE_KINDS: Array[String] = [
	"front_walkway", "stone_driveway", "paved_driveway", "gravel_driveway",
	"service_drive", "parking_lot", "swimming_pool", "loading_yard",
]


static func det_hash(a: int, b: int, c: int, seed_val: int) -> int:
	var x: int = (seed_val & MASK32) ^ 0x9E3779B9
	x = ((x ^ (a & MASK32)) * 0x85EBCA6B) & MASK32
	x = ((x ^ (x >> 13)) ^ (b & MASK32)) & MASK32
	x = (x * 0xC2B2AE35) & MASK32
	x = ((x ^ (x >> 16)) ^ (c & MASK32)) & MASK32
	x = ((x ^ (x >> 15)) * 0x2C1B3C6D) & MASK32
	x = (x ^ (x >> 12)) & MASK32
	return x


static func hash_unit(a: int, b: int, c: int, seed_val: int) -> float:
	return float(det_hash(a, b, c, seed_val) & 0xFFFFFF) / 16777216.0


static func _rects_overlap(
	ax: float, ay: float, aw: float, ad: float,
	bx: float, by: float, bw: float, bd: float
) -> bool:
	return (ax < bx + bw - 0.00001) and (ax + aw > bx + 0.00001) and (ay < by + bd - 0.00001) and (ay + ad > by + 0.00001)


static func _try_add_zone(
	zones: Array[Dictionary],
	pw: float, pd: float,
	bx: float, by: float, bw: float, bd: float,
	z_kind: String, x: float, y: float, w: float, d: float
) -> bool:
	if w < 0.6 or d < 0.6:
		return false
	var x0: float = clampf(x, 0.0, pw)
	var y0: float = clampf(y, 0.0, pd)
	var x1: float = clampf(x + w, 0.0, pw)
	var y1: float = clampf(y + d, 0.0, pd)
	var rw: float = x1 - x0
	var rd: float = y1 - y0
	if rw < 0.6 or rd < 0.6:
		return false
	if _rects_overlap(x0, y0, rw, rd, bx, by, bw, bd):
		return false
	for z: Dictionary in zones:
		if _rects_overlap(x0, y0, rw, rd, float(z["x"]), float(z["y"]), float(z["w"]), float(z["d"])):
			return false
	zones.append({
		"kind": z_kind,
		"x": snappedf(x0, 0.01),
		"y": snappedf(y0, 0.01),
		"w": snappedf(rw, 0.01),
		"d": snappedf(rd, 0.01),
	})
	return true


static func _try_add_feature(
	features: Array[Dictionary],
	zones: Array[Dictionary],
	pw: float, pd: float,
	bx: float, by: float, bw: float, bd: float,
	f_kind: String, x: float, y: float
) -> bool:
	if features.size() >= MAX_FEATURES_PER_PLOT:
		return false
	if x < 0.4 or x > pw - 0.4 or y < 0.4 or y > pd - 0.4:
		return false
	if _rects_overlap(x - 0.3, y - 0.3, 0.6, 0.6, bx, by, bw, bd):
		return false
	for z: Dictionary in zones:
		if NO_PROP_ZONE_KINDS.has(str(z["kind"])):
			if _rects_overlap(x - 0.3, y - 0.3, 0.6, 0.6, float(z["x"]), float(z["y"]), float(z["w"]), float(z["d"])):
				return false
	for f: Dictionary in features:
		if Vector2(x, y).distance_to(Vector2(float(f["x"]), float(f["y"]))) < MIN_FEATURE_SPACING_M:
			return false
	features.append({"kind": f_kind, "x": snappedf(x, 0.01), "y": snappedf(y, 0.01)})
	return true


static func _try_add_parking_slot(parking_slots: Array[Dictionary], x: float, y: float, facing_deg: float) -> void:
	if parking_slots.size() < MAX_PARKING_SLOTS_PER_PLOT:
		parking_slots.append({
			"x": snappedf(x, 0.01),
			"y": snappedf(y, 0.01),
			"facing_deg": facing_deg,
		})


static func generate_yard_layout(
	plot_id: int,
	plot_w_m: float,
	plot_d_m: float,
	bldg_x: float,
	bldg_y: float,
	bldg_w: float,
	bldg_d: float,
	kind: String,
	density: int,
	wealth: int,
	seed_val: int = 0,
	corner_road_side: String = "none"
) -> Dictionary:
	var empty: Dictionary = {
		"valid": false,
		"plot_id": plot_id,
		"base_ground": "none",
		"border_style": "none",
		"corner_road_side": "none",
		"zones": [],
		"features": [],
		"parking_slots": [],
		"parking_bays": 0,
		"yard_area_sqm": 0.0,
		"paved_ratio": 0.0,
		"green_ratio": 0.0,
	}
	if not VALID_KINDS.has(kind):
		return empty
	if not (is_finite(plot_w_m) and is_finite(plot_d_m) and is_finite(bldg_x) and is_finite(bldg_y) and is_finite(bldg_w) and is_finite(bldg_d)):
		return empty
	if plot_w_m < MIN_PLOT_SIDE_M or plot_d_m < MIN_PLOT_SIDE_M or bldg_w <= 0.0 or bldg_d <= 0.0:
		return empty

	var pw: float = minf(plot_w_m, MAX_PLOT_SIDE_M)
	var pd: float = minf(plot_d_m, MAX_PLOT_SIDE_M)
	var bx: float = clampf(bldg_x, 0.0, pw - 0.5)
	var by: float = clampf(bldg_y, 0.0, pd - 0.5)
	var bw: float = minf(bldg_w, pw - bx)
	var bd: float = minf(bldg_d, pd - by)
	if bw <= 0.0 or bd <= 0.0:
		return empty

	var dens: int = clampi(density, 0, 2)
	var wlth: int = clampi(wealth, 0, 2)
	var corner_side: String = corner_road_side if VALID_CORNER_SIDES.has(corner_road_side) else "none"

	var base_ground: String = "lawn"
	var border_style: String = "none"
	if kind == "industry":
		base_ground = "asphalt" if dens >= 1 else "gravel"
		border_style = "chain_link_fence"
	elif kind == "shops":
		base_ground = "stone_paving" if wlth == 2 else "concrete_paving"
		border_style = "low_wall" if wlth >= 1 else "none"
	elif kind == "offices":
		base_ground = "stone_paving" if wlth == 2 else ("concrete_paving" if dens >= 1 else "managed_lawn")
		border_style = "clipped_hedge" if wlth >= 1 else "low_wall"
	elif kind == "service":
		base_ground = "concrete_paving" if dens >= 1 else "managed_lawn"
		border_style = "low_fence"
	else:
		if dens == 0:
			base_ground = "manicured_lawn" if wlth == 2 else ("lawn" if wlth == 1 else "patchy_grass")
			border_style = "ornamental_hedge" if wlth == 2 else ("wooden_fence" if wlth == 1 else "simple_fence")
		elif dens == 1:
			base_ground = "courtyard_stone" if wlth == 2 else ("lawn_and_paving" if wlth == 1 else "concrete_yard")
			border_style = "low_hedge" if wlth >= 1 else "low_wall"
		else:
			base_ground = "stone_plaza" if wlth == 2 else ("concrete_plaza" if wlth == 1 else "asphalt_court")
			border_style = "planter_border" if wlth == 2 else ("low_wall" if wlth == 1 else "chain_link_fence")

	var zones: Array[Dictionary] = []
	var features: Array[Dictionary] = []
	var parking_slots: Array[Dictionary] = []

	var front_d: float = by
	var back_d: float = pd - (by + bd)
	var left_w: float = bx
	var right_w: float = pw - (bx + bw)
	var door_x: float = bx + bw * (0.35 + 0.30 * hash_unit(plot_id, 11, 17, seed_val))

	var drive_side_left: bool = left_w >= right_w
	if corner_side == "left" and right_w >= DRIVEWAY_WIDTH_M:
		drive_side_left = false
	elif corner_side == "right" and left_w >= DRIVEWAY_WIDTH_M:
		drive_side_left = true

	var wide_side: float = left_w if drive_side_left else right_w
	var wide_x0: float = 0.0 if drive_side_left else (bx + bw)
	var narrow_side: float = right_w if drive_side_left else left_w
	var narrow_x0: float = (bx + bw) if drive_side_left else 0.0

	var front_x_min: float = 0.0
	var front_x_max: float = pw
	var side_placed_full_height: bool = false

	if kind == "homes" and dens == 0 and wide_side >= DRIVEWAY_WIDTH_M:
		var dw: float = minf(DRIVEWAY_WIDTH_M + (0.8 if wlth == 2 else 0.0), wide_side - 0.2)
		var dx: float = wide_x0 + (0.1 if drive_side_left else wide_side - dw - 0.1)
		var drive_kind: String = "stone_driveway" if wlth == 2 else ("paved_driveway" if wlth == 1 else "gravel_driveway")
		var drive_len: float = minf(pd - 0.4, by + bd)
		if _try_add_zone(zones, pw, pd, bx, by, bw, bd, drive_kind, dx, 0.0, dw, drive_len):
			side_placed_full_height = true
			if drive_side_left:
				front_x_min = dx + dw + 0.1
			else:
				front_x_max = dx - 0.1
			var n_slots: int = 1 if (wlth == 0 or drive_len < 10.5) else 2
			for s_i: int in range(n_slots):
				var sy: float = minf(drive_len - 2.6, 2.8 + float(s_i) * (PARKING_BAY_D_M + 0.4))
				if sy >= 2.0:
					_try_add_parking_slot(parking_slots, dx + dw * 0.5, sy, 90.0)

	var front_span: float = front_x_max - front_x_min
	if front_d >= MIN_YARD_STRIP_M and front_span >= 1.2:
		if kind == "shops" or kind == "offices" or kind == "service":
			_try_add_zone(zones, pw, pd, bx, by, bw, bd, "forecourt_paving", front_x_min, 0.0, front_span, front_d)
			if wlth >= 1 or kind == "service":
				var n_planters: int = mini(4, maxi(1, int(front_span / 7.0)))
				for i: int in range(n_planters):
					var px: float = front_x_min + (front_span / float(n_planters + 1)) * float(i + 1)
					if absf(px - door_x) > 1.8:
						_try_add_feature(features, zones, pw, pd, bx, by, bw, bd, "planter" if kind != "service" else "shrub", px, minf(front_d * 0.5, 1.2))
			if kind == "shops" and wlth == 2 and front_d >= 3.0:
				_try_add_feature(features, zones, pw, pd, bx, by, bw, bd, "cafe_table", maxf(front_x_min + 1.2, door_x - 2.6), front_d * 0.55)
		elif kind == "industry":
			_try_add_zone(zones, pw, pd, bx, by, bw, bd, "service_apron", front_x_min, 0.0, front_span, front_d)
			if front_d >= 2.5:
				_try_add_feature(features, zones, pw, pd, bx, by, bw, bd, "bollard", maxf(front_x_min + 1.0, door_x - 2.0), 1.0)
				_try_add_feature(features, zones, pw, pd, bx, by, bw, bd, "bollard", minf(front_x_max - 1.0, door_x + 2.0), 1.0)
		else:
			var walk_w: float = minf(WALKWAY_WIDTH_M + (0.6 if wlth == 2 else 0.0), maxf(0.8, front_span * 0.3))
			var wx0: float = clampf(door_x - walk_w * 0.5, front_x_min + 0.1, front_x_max - walk_w - 0.1)
			_try_add_zone(zones, pw, pd, bx, by, bw, bd, "front_walkway", wx0, 0.0, walk_w, front_d)
			if front_d >= 2.2:
				var bed_kind: String = "flower_bed" if wlth >= 1 else "shrub_strip"
				var left_bed_w: float = wx0 - front_x_min - 0.8
				if left_bed_w >= 1.2:
					_try_add_zone(zones, pw, pd, bx, by, bw, bd, bed_kind, front_x_min + 0.4, 0.5, left_bed_w, minf(front_d - 0.9, 2.6))
				var right_bed_w: float = front_x_max - (wx0 + walk_w) - 0.8
				if right_bed_w >= 1.2:
					_try_add_zone(zones, pw, pd, bx, by, bw, bd, bed_kind, wx0 + walk_w + 0.4, 0.5, right_bed_w, minf(front_d - 0.9, 2.6))
			if dens == 0 and wlth >= 1 and front_d >= 3.0:
				var tx: float = (front_x_min + 1.4) if (wx0 > (front_x_min + front_x_max) * 0.5) else (front_x_max - 1.4)
				_try_add_feature(features, zones, pw, pd, bx, by, bw, bd, "front_tree", tx, front_d * 0.5)

	var side_y0: float = front_d
	var side_h: float = bd
	if not side_placed_full_height and side_h >= 1.0:
		if (drive_side_left and corner_side == "left") or ((not drive_side_left) and corner_side == "right"):
			if wide_side >= MIN_YARD_STRIP_M:
				var c_kind: String = "corner_apron" if (kind == "shops" or kind == "offices" or kind == "service") else "corner_lawn_strip"
				_try_add_zone(zones, pw, pd, bx, by, bw, bd, c_kind, wide_x0 + 0.1, side_y0, wide_side - 0.2, side_h)
				if wlth >= 1 and side_h >= 4.0:
					_try_add_feature(features, zones, pw, pd, bx, by, bw, bd, "street_tree", wide_x0 + wide_side * 0.5, side_y0 + side_h * 0.5)
		elif wide_side >= DRIVEWAY_WIDTH_M:
			if wide_side >= PARKING_BAY_D_M + 0.4 and side_h >= PARKING_BAY_W_M * 1.5:
				if _try_add_zone(zones, pw, pd, bx, by, bw, bd, "parking_lot", wide_x0 + 0.2, side_y0, wide_side - 0.4, side_h):
					var n_bays: int = maxi(1, int(floor((side_h - 0.4) / PARKING_BAY_W_M)))
					var facing: float = 0.0 if drive_side_left else 180.0
					for bi: int in range(n_bays):
						_try_add_parking_slot(parking_slots, wide_x0 + wide_side * 0.5, side_y0 + 0.2 + (float(bi) + 0.5) * PARKING_BAY_W_M, facing)
			else:
				if _try_add_zone(zones, pw, pd, bx, by, bw, bd, "service_drive", wide_x0 + 0.2, side_y0, wide_side - 0.4, side_h):
					if side_h >= PARKING_BAY_D_M:
						_try_add_parking_slot(parking_slots, wide_x0 + wide_side * 0.5, side_y0 + side_h * 0.5, 90.0)
		elif wide_side >= MIN_YARD_STRIP_M:
			_try_add_zone(zones, pw, pd, bx, by, bw, bd, "side_path" if kind != "industry" else "gravel_strip", wide_x0 + 0.1, side_y0, wide_side - 0.2, side_h)

	if narrow_side >= MIN_YARD_STRIP_M and side_h >= 1.0:
		var is_narrow_corner: bool = ((not drive_side_left) and corner_side == "left") or (drive_side_left and corner_side == "right")
		if is_narrow_corner:
			var c_kind2: String = "corner_apron" if (kind == "shops" or kind == "offices" or kind == "service") else "corner_lawn_strip"
			_try_add_zone(zones, pw, pd, bx, by, bw, bd, c_kind2, narrow_x0 + 0.1, side_y0, narrow_side - 0.2, side_h)
		elif kind == "industry":
			_try_add_zone(zones, pw, pd, bx, by, bw, bd, "storage_strip", narrow_x0 + 0.1, side_y0, narrow_side - 0.2, side_h)
		else:
			_try_add_zone(zones, pw, pd, bx, by, bw, bd, "hedge_strip" if wlth >= 1 else "utility_strip", narrow_x0 + 0.1, side_y0, narrow_side - 0.2, side_h)

	if back_d >= MIN_YARD_STRIP_M:
		var back_y0: float = by + bd
		if kind == "homes":
			if dens == 0:
				var patio_w: float = minf(bw * 0.7, maxf(2.4, pw - 2.0))
				var patio_d: float = minf(back_d * 0.42, 3.4)
				var patio_x: float = clampf(bx + (bw - patio_w) * 0.5, 0.5, pw - patio_w - 0.5)
				_try_add_zone(zones, pw, pd, bx, by, bw, bd, "terrace" if wlth == 2 else "patio", patio_x, back_y0 + 0.2, patio_w, patio_d)
				var rem_y0: float = back_y0 + patio_d + 0.8
				var rem_d: float = pd - rem_y0 - 0.5
				if wlth == 2 and rem_d >= 3.2 and pw >= 10.0:
					_try_add_zone(zones, pw, pd, bx, by, bw, bd, "swimming_pool", maxf(1.0, bx + 0.6), rem_y0, minf(6.5, pw - 2.2), minf(3.8, rem_d))
				elif wlth == 0 and rem_d >= 1.6:
					_try_add_zone(zones, pw, pd, bx, by, bw, bd, "veggie_patch", 0.8, rem_y0, minf(4.0, pw * 0.38), minf(2.4, rem_d))
					_try_add_feature(features, zones, pw, pd, bx, by, bw, bd, "utility_shed", pw - 1.4, pd - 1.4)
				elif rem_d >= 1.2:
					_try_add_zone(zones, pw, pd, bx, by, bw, bd, "garden_bed", 0.8, pd - minf(2.0, rem_d) - 0.4, maxf(2.0, pw - 1.6), minf(1.8, rem_d))
			else:
				if back_d >= PARKING_BAY_D_M + 1.0 and wlth < 2:
					if _try_add_zone(zones, pw, pd, bx, by, bw, bd, "parking_lot", 0.5, back_y0 + 0.4, pw - 1.0, back_d - 0.8):
						var n_bays: int = maxi(1, int(floor((pw - 1.4) / PARKING_BAY_W_M)))
						for bi: int in range(n_bays):
							_try_add_parking_slot(parking_slots, 0.7 + (float(bi) + 0.5) * PARKING_BAY_W_M, back_y0 + back_d * 0.5, 270.0)
				else:
					_try_add_zone(zones, pw, pd, bx, by, bw, bd, "courtyard_garden" if wlth >= 1 else "courtyard_paving", 0.6, back_y0 + 0.4, pw - 1.2, back_d - 0.8)
					_try_add_feature(features, zones, pw, pd, bx, by, bw, bd, "bench", pw * 0.35, back_y0 + back_d * 0.5)
					_try_add_feature(features, zones, pw, pd, bx, by, bw, bd, "bench", pw * 0.65, back_y0 + back_d * 0.5)
		elif kind == "industry":
			_try_add_zone(zones, pw, pd, bx, by, bw, bd, "loading_yard", 0.4, back_y0 + 0.2, pw - 0.8, back_d - 0.6)
		else:
			if back_d >= PARKING_BAY_D_M + 0.8:
				if _try_add_zone(zones, pw, pd, bx, by, bw, bd, "parking_lot", 0.5, back_y0 + 0.4, pw - 1.0, back_d - 0.8):
					var n_bays: int = maxi(1, int(floor((pw - 1.4) / PARKING_BAY_W_M)))
					for bi: int in range(n_bays):
						_try_add_parking_slot(parking_slots, 0.7 + (float(bi) + 0.5) * PARKING_BAY_W_M, back_y0 + back_d * 0.5, 270.0)
			else:
				_try_add_zone(zones, pw, pd, bx, by, bw, bd, "service_apron", 0.5, back_y0 + 0.2, pw - 1.0, back_d - 0.4)

	var yard_area_sqm: float = maxf(0.0, pw * pd - bw * bd)
	var paved_area: float = 0.0
	var green_area: float = 0.0
	var covered_area: float = 0.0
	for z: Dictionary in zones:
		var za: float = float(z["w"]) * float(z["d"])
		covered_area += za
		var zk: String = str(z["kind"])
		if PAVED_ZONE_KINDS.has(zk):
			paved_area += za
		elif GREEN_ZONE_KINDS.has(zk):
			green_area += za
	var rem_area: float = maxf(0.0, yard_area_sqm - covered_area)
	if base_ground.contains("lawn") or base_ground.contains("grass"):
		green_area += rem_area
	elif base_ground.contains("paving") or base_ground.contains("asphalt") or base_ground.contains("plaza") or base_ground.contains("concrete") or base_ground.contains("gravel"):
		paved_area += rem_area

	var paved_ratio: float = snappedf(minf(1.0, paved_area / yard_area_sqm), 0.0001) if yard_area_sqm > 0.000001 else 0.0
	var green_ratio: float = snappedf(minf(1.0, green_area / yard_area_sqm), 0.0001) if yard_area_sqm > 0.000001 else 0.0

	return {
		"valid": true,
		"plot_id": plot_id,
		"base_ground": base_ground,
		"border_style": border_style,
		"corner_road_side": corner_side,
		"zones": zones,
		"features": features,
		"parking_slots": parking_slots,
		"parking_bays": parking_slots.size(),
		"yard_area_sqm": snappedf(yard_area_sqm, 0.01),
		"paved_ratio": paved_ratio,
		"green_ratio": green_ratio,
	}
