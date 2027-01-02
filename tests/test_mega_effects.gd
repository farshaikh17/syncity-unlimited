class_name TestMegaEffects
extends RefCounted
## Giant projects: pause, cancel, what a project needs and gives, abandoned sites, sharing in a region, Gemini's stage models.


static func _site(w: SimWorld, id: String) -> Dictionary:
	TestMegaProjects._place(w, id)
	return MegaProjects.site(w, id)


static func run(check: Callable) -> void:
	_pause_cancel(check)
	_effects(check)
	_abandoned(check)
	_shared(check)
	_models(check)
	_balance(check)


static func _pause_cancel(check: Callable) -> void:
	var w: SimWorld = TestMapGrowth._town()
	w.funds = 100000000
	var site: Dictionary = _site(w, "mind_campus")
	check.call(not site.is_empty(), "Giant: the Mind Campus site is placed")
	check.call(MegaProjects.pause(w, "mind_campus") != "" and MegaProjects.cancel(w, "mind_campus") != "", "Giant: nothing to pause or cancel before a stage runs")
	w.command_bus.start_stage("mind_campus")
	for i: int in range(4):
		MegaProjects.step_month(w)
	check.call(int(site["months_left"]) == 8, "Giant: four months into a twelve month stage")
	check.call(w.command_bus.project_action("mind_campus", "pause") and bool(site.get("paused", false)), "Giant: the work can be paused")
	for i: int in range(6):
		MegaProjects.step_month(w)
	check.call(int(site["months_left"]) == 8, "Giant: a paused stage does not move")
	check.call(not w.command_bus.start_stage("mind_campus"), "Giant: and cannot be paid for twice")
	var saved: SimWorld = SaveLoad.load_from_dict(SaveLoad.save_to_dict(w))
	check.call(bool(MegaProjects.site(saved, "mind_campus").get("paused", false)) and int(MegaProjects.site(saved, "mind_campus")["months_left"]) == 8, "Giant: a paused stage is saved and loaded")
	check.call(w.command_bus.project_action("mind_campus", "resume") and not site.has("paused"), "Giant: the work goes on")
	for i: int in range(8):
		MegaProjects.step_month(w)
	check.call(int(site["stage"]) == 1 and int(site["months_left"]) == 0, "Giant: the stage finishes after the remaining months")
	# Cancel the second stage six months in: the 6 unused months of 12 give back half of half of 1.2 million.
	w.command_bus.start_stage("mind_campus")
	for i: int in range(6):
		MegaProjects.step_month(w)
	var funds: int = w.funds
	check.call(w.command_bus.project_action("mind_campus", "cancel"), "Giant: a running stage can be cancelled")
	check.call(w.funds - funds == 1200000 * 6 / 12 / 2 and int(site["months_left"]) == 0 and int(site["stage"]) == 1, "Giant: cancelling gives back half of the unused months (%d)" % (w.funds - funds))
	check.call(w.command_bus.start_stage("mind_campus"), "Giant: and the stage can be paid for again")


static func _effects(check: Callable) -> void:
	var w: SimWorld = TestMapGrowth._town()
	w.funds = 100000000
	var site: Dictionary = _site(w, "glass_gardens")
	var list: Array = MegaProjects.stages(w, "glass_gardens")
	# Finish it at once.
	site["stage"] = list.size()
	site.erase("unfinished")
	site["upkeep"] = 2000
	var jobs: float = w.services.sum_bonus("limit_homes")
	check.call(jobs == 6000.0, "Giant: a finished project gives its full effect by default")
	w.utilities.dirty = true
	MegaEffects.step_month(w)
	var fit: float = MegaEffects.fit(site)
	var missing: Array[String] = MegaEffects.missing(w, site)
	check.call(fit >= 0.2 and fit <= 1.0, "Giant: the fit is worked out (%.2f, missing %s)" % [fit, ",".join(missing)])
	# No road beside it: the fit drops.
	site["origin"] = Vector2i(2, 2)
	var lone: Dictionary = site
	check.call(MegaEffects.missing(w, lone).has("road"), "Giant: a site with no road beside it is missing one")
	MegaEffects.step_month(w)
	check.call(MegaEffects.fit(lone) <= 0.7, "Giant: without a road the project gives less (%.2f)" % MegaEffects.fit(lone))
	check.call(w.services.sum_bonus("limit_homes") < 6000.0, "Giant: and its effect on the city shrinks with it")
	check.call(MegaProjects.step_month(w) == 0, "Giant: this project earns nothing itself")
	# Load and rubbish.
	check.call(MegaEffects.total(w, "needs_power") == 300.0 and MegaEffects.total(w, "needs_water") == 900.0 and MegaEffects.total(w, "waste") == 6.0, "Giant: a finished project draws power and water and makes rubbish")
	var bal: Dictionary = w.utilities.get_balance(w, "power_plant")
	var without: int = int(bal["use"]) - 300
	site["unfinished"] = true
	site["months_left"] = 0
	check.call(MegaEffects.total(w, "needs_power") == 0.0, "Giant: an idle site draws nothing")
	site["months_left"] = 5
	check.call(is_equal_approx(MegaEffects.total(w, "needs_power"), 90.0), "Giant: a running stage draws a third (crews and cranes)")
	check.call(int(w.utilities.get_balance(w, "power_plant")["use"]) == without + 90, "Giant: the power grid counts it")
	# A finished wonder counts; one still being built does not.
	w.funds = 100000000
	var pyramid: Dictionary = _site(w, "sun_pyramid")
	pyramid["unfinished"] = true
	check.call(MegaProjects.wonders(w).filter(func(s: Dictionary) -> bool: return str(s["def_id"]) == "sun_pyramid").is_empty(), "Giant: an unfinished wonder is not counted")
	pyramid.erase("unfinished")
	check.call(MegaProjects.wonders(w).filter(func(s: Dictionary) -> bool: return str(s["def_id"]) == "sun_pyramid").size() == 1, "Giant: a finished wonder is")


static func _abandoned(check: Callable) -> void:
	var w: SimWorld = TestMapGrowth._town()
	w.funds = 100000000
	var site: Dictionary = _site(w, "sky_tether")
	w.command_bus.start_stage("sky_tether")
	for i: int in range(12):
		MegaProjects.step_month(w)
	check.call(int(site["stage"]) == 1, "Giant: the first stage of the tether is done")
	check.call(not MegaEffects.abandoned(site), "Giant: a site that has just paused work is not abandoned")
	var cost: int = 0
	for i: int in range(MegaEffects.IDLE_MONTHS):
		cost = MegaEffects.step_month(w)
	check.call(MegaEffects.abandoned(site), "Giant: a year without work is an abandoned site")
	check.call(cost == roundi(1500000.0 * MegaEffects.IDLE_COST_SHARE), "Giant: guarding it costs money (%d)" % cost)
	check.call(MegaEffects.problems(w, site).any(func(t: String) -> bool: return t.contains("Work stopped")), "Giant: the page says why")
	# An abandoned site lowers the land around it, a finished one lifts it.
	var layer: GridLayer = GridLayer.new(w.width, w.height)
	var tiles: Array[Vector2i] = []
	w.services._apply_park_to(site, layer, tiles, 30.0)
	var centre: Vector2i = (site["origin"] as Vector2i) + Vector2i(3, 3)
	check.call(layer.get_value(centre.x, centre.y) < -5.0, "Giant: an abandoned site drags the land value down (%.1f)" % layer.get_value(centre.x, centre.y))
	var lift: Dictionary = site.duplicate()
	lift.erase("unfinished")
	lift["fit"] = 1.0
	var layer2: GridLayer = GridLayer.new(w.width, w.height)
	w.services._apply_park_to(lift, layer2, tiles, 30.0)
	var near_tile: Vector2i = (lift["origin"] as Vector2i) + Vector2i(3, 3)
	check.call(layer2.get_value(near_tile.x, near_tile.y) > 10.0, "Giant: a finished project lifts the land around it (%.1f)" % layer2.get_value(near_tile.x, near_tile.y))
	lift["fit"] = 0.5
	var layer3: GridLayer = GridLayer.new(w.width, w.height)
	w.services._apply_park_to(lift, layer3, tiles, 30.0)
	check.call(layer3.get_value(near_tile.x, near_tile.y) < layer2.get_value(near_tile.x, near_tile.y), "Giant: a badly served project lifts it less")
	w.command_bus.start_stage("sky_tether")
	MegaEffects.step_month(w)
	check.call(not MegaEffects.abandoned(site), "Giant: paying for the next stage ends it")


static func _shared(check: Callable) -> void:
	var w: SimWorld = TestMapGrowth._town()
	w.wide.region_projects = ["mind_campus"]
	check.call(MegaProjects.shared_income(w) == 4000 and MegaProjects.shared_jobs(w) == 1333, "Giant: a finished shared project pays the other cities and gives them jobs")
	check.call(MegaProjects.shared_attraction(w) == 20.0, "Giant: and brings them visitors")
	w.wide.region_projects = ["glass_gardens"]
	check.call(MegaProjects.shared_income(w) == 0, "Giant: a project of one city stays its own")


## Gemini's stage models are in the game for every stage, near, middle and far.
static func _models(check: Callable) -> void:
	var w: SimWorld = SimWorld.new(3, 32, 32)
	for id: String in MegaProjects.ids(w):
		var def: Dictionary = w.services.get_def(id)
		var list: Array = def.get("stage_models", []) as Array
		if list.is_empty():
			continue
		check.call(list.size() == MegaProjects.stages(w, id).size(), "Giant: %s has one model for each of its stages" % id)
		var heights: Array[float] = []
		for i: int in range(list.size()):
			var files: Dictionary = OwnerModels.building_files(str(list[i]))
			check.call(not files.is_empty(), "Giant: %s has near, middle and far files" % list[i])
			var pack: Dictionary = OwnerModels.street_building(str(list[i]))
			check.call(not pack.is_empty(), "Giant: %s loads" % list[i])
			if not pack.is_empty():
				heights.append((pack["base_size"] as Vector3).y)
				print("  ", list[i], " ", pack["base_size"])
		# A crane stands over the early stages, so only the last stage must be the highest.
		check.call(heights.size() == list.size() and heights[-1] >= heights.max() - 0.01, "Giant: the last stage of %s is the highest" % id)
		var site: Dictionary = {"stage": 0}
		check.call(ServiceView.stage_model_of(def, site) == "", "Giant: %s is a building site before its first stage" % id)
		var run: Dictionary = {"stage": 0, "months_left": 12}
		var first: Dictionary = ServiceView.rising_of(def, run)
		check.call(str(first.get("model", "")) == str(list[0]) and float(first["fraction"]) == 0.25, "Giant: %s starts to rise from the ground" % id)
		run["months_left"] = 1
		check.call(float(ServiceView.rising_of(def, run)["fraction"]) == 0.9, "Giant: and is nearly at full height before the stage ends")
		check.call(ServiceView.rising_of(def, {"stage": 0, "months_left": 0}).is_empty(), "Giant: nothing rises when no stage runs")
		site["stage"] = list.size()
		check.call(ServiceView.stage_model_of(def, site) == str(list[-1]), "Giant: %s shows its last model when finished" % id)
	var tower: Dictionary = OwnerModels.street_building("skyspire_stage4")
	check.call(not tower.is_empty() and (tower["base_size"] as Vector3).y > 400.0, "Giant: the finished Skyspire is over 400 m tall")


## A big healthy city can pay for a project after years of saving, a small town never can.
static func _balance(check: Callable) -> void:
	for row: Array in [["Small", 100.0, 1000000.0], ["Big City", 0.0, 15.0]]:
		var w: SimWorld = SaveLoad.load_from_file(str(SaveFiles.SAMPLE_CITIES[str(row[0])]))
		if w == null:
			check.call(false, "Giant: the %s sample loads" % row[0])
			continue
		w.tick(30)
		for id: String in ["glass_gardens", "mind_campus", "skyspire_mega"]:
			var total: int = 0
			for st: Variant in MegaProjects.stages(w, id):
				total += int((st as Dictionary)["cost"])
			var years: float = float(total) / maxf(1.0, float(w.budget.last_net) * 12.0)
			if str(row[0]) == "Small":
				check.call(years > float(row[1]), "Giant: the small town cannot afford %s (%.0f years of income)" % [id, years])
			else:
				check.call(years < float(row[2]), "Giant: the big city can afford %s after years of saving (%.1f years)" % [id, years])
