extends SceneTree
## godot --headless --path . --script res://tools/growth_probe.gd -- res://assets/showcase/grown_kesar_nagar.city
func _init() -> void:
	var path: String = OS.get_cmdline_user_args()[0]
	var w: SimWorld = SaveLoad.load_from_file(path)
	var d: DemandModel = w.demand_model
	print("pop ", d.pop_total, " funds ", w.funds, " jobs_c ", d.jobs_c, " jobs_i ", d.jobs_i, " workers ", d.worker_total, " stranded ", d.stranded_workers)
	print("bars R %.2f C %.2f I %.2f  raw %.2f %.2f %.2f" % [d.bar_r, d.bar_c, d.bar_i, d.raw_r, d.raw_c, d.raw_i])
	print("limits ", d.limits, " held_back ", d.held_back)
	print("empty_plots ", d.empty_plots, " demand_cat ", d.demand_by_cat_tier)
	print("staying_away ", d.staying_away)
	var hist: Dictionary = {}
	var built: int = 0
	for id: Variant in w.lot_subdivider.lots:
		var lot: Dictionary = w.lot_subdivider.lots[id]
		if int(lot.get("building_id", -1)) >= 0 and lot.get("building_id") != null and str(lot.get("building_id")) != "-1":
			built += 1
			continue
		var b: String = GrowthSystem.site_blocker(w, lot)
		hist[b] = int(hist.get(b, 0)) + 1
	print("lots ", w.lot_subdivider.lots.size(), " built ", built, " unbuilt blockers ", hist)
	var one: Dictionary = w.lot_subdivider.lots[w.lot_subdivider.lots.keys()[0]]
	print("sample lot keys ", one.keys())
	quit()
