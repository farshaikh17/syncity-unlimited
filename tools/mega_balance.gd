extends SceneTree
## What each sample city could afford: people, money, monthly net, and how many years of net each giant project costs.
## godot --headless --path . --script res://tools/mega_balance.gd

func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var ids: Array[String] = ["glass_gardens", "mind_campus", "skyspire_mega", "sky_tether"]
	for name: String in SaveFiles.SAMPLE_CITIES.keys():
		var w: SimWorld = SaveLoad.load_from_file(str(SaveFiles.SAMPLE_CITIES[name]))
		if w == null:
			continue
		w.tick(30)
		var line: String = "%-16s people %7d funds %11d net/month %8d |" % [name, w.demand_model.pop_total, w.funds, w.budget.last_net]
		for id: String in ids:
			var total: int = 0
			for s: Variant in MegaProjects.stages(w, id):
				total += int((s as Dictionary)["cost"])
			var years: float = float(total) / maxf(1.0, float(w.budget.last_net) * 12.0)
			line += " %s %.1f y" % [id.left(8), years]
		print(line)
	quit(0)
