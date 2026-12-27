class_name RoofLayout
extends RefCounted

# GDScript not run in Godot
# Syncity Unlimited - Worker H Job 5: RoofLayout
# Pure deterministic flat-roof prop placer by building kind, age, and wealth. 1 tile = 8.0 m.

const TILE_SIZE_M: float = 8.0
const MIN_ROOF_SIDE_M: float = 5.0
const MAX_ROOF_SIDE_M: float = 128.0
const PARAPET_MARGIN_M: float = 1.0
const MIN_ITEM_GAP_M: float = 0.8
const MAX_ITEMS_PER_ROOF: int = 48
const OLD_BUILDING_AGE_Y: int = 30
const MODERN_BUILDING_AGE_Y: int = 20
const MASK32: int = 0xFFFFFFFF

const ITEM_SIZES: Dictionary = {
	"stair_house": Vector2(3.6, 4.4),
	"water_tank": Vector2(2.8, 2.8),
	"air_unit": Vector2(2.2, 1.6),
	"industrial_vent": Vector2(3.0, 2.4),
	"roof_garden": Vector2(5.0, 3.6),
	"solar_panel_row": Vector2(3.6, 1.8),
}

const VALID_KINDS: Array[String] = ["homes", "shops", "offices", "industry", "service"]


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


static func _rects_overlap(a: Rect2, b: Rect2, gap: float) -> bool:
	return (a.position.x - gap < b.position.x + b.size.x) and (a.position.x + a.size.x + gap > b.position.x) and (a.position.y - gap < b.position.y + b.size.y) and (a.position.y + a.size.y + gap > b.position.y)


static func _try_place(
	items: Array[Dictionary],
	occupied: Array[Rect2],
	item_kind: String,
	r: Rect2,
	rw: float,
	rd: float
) -> bool:
	if items.size() >= MAX_ITEMS_PER_ROOF:
		return false
	if r.position.x < PARAPET_MARGIN_M - 0.000001 or r.position.y < PARAPET_MARGIN_M - 0.000001:
		return false
	if r.position.x + r.size.x > rw - PARAPET_MARGIN_M + 0.000001 or r.position.y + r.size.y > rd - PARAPET_MARGIN_M + 0.000001:
		return false
	for o: Rect2 in occupied:
		if _rects_overlap(r, o, MIN_ITEM_GAP_M):
			return false
	occupied.append(r)
	items.append({
		"kind": item_kind,
		"x": snappedf(r.position.x, 0.01),
		"y": snappedf(r.position.y, 0.01),
		"w": snappedf(r.size.x, 0.01),
		"d": snappedf(r.size.y, 0.01),
	})
	return true


static func _place_with_probes(
	items: Array[Dictionary],
	occupied: Array[Rect2],
	bldg_id: int,
	item_kind: String,
	size_m: Vector2,
	rw: float,
	rd: float,
	tag: int,
	seed_val: int,
	max_tries: int = 12
) -> bool:
	var max_x: float = rw - PARAPET_MARGIN_M - size_m.x
	var max_y: float = rd - PARAPET_MARGIN_M - size_m.y
	if max_x < PARAPET_MARGIN_M or max_y < PARAPET_MARGIN_M:
		return false
	for t: int in range(max_tries):
		var px: float = PARAPET_MARGIN_M + (max_x - PARAPET_MARGIN_M) * hash_unit(bldg_id, tag * 31 + t, 17, seed_val)
		var py: float = PARAPET_MARGIN_M + (max_y - PARAPET_MARGIN_M) * hash_unit(bldg_id, tag * 31 + t, 29, seed_val)
		if _try_place(items, occupied, item_kind, Rect2(px, py, size_m.x, size_m.y), rw, rd):
			return true
	return false


static func generate_roof_layout(
	bldg_id: int,
	roof_w_m: float,
	roof_d_m: float,
	kind: String,
	age_years: int,
	wealth: int,
	seed_val: int = 0
) -> Dictionary:
	if not VALID_KINDS.has(kind):
		return {"valid": false, "bldg_id": bldg_id, "roof_area_sqm": 0.0, "items": []}
	if not is_finite(roof_w_m) or not is_finite(roof_d_m):
		return {"valid": false, "bldg_id": bldg_id, "roof_area_sqm": 0.0, "items": []}
	if roof_w_m < MIN_ROOF_SIDE_M or roof_d_m < MIN_ROOF_SIDE_M:
		return {"valid": false, "bldg_id": bldg_id, "roof_area_sqm": 0.0, "items": []}

	var rw: float = minf(roof_w_m, MAX_ROOF_SIDE_M)
	var rd: float = minf(roof_d_m, MAX_ROOF_SIDE_M)
	var age: int = clampi(age_years, 0, 500)
	var wlth: int = clampi(wealth, 0, 2)
	var area: float = rw * rd

	var items: Array[Dictionary] = []
	var occupied: Array[Rect2] = []

	if rw >= 8.0 and rd >= 8.0 and kind != "industry":
		var sh: Vector2 = ITEM_SIZES["stair_house"]
		var corner: int = det_hash(bldg_id, 1, 7, seed_val) % 4
		var sx: float = PARAPET_MARGIN_M if (corner % 2 == 0) else (rw - PARAPET_MARGIN_M - sh.x)
		var sy: float = PARAPET_MARGIN_M if (corner < 2) else (rd - PARAPET_MARGIN_M - sh.y)
		_try_place(items, occupied, "stair_house", Rect2(sx, sy, sh.x, sh.y), rw, rd)

	var wt_chance: float = 0.0
	if age >= OLD_BUILDING_AGE_Y:
		wt_chance = 0.80 if (kind == "homes" or kind == "industry") else 0.55
	elif kind == "industry":
		wt_chance = 0.65
	elif kind == "homes" and wlth <= 1:
		wt_chance = 0.50 if wlth == 0 else 0.30
	elif (kind == "offices" or kind == "shops") and wlth == 0:
		wt_chance = 0.35
	if wt_chance > 0.0 and hash_unit(bldg_id, 2, 41, seed_val) < wt_chance:
		_place_with_probes(items, occupied, bldg_id, "water_tank", ITEM_SIZES["water_tank"], rw, rd, 2, seed_val)

	var rg_chance: float = 0.0
	if kind == "homes" and wlth == 2:
		rg_chance = 0.82
	elif kind == "offices" and wlth >= 1 and age <= 35:
		rg_chance = 0.70 if wlth == 2 else 0.35
	elif kind == "shops" and wlth == 2:
		rg_chance = 0.45
	elif kind == "service" and wlth >= 1 and age <= MODERN_BUILDING_AGE_Y:
		rg_chance = 0.35
	if rg_chance > 0.0 and area >= 100.0 and hash_unit(bldg_id, 3, 53, seed_val) < rg_chance:
		var rg_base: Vector2 = ITEM_SIZES["roof_garden"]
		var gw: float = minf(rg_base.x + (2.0 if area >= 300.0 else 0.0), rw - 2.0 * PARAPET_MARGIN_M)
		var gd: float = minf(rg_base.y + (1.5 if area >= 300.0 else 0.0), rd - 2.0 * PARAPET_MARGIN_M)
		_place_with_probes(items, occupied, bldg_id, "roof_garden", Vector2(gw, gd), rw, rd, 3, seed_val, 16)

	var solar_chance: float = 0.0
	if age <= MODERN_BUILDING_AGE_Y:
		solar_chance = 0.85 if kind == "service" else (0.78 if wlth >= 1 else 0.35)
	elif age <= 40 and wlth >= 1:
		solar_chance = 0.40 if wlth == 2 else 0.22
	elif kind == "service":
		solar_chance = 0.35
	if solar_chance > 0.0 and hash_unit(bldg_id, 4, 67, seed_val) < solar_chance:
		var sp: Vector2 = ITEM_SIZES["solar_panel_row"]
		var n_rows: int = mini(8, maxi(1, int(area / 120.0)))
		var placed_solar: int = 0
		var row_y: float = PARAPET_MARGIN_M + 0.5
		while row_y + sp.y <= rd - PARAPET_MARGIN_M and placed_solar < n_rows:
			var col_x: float = PARAPET_MARGIN_M + 0.5
			while col_x + sp.x <= rw - PARAPET_MARGIN_M and placed_solar < n_rows:
				if _try_place(items, occupied, "solar_panel_row", Rect2(col_x, row_y, sp.x, sp.y), rw, rd):
					placed_solar += 1
				col_x += sp.x + MIN_ITEM_GAP_M + 0.4
			row_y += sp.y + MIN_ITEM_GAP_M + 0.8

	var unit_kind: String = "industrial_vent" if kind == "industry" else "air_unit"
	var u_sz: Vector2 = ITEM_SIZES[unit_kind]
	var target_units: int = 0
	if kind == "industry":
		target_units = mini(10, maxi(1, int(area / 90.0)))
	else:
		var base_div: float = 85.0 if (kind == "offices" or kind == "shops" or kind == "service") else 140.0
		target_units = mini(10, maxi(1, int(area / base_div)))
		if kind == "homes" and wlth == 0 and age >= OLD_BUILDING_AGE_Y:
			target_units = maxi(0, target_units - 1)
	for ui: int in range(target_units):
		_place_with_probes(items, occupied, bldg_id, unit_kind, u_sz, rw, rd, 10 + ui, seed_val, 10)

	return {
		"valid": true,
		"bldg_id": bldg_id,
		"roof_area_sqm": snappedf(area, 0.01),
		"items": items,
	}
