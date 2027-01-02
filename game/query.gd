class_name Query
extends RefCounted
## Answers "what is this and why?" for any tile: a building, a road or empty land.
## Every number comes from the same formulas the simulation uses, so the player can trust and act on them.

const WEALTH: Array[String] = ["", "low", "middle", "high"]
const DENSITY: Array[String] = ["", "Small", "Medium", "Large"]
const CAT_WORD: Array[String] = ["", "homes", "shops", "industry"]
## A coverage value at or above this counts as served.
const COVERED: float = 12.0

enum Kind { NONE, BUILDING, ROAD, LAND }


static func at(w: SimWorld, tile: Vector2i) -> Dictionary:
	if not w.terrain.in_tile_bounds(tile.x, tile.y):
		return {"kind": Kind.NONE}
	if not w.get_building_at(tile.x, tile.y).is_empty():
		return building(w, tile)
	if tile.x >= 0 and tile.x < w.width and tile.y >= 0 and tile.y < w.height:
		var sid: int = w.services.tile_to_service[tile.y * w.width + tile.x]
		if sid >= 0 and w.services.service_buildings.has(sid):
			var s: Dictionary = w.services.service_buildings[sid] as Dictionary
			if s.has("park_area"):
				return park(w, tile, s)
			return service_building(w, tile, s)
	if w.road_graph.has_road(tile):
		return road(w, tile)
	if w.slums.homes.has(tile):
		return slum(w, tile)
	if w.slums.improved.has(tile):
		return improved_home(w, tile)
	return land(w, tile)


static func park(w: SimWorld, tile: Vector2i, s: Dictionary) -> Dictionary:
	var raw_p: Variant = s.get("park_area", null)
	var p_area: ParkArea = raw_p as ParkArea if raw_p is ParkArea else (ParkArea.from_dict(raw_p as Dictionary) if raw_p is Dictionary else null)
	var prof: Dictionary = ParkRecreation.profile(p_area, ParkRecreation.config()) if p_area != null else {}
	var rows: Array[Dictionary] = []
	var tile_count: int = (p_area.tiles.size.x * p_area.tiles.size.y) if p_area != null else 0
	var path_count: int = p_area.paths.size() if p_area != null else 0
	var reach: int = int(prof.get("reach", s.get("radius_tiles", 6)))
	var upkeep: int = int(prof.get("upkeep", s.get("upkeep", 10)))
	rows.append(_row("Area", "%d tiles (%d grass, %d paths)" % [tile_count, tile_count - path_count, path_count]))
	rows.append(_row("Reach", "%d tiles" % reach))
	rows.append(_row("Monthly upkeep", "$%d" % upkeep))
	var cap: Dictionary = prof.get("capacity", {}) as Dictionary
	rows.append(_row("Children's play places", str(roundi(float(cap.get("children", 0.0))))))
	rows.append(_row("Adult leisure places", str(roundi(float(cap.get("adults", 0.0))))))
	rows.append(_row("Quiet spots for elderly", str(roundi(float(cap.get("elderly", 0.0))))))
	var bonus: float = float(prof.get("bonus_pct", 0.0))
	if bonus > 0.0:
		rows.append(_row("Happiness boost", "+%d%%" % roundi(bonus), UiTheme.GOOD))
	if p_area != null and not p_area.features.is_empty():
		var feat_names: Array[String] = []
		for f_v: Variant in p_area.features.values():
			var f: Dictionary = f_v as Dictionary
			var fid: String = str(f.get("kind", f.get("id", ""))).capitalize()
			var grade: int = int(f.get("grade", 1))
			feat_names.append("%s (★%d)" % [fid, grade] if grade > 1 else fid)
		rows.append(_row("Features (%d)" % p_area.features.size(), ", ".join(feat_names)))
	else:
		rows.append(_row("Features", "None yet (add benches, playground, fountain...)"))
	var verdict: String = "A peaceful public park where citizens relax, play and exercise."
	return {
		"kind": Kind.BUILDING,
		"tile": tile,
		"title": "City Park",
		"rows": rows,
		"likes": [],
		"dislikes": [],
		"verdict": verdict,
		"verdict_ok": true,
		"route": [] as Array[Vector2i],
		"park_sid": int(s.get("id", -1))
	}


static func service_building(w: SimWorld, tile: Vector2i, s: Dictionary) -> Dictionary:
	var def_id: String = str(s.get("def_id", ""))
	var def: Dictionary = w.services.get_def(def_id)
	var title: String = str(s.get("name", def.get("name", def_id.capitalize())))
	var rows: Array[Dictionary] = []
	var cat: String = str(def.get("category", "services")).capitalize()
	rows.append(_row("Category", cat))
	var upkeep: int = int(s.get("upkeep", def.get("upkeep", 0)))
	if upkeep != 0:
		rows.append(_row("Monthly upkeep", "$%d" % upkeep if upkeep > 0 else "+$%d cash" % -upkeep))
	var radius: int = int(s.get("radius_tiles", def.get("radius_tiles", 0)))
	if radius > 0:
		rows.append(_row("Reach", "%d tiles" % radius))
	var capacity: int = int(s.get("capacity", def.get("capacity", 0)))
	if capacity > 0:
		rows.append(_row("Capacity", "%d" % capacity))
	var trade_cap: int = int(s.get("trade_capacity", def.get("trade_capacity", 0)))
	if trade_cap > 0:
		rows.append(_row("Trade capacity", "%d tons" % trade_cap))
	var attraction: int = int(s.get("attraction", def.get("attraction", 0)))
	if attraction > 0:
		rows.append(_row("Attraction", "%d" % attraction, UiTheme.GOOD))

	# Upgrades section for upgradable facilities
	var sid: int = int(s.get("id", -1))
	if def.has("upgrades") or s.has("upgrades"):
		var installed: Array = s.get("upgrades", []) as Array
		var next_upg: Dictionary = w.services.get_next_upgrade(sid)
		if not installed.is_empty():
			rows.append(_row("Installed upgrades", str(installed.size()), UiTheme.GOOD))
		if not next_upg.is_empty():
			var u_name: String = str(next_upg.get("name", next_upg.get("id", "Upgrade")))
			var u_cost: int = int(next_upg.get("cost", 0))
			rows.append(_row("Next upgrade", "%s ($%s)" % [u_name, UiTheme.money(u_cost)], UiTheme.ACCENT))
			var u_text: String = str(next_upg.get("text", ""))
			if not u_text.is_empty():
				rows.append(_row("Benefit", u_text))
		else:
			rows.append(_row("Upgrades", "Fully upgraded", UiTheme.GOOD))

	var verdict: String = str(def.get("text", "Civic service facility serving the city."))
	return {
		"kind": Kind.BUILDING,
		"tile": tile,
		"title": title,
		"rows": rows,
		"likes": [],
		"dislikes": [],
		"verdict": verdict,
		"verdict_ok": true,
		"route": [] as Array[Vector2i],
		"service_sid": sid,
	}



## A slum home the city has put right.
static func improved_home(w: SimWorld, tile: Vector2i) -> Dictionary:
	var rows: Array[Dictionary] = [_row("People living here", str(int(w.slums.improved[tile])))]
	return {"kind": Kind.LAND, "tile": tile, "title": "Improved home", "rows": rows, "likes": [], "dislikes": [],
		"verdict": "This was a slum home. It has water, power and a paved path now.", "verdict_ok": true, "route": [] as Array[Vector2i]}


## A home people put up themselves.
static func slum(w: SimWorld, tile: Vector2i) -> Dictionary:
	var rows: Array[Dictionary] = [
		_row("People living here", str(int(w.slums.homes[tile]))),
		_row("Homes in all the slums", str(w.slums.homes.size())),
		_row("Fire cover", _service_word(w.coverage_fire_layer.get_value(tile.x, tile.y))),
		_row("Clinic reach", _service_word(w.coverage_health_layer.get_value(tile.x, tile.y))),
	]
	return {"kind": Kind.LAND, "tile": tile, "title": "Slum home", "rows": rows, "likes": [], "dislikes": [],
		"verdict": "These people lost their home or never had one, and built this near their work. Cheaper homes, Rent Help and jobs bring them indoors.",
		"verdict_ok": false, "route": [] as Array[Vector2i]}


static func _row(label: String, value: String, color: Color = UiTheme.TEXT) -> Dictionary:
	return {"label": label, "value": value, "color": color}


static func _factor(text: String, points: float) -> Dictionary:
	return {"text": text, "points": points}


static func age_text(months: int) -> String:
	if months < 1:
		return "new"
	var years: int = months / 12
	var rest: int = months % 12
	if years == 0:
		return "%d month%s" % [rest, "" if rest == 1 else "s"]
	if rest == 0:
		return "%d year%s" % [years, "" if years == 1 else "s"]
	return "%d year%s %d mo" % [years, "" if years == 1 else "s", rest]


## Every term of the desirability formula for this tile, as plain words with points (+ likes, - dislikes).
static func desirability_factors(w: SimWorld, tile: Vector2i, cat: int) -> Array[Dictionary]:
	var x: int = tile.x
	var y: int = tile.y
	var lv: float = w.land_value_layer.get_value(x, y)
	var pol: float = w.pollution_air_layer.get_value(x, y)
	var crm: float = w.crime_layer.get_value(x, y)
	var pb: float = w.park_layer.get_value(x, y)
	var traf: float = w.traffic_layer.get_value(x, y)
	var cov: float = (w.coverage_police_layer.get_value(x, y) + w.coverage_fire_layer.get_value(x, y) + w.coverage_health_layer.get_value(x, y) + w.coverage_education_layer.get_value(x, y)) * 0.25
	var rubbish: float = w.civics.garbage_stress * float(w.civics.get_part("garbage").get("value_penalty", 45.0))
	var out: Array[Dictionary] = []
	match cat:
		Zones.Category.RESIDENTIAL:
			out.append(_factor("Land value is %d" % roundi(lv), lv * 0.5))
			out.append(_factor("Police, fire, clinic and school cover", cov * 0.25))
			out.append(_factor("Parks nearby", pb * 0.15))
			out.append(_factor("Dirty air (%d)" % roundi(pol), -pol * 0.6))
			out.append(_factor("Crime (%d)" % roundi(crm), -crm * 0.3))
			out.append(_factor("Traffic outside (%d)" % roundi(traf), -traf * 0.2))
			out.append(_factor("Rubbish in the streets", -rubbish))
		Zones.Category.COMMERCIAL:
			out.append(_factor("Land value is %d" % roundi(lv), lv * 0.4))
			out.append(_factor("Passing customers (traffic %d)" % roundi(traf), minf(traf, 150.0) * 0.3))
			out.append(_factor("Services nearby", cov * 0.1))
			out.append(_factor("Crime (%d)" % roundi(crm), -crm * 0.3))
			out.append(_factor("Rubbish in the streets", -rubbish * 0.6))
		_:
			out.append(_factor("Cheap land (land value %d)" % roundi(lv), 128.0 - lv * 0.2))
	return out


static func _split(factors: Array[Dictionary]) -> Dictionary:
	var likes: Array[Dictionary] = []
	var dislikes: Array[Dictionary] = []
	for f: Dictionary in factors:
		if float(f["points"]) >= 1.0:
			likes.append(f)
		elif float(f["points"]) <= -1.0:
			dislikes.append(f)
	likes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["points"]) > float(b["points"]))
	dislikes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["points"]) < float(b["points"]))
	return {"likes": likes, "dislikes": dislikes}


static func _required(w: SimWorld, density: int, tier: int) -> float:
	return GrowthSystem._required_desirability(density, tier, w.tuning.get("desirability", {}) as Dictionary, GrowthSystem.crowding(w))


static func _service_word(v: float) -> String:
	if v >= 70.0:
		return "well served"
	if v >= COVERED:
		return "served"
	return "not served"


static func building(w: SimWorld, tile: Vector2i) -> Dictionary:
	var b: Dictionary = w.get_building_at(tile.x, tile.y)
	var o: Vector2i = b["origin"] as Vector2i
	var cat: int = int(b["zone_cat"])
	var density: int = clampi(int(b["density"]), 1, 3)
	var tier: int = clampi(int(b["tier"]), 1, 3)
	var abandoned: bool = bool(b.get("abandoned", false))
	var desir: float = w.get_building_inspection(tile.x, tile.y).get("desirability", 0.0)
	var rows: Array[Dictionary] = []
	rows.append(_row("Type", "%s %s, %s wealth" % [DENSITY[density], CAT_WORD[cat], WEALTH[tier]]))
	if cat == Zones.Category.RESIDENTIAL:
		rows.append(_row("People living here", str(int(b["residents"]))))
		var bid: int = int(b["id"])
		if w.aging.ages.has(bid):
			rows.append(_row("Age mix", "%d children · %d adults · %d elderly" % [
				w.aging.children(bid), w.aging.adults(bid), w.aging.elderly(bid)]))
		rows.append(_row("Rent for one person", "%s a month" % UiTheme.money(roundi(HousingSystem.rent_of(w, b)))))
		var room: float = HousingSystem.space_of(w, b)
		var cramped: bool = room < float(HousingSystem.part(w, "crowded_under", 13.0))
		rows.append(_row("Space for one person", "%d m²%s" % [roundi(room), ", cramped" if cramped else ""], UiTheme.WARN if cramped else UiTheme.TEXT))
		if roundi(float(b.get("homeless", 0.0))) > 0:
			rows.append(_row("Lost their home here", str(roundi(float(b["homeless"]))), UiTheme.BAD))
	else:
		rows.append(_row("Jobs", str(int(b["jobs"]))))
	if b.has("built_month"):
		rows.append(_row("Age", age_text(w.month_count - int(b["built_month"]))))
	var needed: float = _required(w, density, tier)
	var keep: float = _required(w, 1, 1) - float((w.tuning.get("desirability", {}) as Dictionary).get("keep_margin", 25.0))
	var happy_color: Color = UiTheme.GOOD if desir >= needed else (UiTheme.WARN if desir >= keep else UiTheme.BAD)
	rows.append(_row("How good this place is", "%d (needs %d to stay)" % [roundi(desir), roundi(keep)], happy_color))
	rows.append(_row("Power", "connected" if bool(b.get("has_power", true)) else "none", UiTheme.GOOD if bool(b.get("has_power", true)) else UiTheme.BAD))
	if density >= 2 or not bool(b.get("has_water", true)):
		rows.append(_row("Water", "connected" if bool(b.get("has_water", true)) else "none", UiTheme.GOOD if bool(b.get("has_water", true)) else UiTheme.BAD))
	var edu: float = w.coverage_education_layer.get_value(o.x, o.y)
	rows.append(_row("School reach", _service_word(edu)))
	if cat == Zones.Category.RESIDENTIAL:
		var mins: float = float(b.get("last_commute_minutes", -1.0))
		if mins >= 0.0:
			rows.append(_row("Commute to work", "%d min" % roundi(mins), UiTheme.GOOD if mins < 20.0 else (UiTheme.WARN if mins < 35.0 else UiTheme.BAD)))
		elif float(b.get("unemployed_ratio", 0.0)) > 0.5:
			rows.append(_row("Commute to work", "no job reachable", UiTheme.BAD))
	var split: Dictionary = _split(desirability_factors(w, o, cat))
	var verdict: PackedStringArray = PackedStringArray()
	if abandoned:
		verdict.append("Abandoned. People left because:")
	if cat != Zones.Category.RESIDENTIAL and w.parking.short_at(o):
		verdict.append("Not enough parking round here. Build a car park or garage, or bring public transport closer.")
	if w.goods.cut_off.has(int(b.get("id", -1))):
		verdict.append("No deliveries can get through. Join this road to factories, shops or a road out of the city.")
	if not bool(b.get("has_power", true)):
		verdict.append("There is no power. Connect a power plant by road or power line.")
	if density >= 2 and not bool(b.get("has_water", true)):
		verdict.append("There is no water. Connect a water tower or pump by road or pipe.")
	if cat == Zones.Category.RESIDENTIAL and float(b.get("unemployed_ratio", 0.0)) > 0.5:
		verdict.append("%d%% of the workers here cannot reach a job. Zone shops or industry nearby." % roundi(float(b["unemployed_ratio"]) * 100.0))
	if desir < keep:
		var worst: String = ""
		if not (split["dislikes"] as Array).is_empty():
			worst = " The biggest problem: %s (%d points)." % [str(((split["dislikes"] as Array)[0] as Dictionary)["text"]).to_lower(), roundi(float(((split["dislikes"] as Array)[0] as Dictionary)["points"]))]
		verdict.append("The area scores %d but %d is needed to stay.%s" % [roundi(desir), roundi(keep), worst])
	if abandoned and verdict.size() == 1:
		verdict.append("Nothing is wrong now. It will fill up again in a few months.")
	var ok: bool = verdict.is_empty()
	var route: Array[Vector2i] = []
	if cat == Zones.Category.RESIDENTIAL:
		route = commute_route(w, b)
	return {
		"kind": Kind.BUILDING, "tile": o, "title": str(b.get("name", "Building")), "category": cat, "density": density, "tier": tier,
		"abandoned": abandoned, "rows": rows, "likes": split["likes"], "dislikes": split["dislikes"],
		"verdict": "Everything is fine here." if ok else "\n".join(verdict), "verdict_ok": ok, "route": route,
	}


## The road path from this home to the jobs its people drive to, from the latest traffic run.
static func commute_route(w: SimWorld, b: Dictionary) -> Array[Vector2i]:
	var lid: int = int(b.get("lot_id", -1))
	if not w.lot_subdivider.lots.has(lid):
		return []
	var start: Vector2i = (w.lot_subdivider.lots[lid] as Dictionary)["road_tile"] as Vector2i
	var best: Array[Vector2i] = []
	var best_trips: int = 0
	for p: Dictionary in w.traffic.trip_paths:
		var tiles: Array[Vector2i] = p["tiles"] as Array[Vector2i]
		if tiles.is_empty() or tiles[0] != start:
			continue
		if int(p["trips"]) > best_trips:
			best_trips = int(p["trips"])
			best = tiles
	return best


static func road(w: SimWorld, tile: Vector2i) -> Dictionary:
	var type_id: String = w.road_graph.get_road_type(tile)
	var def: Dictionary = w.road_graph.get_road_def(type_id)
	var eid: int = w.road_graph.get_edge_for_tile(tile)
	var rows: Array[Dictionary] = []
	rows.append(_row("Type", str(def.get("name", type_id))))
	rows.append(_row("Speed limit", "%d km/h" % roundi(float(def.get("speed_kph", 30.0)))))
	if w.road_graph.extras.no_trucks.has(tile):
		rows.append(_row("Trucks", "banned", UiTheme.WARN))
	if w.road_graph.is_junction(tile):
		var jinfo: Dictionary = w.road_graph.junction_info(tile, w.traffic.node_volumes)
		var cname: String = str((RoadGraph.CONTROLS[w.road_graph.junction_control(tile)] as Dictionary)["name"])
		rows.append(_row("Junction control", cname))
		if not jinfo.is_empty() and float(jinfo["volume"]) > 0.0:
			var jr: float = float(jinfo["ratio"])
			rows.append(_row("Junction load", "%d%% full, %d s wait" % [roundi(jr * 100.0), roundi(float(jinfo["delay_min"]) * 60.0)], UiTheme.GOOD if jr < 0.7 else (UiTheme.WARN if jr <= 1.0 else UiTheme.BAD)))
	var route: Array[Vector2i] = []
	var verdict: String = "This road is quiet."
	var ok: bool = true
	var factors: Array[Dictionary] = []
	if eid >= 0:
		var edge: Dictionary = w.road_graph.edges[eid]
		var cap: float = maxf(1.0, float(edge.get("capacity", def.get("capacity", 400.0))))
		var vol: float = float(w.traffic.edge_volumes.get(eid, 0.0))
		var load_pct: int = roundi(vol / cap * 100.0)
		rows.append(_row("Cars per day", "%d of %d it can carry" % [roundi(vol), roundi(cap)]))
		rows.append(_row("How full it is", "%d%%" % load_pct, UiTheme.GOOD if load_pct < 70 else (UiTheme.WARN if load_pct <= 100 else UiTheme.BAD)))
		rows.append(_row("Time to cross", "%.1f min" % w.road_graph.get_edge_minutes(eid, vol)))
		if bool(edge["bus_lane"]):
			rows.append(_row("Bus lane", "%.1f min to cross by bus" % w.road_graph.bus_minutes(edge["tiles"] as Array, 0, (edge["tiles"] as Array).size() - 1, w.traffic.edge_volumes), UiTheme.GOOD))
		var users: int = 0
		var from_res: int = 0
		for p: Dictionary in w.traffic.trip_paths:
			if (p["tiles"] as Array[Vector2i]).has(tile):
				users += int(p["trips"])
		if users > 0:
			rows.append(_row("People who use it", str(users)))
			from_res = users
		route = edge["tiles"] as Array[Vector2i]
		if load_pct > 100:
			ok = false
			verdict = "Jammed: %d%% full. Cars crawl here. Widen it, or build a second road beside it so the cars can split." % load_pct
		elif load_pct > 70:
			ok = false
			verdict = "Getting busy at %d%% full. A few more homes or shops nearby and it will jam." % load_pct
		elif from_res > 0:
			verdict = "Plenty of room. %d people use this road." % from_res
	elif w.road_graph.nodes.has(tile) and w.road_graph.get_neighbor_mask(tile) != 0:
		# Where roads meet or end the tile belongs to a node of the network, not to one road.
		if w.road_graph.is_junction(tile):
			var at: Dictionary = w.road_graph.junction_info(tile, w.traffic.node_volumes)
			var full: float = float(at.get("ratio", 0.0))
			ok = full <= 0.7
			verdict = "This junction is quiet."
			if full > 1.0:
				verdict = "This junction is over its limit, so cars queue here. Traffic lights carry more than stop signs, and a roundabout flows well."
			elif full > 0.7:
				verdict = "This junction is getting busy."
	else:
		rows.append(_row("Connection", "not joined to the network", UiTheme.WARN))
		verdict = "This piece is not part of a road network yet."
		ok = false
	var power: bool = int(w.utilities.power_layer.get_value(tile.x, tile.y)) == 1
	rows.append(_row("Carries power and water", "yes" if power else "no", UiTheme.GOOD if power else UiTheme.MUTED))
	return {"kind": Kind.ROAD, "tile": tile, "title": str(def.get("name", "Road")), "rows": rows, "likes": [], "dislikes": factors,
			"verdict": verdict, "verdict_ok": ok, "route": route}


static func land(w: SimWorld, tile: Vector2i) -> Dictionary:
	var x: int = tile.x
	var y: int = tile.y
	var rows: Array[Dictionary] = []
	var title: String = "Empty land"
	if w.terrain.is_water_tile(x, y):
		return {"kind": Kind.LAND, "tile": tile, "title": "Water", "rows": [_row("Depth", "can't build here")], "likes": [], "dislikes": [],
				"verdict": "Water. Land beside it is worth more.", "verdict_ok": true, "route": []}
	var zone: int = int(w.zone_layer.get_value(x, y))
	var cat: int = Zones.category_of(zone)
	var density: int = Zones.density_of(zone)
	if zone != Zones.Type.NONE:
		title = "%s zone, %s" % [CAT_WORD[cat].capitalize(), ["", "small", "medium", "large"][density]]
	rows.append(_row("Land value", str(roundi(w.land_value_layer.get_value(x, y)))))
	var pol: float = w.pollution_air_layer.get_value(x, y)
	rows.append(_row("Air pollution", str(roundi(pol)), UiTheme.GOOD if pol < 15.0 else (UiTheme.WARN if pol < 30.0 else UiTheme.BAD)))
	rows.append(_row("Crime", str(roundi(w.crime_layer.get_value(x, y)))))
	var power: bool = int(w.utilities.power_layer.get_value(x, y)) == 1
	var water: bool = int(w.utilities.water_layer.get_value(x, y)) == 1
	rows.append(_row("Power", "reaches here" if power else "none", UiTheme.GOOD if power else UiTheme.MUTED))
	rows.append(_row("Water", "reaches here" if water else "none", UiTheme.GOOD if water else UiTheme.MUTED))
	var reasons: PackedStringArray = PackedStringArray()
	var split: Dictionary = {"likes": [], "dislikes": []}
	if zone == Zones.Type.NONE:
		reasons.append("Not zoned, so nothing will be built here. Paint a zone beside a road.")
	else:
		var lot: Dictionary = _lot_at(w, tile)
		if lot.is_empty():
			# Zoned land behind a plot is that building's garden, so speak about the plot.
			lot = w.lot_subdivider.yard_owner(x, y)
			if not lot.is_empty():
				rows.append(_row("Used as", "yard of the plot in front"))
		var fx: Vector2i = lot["origin"] as Vector2i if not lot.is_empty() else tile
		if lot.is_empty():
			reasons.append("No street reaches this spot. Buildings start beside a road, so build a road closer.")
		elif not w.lot_subdivider.lot_touches_road(lot, w.road_graph):
			reasons.append("No road touches this lot. Buildings need to face a road.")
		if not w.lot_has_power(fx):
			reasons.append("No power reaches here. Connect it to a power plant.")
		if density >= 2 and not w.lot_has_water(fx):
			reasons.append("No water reaches here, and medium and large buildings need it.")
		var desir: float = GrowthSystem._sample_desirability(w, fx, cat)
		var need: float = _required(w, density, 1)
		split = _split(desirability_factors(w, fx, cat))
		if desir < need:
			var tail: String = ""
			if not (split["dislikes"] as Array).is_empty():
				tail = " Biggest problem: %s." % str(((split["dislikes"] as Array)[0] as Dictionary)["text"]).to_lower()
			reasons.append("The place scores %d but %d is needed for this size.%s" % [roundi(desir), roundi(need), tail])
		var demand: float = 0.0
		for t: int in range(1, 4):
			demand = maxf(demand, w.demand_model.get_tier_demand(cat, t))
		if demand <= 0.0:
			reasons.append("Nobody wants more %s right now, so nothing is being built." % CAT_WORD[cat])
		for key: String in held_keys_for(cat):
			if w.demand_model.held_back.has(key):
				reasons.append("Growth is held back for now. " + str(DemandModel.LIMIT_HELP.get(key, "")))
		if reasons.is_empty():
			reasons.append("Everything needed is here. A building should appear soon.")
	return {"kind": Kind.LAND, "tile": tile, "title": title, "rows": rows, "likes": split["likes"], "dislikes": split["dislikes"],
			"verdict": "\n".join(reasons), "verdict_ok": false, "route": []}


## The growth limits that can stop this kind of zone from growing.
static func held_keys_for(cat: int) -> Array[String]:
	match cat:
		Zones.Category.RESIDENTIAL:
			return ["homes"] as Array[String]
		Zones.Category.COMMERCIAL:
			return ["shops", "offices"] as Array[String]
		Zones.Category.INDUSTRIAL:
			return ["industry"] as Array[String]
	return [] as Array[String]


static func _lot_at(w: SimWorld, tile: Vector2i) -> Dictionary:
	for lot_v: Variant in w.lot_subdivider.lots.values():
		var lot: Dictionary = lot_v as Dictionary
		if Rect2i(lot["origin"] as Vector2i, lot["size"] as Vector2i).has_point(tile):
			return lot
	return {}
