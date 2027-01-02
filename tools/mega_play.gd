extends SceneTree
## Plays one giant project from start to finish in a small city, headless, and prints what happens each month.
## godot --headless --path . --script res://tools/mega_play.gd -- <project id> [town|big]

func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var id: String = args[0] if args.size() > 0 else "glass_gardens"
	var w: SimWorld = TestMapGrowth._town()
	w.cheats.set_flag(w, "unlimited_money", false)
	w.cheats.set_flag(w, "unlimited_power", false)
	w.cheats.set_flag(w, "unlimited_water", false)
	w.utilities.place_utility(Vector2i(50, 50), "coal_plant", w) if w.utilities.has_def("coal_plant") else 0
	print("city: %d people, funds %d, monthly net %d" % [w.demand_model.pop_total, w.funds, w.budget.last_net])
	MegaProjects.instant_build = false
	print("site problem: '%s'" % MegaProjects.site_problem(w, id))
	var placed: bool = TestMegaProjects._place(w, id)
	print("placed: ", placed, " facts: ", MegaProjects.facts(w, id))
	var site: Dictionary = MegaProjects.site(w, id)
	if site.is_empty():
		quit(1)
		return
	w.funds = 100000000
	var month: int = 0
	while site.has("unfinished") and month < 400:
		if int(site["months_left"]) == 0:
			var before: int = w.funds
			var ok: bool = w.command_bus.start_stage(id)
			print("month %d: start stage %d -> %s, paid %d" % [month, int(site["stage"]) + 1, ok, before - w.funds])
		w.tick(30)
		month += 1
	print("finished in %d months, fit %.2f, problems %s" % [month, MegaEffects.fit(site), MegaEffects.problems(w, site)])
	print("effects: jobs %d, attraction %.0f, bonus homes %.0f, upkeep %d, income/month %d" % [roundi(w.services.sum_bonus("landmark_jobs")), w.services.sum_bonus("attraction"), w.services.sum_bonus("limit_homes"), int(site.get("upkeep", 0)), w.budget.last_project_income])
	print("power use/supply ", w.utilities.get_balance(w, "power_plant"), " water ", w.utilities.get_balance(w, "water_source"))
	quit(0)
