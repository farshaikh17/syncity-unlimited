class_name TestUtilityReport
extends RefCounted
## The utilities report: what is short, why, and what to do.


static func run(check: Callable) -> void:
	var w: SimWorld = TestMapGrowth._town()
	var rep: Dictionary = UtilityReport.describe(w)
	var rows: Array = rep["rows"]
	check.call(rows.size() == 4 and str(rows[0]["id"]) == "power" and str(rows[3]["id"]) == "air", "Report: four rows, power first")
	# Switch every building off the power network and remove all plants: the reason must say there is no plant.
	w.utilities.utility_buildings.clear()
	var n: int = 0
	for b_v: Variant in w.buildings.values():
		(b_v as Dictionary)["has_power"] = false
		(b_v as Dictionary)["power_use"] = 10
		n += 1
	check.call(n > 0, "Report: the test town has buildings (%d)" % n)
	w.cheats.unlimited_power = false
	rep = UtilityReport.describe(w)
	var p: Dictionary = (rep["rows"] as Array)[0] as Dictionary
	check.call(bool(p["short"]) and not bool(rep["ok"]), "Report: no power is a shortage")
	check.call(int(p["buildings_cut_off"]) == n, "Report: counts the buildings without power")
	check.call((p["reasons"] as Array).size() > 0 and str((p["reasons"] as Array)[0]).contains("no power plant") and str(p["fix"]).contains("Build"), "Report: says why and what to build")
	check.call(str(rep["headline"]).contains("power"), "Report: the headline names it")
	# A plant that is too small: supply below use, joined buildings.
	var w2: SimWorld = TestMapGrowth._town()
	w2.cheats.unlimited_power = false
	w2.cheats.unlimited_water = false
	for b_v: Variant in w2.buildings.values():
		(b_v as Dictionary)["has_power"] = true
		(b_v as Dictionary)["power_use"] = 1000
	w2.utilities.utility_buildings[9001] = {"id": 9001, "kind": "power_plant", "def_id": "wind_turbine", "origin": Vector2i(1, 1), "capacity": 50, "built_month": 0}
	var p2: Dictionary = (UtilityReport.describe(w2)["rows"] as Array)[0] as Dictionary
	check.call(int(p2["shortfall"]) > 0 and str((p2["reasons"] as Array)[0]).contains("short by"), "Report: a small plant says by how much it is short (%s)" % str(p2["reasons"]))
	# Sewage and air.
	w2.civics.sewage_warning = true
	w2.civics.sewage_made = 2000.0
	w2.civics.sewage_capacity = 1600.0
	var s: Dictionary = (UtilityReport.describe(w2)["rows"] as Array)[2] as Dictionary
	check.call(bool(s["short"]) and int(s["shortfall"]) == 400, "Report: sewage shortfall is made minus treated")
	var cells: PackedFloat32Array = w2.pollution_air_layer.raw_floats()
	cells.fill(200.0)
	var a: Dictionary = (UtilityReport.describe(w2)["rows"] as Array)[3] as Dictionary
	check.call(bool(a["short"]) and str(a["fix"]).contains("smoke filter"), "Report: dirty air everywhere is flagged with a cure")
	w2.cheats.unlimited_power = true
	w2.cheats.unlimited_water = true
	check.call(not bool((UtilityReport.describe(w2)["rows"] as Array)[0]["short"]) or int(((UtilityReport.describe(w2)["rows"] as Array)[0] as Dictionary)["buildings_cut_off"]) == 0, "Report: unlimited power is not a shortage")
