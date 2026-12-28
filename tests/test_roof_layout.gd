extends RefCounted
## Checks written by Gemini for sim/roof_layout.gd.


static func run(assert_fn: Callable) -> void:
	assert_fn.call(not bool(RoofLayout.generate_roof_layout(1, 0.0, 16.0, "offices", 10, 1, 1)["valid"]), "zero width")
	assert_fn.call(not bool(RoofLayout.generate_roof_layout(2, -16.0, 16.0, "offices", 10, 1, 1)["valid"]), "negative width")
	assert_fn.call(not bool(RoofLayout.generate_roof_layout(3, 16.0, 0.0, "offices", 10, 1, 1)["valid"]), "zero depth")
	assert_fn.call(not bool(RoofLayout.generate_roof_layout(4, 3.0, 3.0, "offices", 10, 1, 1)["valid"]), "undersized roof")
	assert_fn.call(not bool(RoofLayout.generate_roof_layout(5, 16.0, 16.0, "castle", 10, 1, 1)["valid"]), "invalid kind")
	assert_fn.call(not bool(RoofLayout.generate_roof_layout(6, NAN, 16.0, "offices", 10, 1, 1)["valid"]), "NaN width")
	assert_fn.call(not bool(RoofLayout.generate_roof_layout(7, 16.0, INF, "offices", 10, 1, 1)["valid"]), "Inf depth")

	var no_overlap_all: bool = true
	var margin_ok_all: bool = true
	for bid: int in range(1, 21):
		var k: String = RoofLayout.VALID_KINDS[bid % 5]
		var rw: float = 12.0 + float((bid * 3) % 24)
		var rd: float = 12.0 + float((bid * 5) % 20)
		var res: Dictionary = RoofLayout.generate_roof_layout(bid, rw, rd, k, (bid * 7) % 80, bid % 3, 42)
		var its: Array = res["items"]
		for i: int in range(its.size()):
			var ri: Rect2 = Rect2(float(its[i]["x"]), float(its[i]["y"]), float(its[i]["w"]), float(its[i]["d"]))
			if ri.position.x < RoofLayout.PARAPET_MARGIN_M - 0.02 or ri.position.y < RoofLayout.PARAPET_MARGIN_M - 0.02:
				margin_ok_all = false
			if ri.position.x + ri.size.x > rw - RoofLayout.PARAPET_MARGIN_M + 0.02 or ri.position.y + ri.size.y > rd - RoofLayout.PARAPET_MARGIN_M + 0.02:
				margin_ok_all = false
			for j: int in range(i + 1, its.size()):
				var rj: Rect2 = Rect2(float(its[j]["x"]), float(its[j]["y"]), float(its[j]["w"]), float(its[j]["d"]))
				if RoofLayout._rects_overlap(ri, rj, RoofLayout.MIN_ITEM_GAP_M - 0.03):
					no_overlap_all = false
	assert_fn.call(margin_ok_all, "parapet margin preserved")
	assert_fn.call(no_overlap_all, "zero overlaps across roofs")

	var saw_wt: bool = false
	var no_rg_poor: bool = true
	var no_sp_old_poor: bool = true
	for bid2: int in range(100, 125):
		var r2: Dictionary = RoofLayout.generate_roof_layout(bid2, 20.0, 16.0, "homes", 60, 0, 9)
		for it2: Dictionary in r2["items"]:
			var ik: String = String(it2["kind"])
			if ik == "water_tank":
				saw_wt = true
			if ik == "roof_garden":
				no_rg_poor = false
			if ik == "solar_panel_row":
				no_sp_old_poor = false
	assert_fn.call(saw_wt, "old poor homes get water tanks")
	assert_fn.call(no_rg_poor, "no roof garden on poor homes")
	assert_fn.call(no_sp_old_poor, "no solar on 60y poor homes")

	var saw_rg: bool = false
	var saw_sp: bool = false
	for bid3: int in range(200, 220):
		var r3: Dictionary = RoofLayout.generate_roof_layout(bid3, 24.0, 20.0, "homes", 5, 2, 11)
		for it3: Dictionary in r3["items"]:
			if String(it3["kind"]) == "roof_garden":
				saw_rg = true
			if String(it3["kind"]) == "solar_panel_row":
				saw_sp = true
	assert_fn.call(saw_rg, "modern rich homes get roof gardens")
	assert_fn.call(saw_sp, "modern rich homes get solar panels")

	var ind: Dictionary = RoofLayout.generate_roof_layout(301, 28.0, 24.0, "industry", 15, 0, 13)
	var has_vent: bool = false
	var has_ind_rg: bool = false
	for it4: Dictionary in ind["items"]:
		if String(it4["kind"]) == "industrial_vent":
			has_vent = true
		if String(it4["kind"]) == "roof_garden":
			has_ind_rg = true
	assert_fn.call(has_vent, "industry gets vents")
	assert_fn.call(not has_ind_rg, "industry never gets roof garden")

	var a: Dictionary = RoofLayout.generate_roof_layout(401, 22.0, 18.0, "offices", 12, 2, 777)
	var b: Dictionary = RoofLayout.generate_roof_layout(401, 22.0, 18.0, "offices", 12, 2, 777)
	assert_fn.call(a == b, "deterministic roof layout")

	assert_fn.call(bool(RoofLayout.generate_roof_layout(-12, 16.0, 16.0, "shops", -25, -3, -999)["valid"]), "negative metadata clamped")
	var huge: Dictionary = RoofLayout.generate_roof_layout(1000000000, 1000000.0, 1000000.0, "offices", 999999, 999, 1000000000)
	assert_fn.call(bool(huge["valid"]) and (huge["items"] as Array).size() <= RoofLayout.MAX_ITEMS_PER_ROOF, "huge roof capped")
	assert_fn.call(float(a["roof_area_sqm"]) == 396.0, "roof area computed accurately")
