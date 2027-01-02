class_name UtilityReport
extends RefCounted
## Power, water and sewage in one place: how much there is, how much is used, what is short, why, and what to do.
## Every number comes from the systems that already run the city (UtilitiesSystem, CivicsSystem, BudgetSystem);
## nothing here changes the game. A screen shows describe(world)["rows"]; each row is a plain dictionary:
## {"id", "label", "supply", "use", "short" (bool), "shortfall", "people_cut_off", "buildings_cut_off", "reasons" Array[String], "fix" String}.
## describe(world)["headline"] is one sentence for a top bar or tooltip; "ok" is true when nothing is short.


static func describe(world: SimWorld) -> Dictionary:
	var rows: Array[Dictionary] = []
	rows.append(_supply_row(world, "power", "Power", "power_plant", "has_power", "power plant"))
	rows.append(_supply_row(world, "water", "Water", "water_source", "has_water", "water tower or pump"))
	rows.append(_sewage_row(world))
	rows.append(_air_row(world))
	var short_labels: PackedStringArray = []
	for r: Dictionary in rows:
		if bool(r["short"]):
			short_labels.append(str(r["label"]).to_lower())
	var headline: String = "Power, water and sewage are fine." if short_labels.is_empty() else "Short of %s. Open the utilities report for why." % " and ".join(short_labels)
	return {"rows": rows, "ok": short_labels.is_empty(), "headline": headline}


static func _supply_row(world: SimWorld, id: String, label: String, kind: String, flag: String, plant_name: String) -> Dictionary:
	var u: UtilitiesSystem = world.utilities
	var bal: Dictionary = u.get_balance(world, kind)
	var supply: int = int(bal["supply"])
	var use: int = int(bal["use"])
	var unlimited: bool = supply >= 1_000_000_000
	var cut_b: int = 0
	var cut_people: int = 0
	var plants: int = 0
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if bool(b.get("abandoned", false)) or bool(b.get(flag, true)):
			continue
		cut_b += 1
		cut_people += int(b.get("residents", 0))
	for up_v: Variant in u.utility_buildings.values():
		plants += 1 if str((up_v as Dictionary)["kind"]) == kind else 0
	var reasons: Array[String] = []
	var fix: String = ""
	var shortfall: int = 0 if unlimited else maxi(0, use - supply)
	var short: bool = cut_b > 0 or shortfall > 0
	if short and not unlimited:
		if plants == 0 and use > 0 and supply <= 0:
			reasons.append("There is no %s." % plant_name)
			fix = "Build a %s and join it to the city by road or line." % plant_name
		else:
			if shortfall > 0:
				reasons.append("Use is %d but supply is only %d (short by %d)." % [use, supply, shortfall])
				fix = "Build another %s, or cut demand with a policy." % plant_name
			var funding: float = world.budget.get_funding("power" if id == "power" else "water")
			if funding < 1.0:
				reasons.append("%s funding is %d%%, so plants give less." % [label, roundi(funding * 100.0)])
			var worn: int = u.count_worn_out(world.month_count)
			if worn > 0 and id == "power":
				reasons.append("%d plant%s lost output to old age." % [worn, "" if worn == 1 else "s"])
			if cut_b > 0 and shortfall <= 0:
				reasons.append("%d building%s (%d people) are not joined to the network." % [cut_b, "" if cut_b == 1 else "s", cut_people])
				fix = "Join them to a %s by road or %s." % [plant_name, "line" if id == "power" else "pipe"]
			elif cut_b > 0:
				reasons.append("%d building%s (%d people) went without." % [cut_b, "" if cut_b == 1 else "s", cut_people])
	return {"id": id, "label": label, "supply": 0 if unlimited else supply, "use": use, "short": short, "shortfall": shortfall,
		"people_cut_off": cut_people, "buildings_cut_off": cut_b, "reasons": reasons, "fix": fix}


static func _sewage_row(world: SimWorld) -> Dictionary:
	var c: CivicsSystem = world.civics
	var made: int = roundi(c.sewage_made)
	var cap: int = roundi(c.sewage_capacity)
	var short: bool = c.sewage_warning
	var reasons: Array[String] = []
	var fix: String = ""
	if short:
		if cap <= 0:
			reasons.append("Nothing treats the sewage; it goes into the water.")
		else:
			reasons.append("The city makes %d units and the plants treat %d." % [made, cap])
		var funding: float = world.budget.get_funding("water")
		if funding < 1.0:
			reasons.append("Water funding is %d%%, so treatment is reduced." % roundi(funding * 100.0))
		reasons.append("Dirty water is at %d%% and hurts health." % roundi(c.dirty_water * 100.0))
		fix = "Build a sewage treatment plant beside a road and water."
	return {"id": "sewage", "label": "Sewage", "supply": cap, "use": made, "short": short, "shortfall": maxi(0, made - cap) if short else 0,
		"people_cut_off": 0, "buildings_cut_off": 0, "reasons": reasons, "fix": fix}


## Air: no supply and use here, so "use" is the share of homes in dirty air (percent) and "short" means a fifth or more.
static func _air_row(world: SimWorld) -> Dictionary:
	var homes: int = 0
	var dirty: int = 0
	var limit: float = float((world.tuning.get("pollution", {}) as Dictionary).get("dirty_air_level", 60.0))
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if bool(b.get("abandoned", false)) or int(b.get("zone_cat", 0)) != Zones.Category.RESIDENTIAL:
			continue
		homes += 1
		var o: Vector2i = b["origin"] as Vector2i
		if world.pollution_air_layer.get_value(clampi(o.x, 0, world.width - 1), clampi(o.y, 0, world.height - 1)) >= limit:
			dirty += 1
	var percent: int = roundi(100.0 * float(dirty) / float(maxi(1, homes)))
	var short: bool = homes > 0 and percent >= 20
	var reasons: Array[String] = []
	var fix: String = ""
	if short:
		reasons.append("%d%% of homes stand in dirty air." % percent)
		fix = "Plant parks and trees between factories or plants and homes, move heavy industry away, fit a smoke filter to the plants (plant extensions), or use clean-air policies."
	return {"id": "air", "label": "Clean air", "supply": 0, "use": percent, "short": short, "shortfall": 0,
		"people_cut_off": 0, "buildings_cut_off": dirty, "reasons": reasons, "fix": fix}
