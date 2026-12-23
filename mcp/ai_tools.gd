class_name AiTools
extends RefCounted
## What an AI player can see and do. Every change goes through the CommandBus like a click of the player, with the same prices,
## locks and refusals, so an AI can't cheat. The names and fields are described in mcp/ai_tools.json.
## Answers are {"text": "..."} or {"error": "..."}, in words a language model can act on.

const TOOLS_PATH: String = "res://mcp/ai_tools.json"
const MAX_MAP_SIDE: int = 80
const OVERVIEW_SIDE: int = 64
const USES: Dictionary = {"homes": "RESIDENTIAL", "shops": "COMMERCIAL", "industry": "INDUSTRIAL"}
const LEGEND: String = "~ water  . empty land  # road  % highway  h s i empty zone for homes, shops, industry  H S I homes, shops, industry that stand there  x abandoned  P power plant  W water supply  - power line  B public building or mine"

var world: SimWorld


static func definitions() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(TOOLS_PATH))
	return parsed as Dictionary if parsed is Dictionary else {}


## True for tools that only look, so they need no copy of the city first.
static func only_looks(tool_name: String) -> bool:
	return tool_name.begins_with("look_at") or tool_name in ["city_report", "list_things_to_build", "traffic_report", "take_picture"]


## Everything that needs only the city. The tools with time, speed and pictures are in AiPlayer.
func call_tool(tool_name: String, a: Dictionary) -> Dictionary:
	match tool_name:
		"city_report":
			return _say(report())
		"look_at_map":
			return _map(a)
		"look_at_tile":
			return _tile(a)
		"list_things_to_build":
			return _list(str(a.get("kind", "")))
		"traffic_report":
			return _say(_traffic())
		"build_road":
			return _road(a)
		"zone":
			return _zone(a)
		"build":
			return _build(a)
		"bulldoze":
			var rect: Rect2i = _rect(a)
			if not rect.has_area():
				return _outside()
			return _do(func() -> bool: return world.command_bus.bulldoze(rect), "Cleared", "There is nothing to remove there")
		"undo":
			return {"text": world.undo_history.undo() + _money()}
		"set_tax":
			return _tax(a)
		"set_funding":
			var department: String = str(a.get("department", ""))
			return _do(func() -> bool: return world.command_bus.set_funding(department, _number(a, "percent", 100.0) / 100.0), "%s gets %d%% of what it asks for" % [department.capitalize(), roundi(world.budget.get_funding(department) * 100.0)], "Unknown department", func() -> String: return "%s now gets %d%%" % [department.capitalize(), roundi(world.budget.get_funding(department) * 100.0)])
		"set_rule":
			var rule: Dictionary = world.policies.get_def(str(a.get("id", "")))
			if rule.is_empty():
				return {"error": "Unknown rule. See list_things_to_build with kind rules"}
			var on: bool = _flag(a, "on")
			return _do(func() -> bool: return world.command_bus.set_policy(str(rule["id"]), on), "%s is %s" % [str(rule["name"]), "on" if on else "off"], "%s is already %s" % [str(rule["name"]), "on" if on else "off"])
		"take_loan":
			var amount: int = int(_number(a, "amount", 0.0))
			if not BudgetSystem.LOAN_SIZES.has(amount):
				return {"error": "The bank lends 10000, 25000 or 60000"}
			return _do(func() -> bool: return world.command_bus.take_loan(amount), "The bank paid out", "The bank refused")
		"trade_with_neighbours":
			var blocks: int = clampi(int(_number(a, "blocks", 0.0)), 0, NeighbourSystem.MAX_PER_KIND)
			return _do(func() -> bool: return world.command_bus.set_deal(str(a.get("deal", "")), blocks), "Agreed: %d blocks a month" % blocks, "Unknown deal")
		"change_junction":
			return _junction(a)
		"build_transport_line":
			return _line(a)
		"remove_transport_line":
			return _do(func() -> bool: return world.command_bus.remove_transit_line(int(_number(a, "line", -1.0))), "The line is gone", "No such line")
	return {"error": "Unknown tool: %s" % tool_name}


# ---------------------------------------------------------------- Looking

func report() -> Dictionary:
	var d: DemandModel = world.demand_model
	var b: BudgetSystem = world.budget
	var power: Dictionary = world.utilities.get_balance(world, "power_plant")
	var water: Dictionary = world.utilities.get_balance(world, "water_source")
	var next: Dictionary = world.milestones.next_milestone(d.pop_total)
	var advice: Array[Dictionary] = []
	for item: Dictionary in Advisors.advise(world):
		if int(item["severity"]) >= Advisors.Severity.INFO:
			var line: Dictionary = {"from": Advisors.TITLES[int(item["advisor"])], "urgency": ["", "worth knowing", "soon", "urgent"][int(item["severity"])]}
			for key: String in ["text"]:
				if item.has(key):
					line[key] = str(item[key])
			if item.get("tile") is Vector2i and (item["tile"] as Vector2i).x >= 0:
				line["tile"] = _xy(item["tile"] as Vector2i)
			advice.append(line)
	var out: Dictionary = {
		"city": world.city_name, "date": UiTheme.date_text(world.month_count), "map": {"width": world.width, "height": world.height},
		"people": d.pop_total, "jobs": {"shops_and_offices": d.jobs_c, "industry": d.jobs_i}, "workers_without_a_job": world.traffic.unemployed_workers,
		"money": world.funds, "money_last_month": {"change": b.last_net, "taxes": b.last_tax_income, "services_cost": b.last_service_upkeep, "power_and_water_cost": b.last_utility_upkeep, "roads_cost": b.last_road_upkeep, "city_staff_cost": b.last_staff_cost, "loans_cost": b.last_loan_cost, "rules_cost": b.last_policy_cost},
		"loans": b.loans.size(),
		"demand": {"homes": _demand(d.bar_r), "shops": _demand(d.bar_c), "industry": _demand(d.bar_i)},
		"power": power, "water": water,
		"people_like_the_mayor": roundi(world.civics.rating), "health": roundi(world.civics.health), "education": roundi(world.civics.education),
		"taxes_percent": {"homes": _taxes(Zones.Category.RESIDENTIAL), "shops": _taxes(Zones.Category.COMMERCIAL), "industry": _taxes(Zones.Category.INDUSTRIAL), "offices": d.kind_tax.get("offices", 9.0), "farming": d.kind_tax.get("farming", 9.0)},
		"rules_on": world.policies.active, "joined_by_road_to": world.neighbours.connected, "trade": world.neighbours.deals,
		"advice": advice,
	}
	var held: Array[String] = []
	for key: String in d.held_back:
		held.append(str(DemandModel.LIMIT_HELP.get(key, key)))
	if not held.is_empty():
		out["growth_is_held_back"] = held
	if not next.is_empty():
		out["next_milestone"] = {"name": str(next["name"]), "people": int(next["population"]), "opens": next.get("unlocks", [])}
	if world.buildings.is_empty() and world.road_graph.road_tiles.is_empty():
		out["good_place_to_start"] = _xy(world.terrain.find_start_tile())
	return out


func _map(a: Dictionary) -> Dictionary:
	var rect: Rect2i = Rect2i(0, 0, world.width, world.height)
	if a.has("x") or a.has("y") or a.has("width") or a.has("height"):
		rect = Rect2i(int(_number(a, "x", 0.0)), int(_number(a, "y", 0.0)), int(_number(a, "width", 40.0)), int(_number(a, "height", 40.0))).intersection(rect)
	if not rect.has_area():
		return _outside()
	var longest: int = maxi(rect.size.x, rect.size.y)
	var step: int = 1 if longest <= MAX_MAP_SIDE else ceili(float(longest) / OVERVIEW_SIDE)
	var show: String = str(a.get("show", "built"))
	var layers: Dictionary = {"land_value": world.land_value_layer, "pollution": world.pollution_air_layer, "crime": world.crime_layer, "traffic": world.traffic_layer}
	if not (show in ["built", "no_power", "no_water"] or layers.has(show)):
		return {"error": "show can be built, no_power, no_water, %s" % ", ".join(PackedStringArray(layers.keys()))}
	var lines: PackedStringArray = []
	var tiles: String = "one character is one tile" if step == 1 else "one character is %d x %d tiles, look closer before you build" % [step, step]
	lines.append("%s, x %d to %d, y %d to %d, %s." % [show, rect.position.x, rect.end.x - 1, rect.position.y, rect.end.y - 1, tiles])
	var ruler: String = "      "
	var x: int = rect.position.x
	while x < rect.end.x:
		if (x - rect.position.x) % (10 * step) == 0:
			ruler += str(x).rpad(10)
		x += step
	var top: float = 1.0
	if layers.has(show):
		for y: int in range(rect.position.y, rect.end.y, step):
			for tx: int in range(rect.position.x, rect.end.x, step):
				top = maxf(top, (layers[show] as GridLayer).get_value(tx, y))
		lines.append("0 is none, 9 is %d, the highest here. ~ water" % roundi(top))
	elif show == "built":
		lines.append(LEGEND)
	else:
		lines.append("! a zone or building without %s. Everything else: %s" % [show.trim_prefix("no_"), LEGEND])
	lines.append(ruler)
	for y: int in range(rect.position.y, rect.end.y, step):
		var row: String = str(y).lpad(4) + "  "
		for tx: int in range(rect.position.x, rect.end.x, step):
			if layers.has(show):
				row += "~" if world.terrain.is_water_tile(tx, y) else str(clampi(roundi((layers[show] as GridLayer).get_value(tx, y) / top * 9.0), 0, 9))
			else:
				row += _block_char(tx, y, step, show)
		lines.append(row)
	return {"text": "\n".join(lines)}


## The most common thing in a block of tiles; what people built counts before land and water.
func _block_char(x: int, y: int, step: int, show: String) -> String:
	if step == 1:
		return _tile_char(x, y, show)
	var counts: Dictionary = {}
	for ty: int in range(y, mini(y + step, world.height)):
		for tx: int in range(x, mini(x + step, world.width)):
			var c: String = _tile_char(tx, ty, show)
			counts[c] = int(counts.get(c, 0)) + {"~": 1, ".": 1, "#": 30}.get(c, 50) if c != "!" else 1000
	var best: String = "."
	for c: String in counts:
		if int(counts[c]) > int(counts.get(best, 0)):
			best = c
	return best


func _tile_char(x: int, y: int, show: String) -> String:
	var t: Vector2i = Vector2i(x, y)
	var i: int = y * world.width + x
	if world.road_graph.has_road(t):
		return "%" if world.road_graph.get_road_type(t) == "highway" else "#"
	if world.utilities.tile_to_utility[i] >= 0:
		var kind: String = str((world.utilities.utility_buildings[world.utilities.tile_to_utility[i]] as Dictionary)["kind"])
		return "P" if kind == "power_plant" else ("W" if kind == "water_source" else "B")
	if world.services.tile_to_service[i] >= 0:
		return "B"
	var zone: int = int(world.zone_layer.get_value(x, y))
	var b: Dictionary = world.get_building_at(x, y)
	if zone != Zones.Type.NONE or not b.is_empty():
		if show == "no_power" and int(world.utilities.power_layer.get_value(x, y)) != 1 or show == "no_water" and int(world.utilities.water_layer.get_value(x, y)) != 1:
			return "!"
		if bool(b.get("abandoned", false)):
			return "x"
		var letter: String = ["?", "h", "s", "i"][Zones.category_of(zone) if b.is_empty() else int(b["zone_cat"])]
		return letter if b.is_empty() else letter.to_upper()
	if int(world.utilities.power_lines.get_value(x, y)) == 1:
		return "-"
	return "~" if world.terrain.is_water_tile(x, y) else "."


func _tile(a: Dictionary) -> Dictionary:
	var t: Vector2i = _tile_of(a)
	if not _inside(t):
		return _outside()
	var q: Dictionary = Query.at(world, t)
	var lines: PackedStringArray = [str(q.get("title", "Nothing here"))]
	for row_v: Variant in (q.get("rows", []) as Array):
		lines.append("%s: %s" % [str((row_v as Dictionary)["label"]), str((row_v as Dictionary)["value"])])
	for f_v: Variant in (q.get("likes", []) as Array) + (q.get("dislikes", []) as Array):
		lines.append("%s (%+d)" % [str((f_v as Dictionary)["text"]), roundi(float((f_v as Dictionary)["points"]))])
	lines.append(str(q.get("verdict", "")))
	return {"text": "\n".join(lines)}


func _list(kind: String) -> Dictionary:
	var out: Array[Dictionary] = []
	match kind:
		"roads":
			for id: String in world.road_graph.road_defs:
				out.append(_entry(id, world.road_graph.get_road_def(id), ["cost", "upkeep", "speed_kph", "capacity"]))
		"power_and_water", "resources_and_industry":
			for id: String in world.utilities.defs:
				var def: Dictionary = world.utilities.get_def(id)
				if (str(def.get("kind", "")) in ["power_plant", "water_source", "power_line", "water_pipe"]) == (kind == "power_and_water"):
					out.append(_entry(id, def, ["kind", "cost", "upkeep", "capacity", "size", "pollution", "requires_water", "resource", "recipe", "materials"]))
		"services":
			for id: String in world.services.defs:
				var entry: Dictionary = world.services.get_def(id).duplicate()
				for key: String in ["id", "name", "population"]:
					entry.erase(key)
				out.append(_entry(id, world.services.get_def(id), PackedStringArray(entry.keys())))
		"public_transport":
			for id: String in world.transit.defs:
				out.append(_entry(id, world.transit.get_def(id), ["text", "stop_cost", "track_cost", "vehicle_cost", "min_stops", "capacity", "walk_radius"]))
		"rules":
			for def: Dictionary in world.policies.defs:
				var rule: Dictionary = {"id": def["id"], "name": def["name"], "text": def.get("text", ""), "effects": def.get("effects", {}), "cost_a_month_now": PolicySystem.monthly_cost_of(def, world.demand_model.pop_total), "on": world.policies.is_active(str(def["id"]))}
				if world.demand_model.pop_total < int(def.get("population", 0)) and world.milestones.enforce_unlocks:
					rule["opens_at_people"] = int(def["population"])
				out.append(rule)
		_:
			return {"error": "kind can be roads, power_and_water, services, public_transport, rules or resources_and_industry"}
	return _say(out)


func _entry(id: String, def: Dictionary, fields: Array) -> Dictionary:
	var out: Dictionary = {"id": id, "name": str(def.get("name", id))}
	for key: String in fields:
		if def.has(key):
			out[key] = def[key]
	if not world.milestones.is_unlocked(id):
		out["locked"] = true
		for m: Dictionary in world.milestones.milestones:
			if (m.get("unlocks", []) as Array).has(id):
				out["opens_at_people"] = int(m["population"])
	return out


func _traffic() -> Dictionary:
	var jams: Array[Dictionary] = []
	for j: Dictionary in TrafficPanel.worst_junctions(world, 10):
		jams.append({"tile": _xy(j["tile"] as Vector2i), "control": str(j["control"]), "full_percent": roundi(float(j["ratio"]) * 100.0), "wait_seconds": roundi(float(j["delay_min"]) * 60.0)})
	var lines: Array[Dictionary] = []
	for line_v: Variant in world.transit.lines.values():
		var line: Dictionary = line_v as Dictionary
		lines.append({"line": int(line["id"]), "mode": line["mode"], "name": line["name"], "stops": (line["stops"] as Array).map(_xy), "vehicles": line["vehicles"], "riders_a_day": roundi(float(line["daily_riders"])), "full_percent": roundi(float(line["load"]) * 100.0), "income_last_month": line["income"], "cost_last_month": line["cost"], "broken": line["broken"]})
	return {"worst_junctions": jams, "average_way_to_work_minutes": roundi(world.civics.avg_commute), "workers": world.traffic.total_workers, "workers_without_a_job": world.traffic.unemployed_workers, "transport_lines": lines}


# ---------------------------------------------------------------- Building

func _road(a: Dictionary) -> Dictionary:
	var from: Vector2i = _point(a.get("from"))
	var to: Vector2i = _point(a.get("to"))
	if not _inside(from) or not _inside(to):
		return _outside()
	var type: String = str(a.get("type", "street"))
	var shape: String = str(a.get("shape", "straight"))
	if not world.road_graph.road_defs.has(type) or not shape in ["straight", "curve"]:
		return {"error": "type can be street, road, avenue or highway, and shape straight or curve"}
	return _do(func() -> bool: return world.command_bus.place_shaped_road(from, to, type, shape, _flag(a, "one_way"), "ground", Vector2i(-1, -1), _flag(a, "upgrade")), "Built the %s" % type, "No road could be built there")


func _zone(a: Dictionary) -> Dictionary:
	var rect: Rect2i = _rect(a)
	if not rect.has_area():
		return _outside()
	var use: String = str(a.get("use", ""))
	var density: String = str(a.get("density", "low")).to_upper()
	var type: int = Zones.Type.NONE
	if use != "none":
		var key: String = "%s_%s" % [USES.get(use, "?"), density]
		if not Zones.Type.has(key):
			return {"error": "use can be homes, shops, industry or none, and density low, medium or high"}
		type = int(Zones.Type[key])
	var streets: bool = type != Zones.Type.NONE and _flag(a, "small_streets")
	var roads: int = world.road_graph.road_tiles.size()
	var result: Dictionary = _do(func() -> bool: return world.command_bus.zone_area(rect, type, streets), "Zoned", "Nothing changed there")
	if result.has("text") and streets and world.road_graph.road_tiles.size() == roads:
		result["text"] = str(result["text"]) + " No small streets were laid: they need an empty rectangle with a road along its edge and no road inside."
	if result.has("text") and type != Zones.Type.NONE:
		# A zone without road or power is the mistake a new player makes most, so the answer says it at once.
		var lots: int = 0
		var dark: int = 0
		for lot_v: Variant in world.lot_subdivider.lots.values():
			var lot: Dictionary = lot_v as Dictionary
			if rect.has_point(lot["origin"] as Vector2i):
				lots += 1
				dark += 0 if world.lot_has_power(lot["origin"] as Vector2i) else 1
		result["text"] = str(result["text"]) + " %d building plots." % lots
		if lots == 0:
			result["text"] = str(result["text"]) + " Nothing can grow here yet: no road is close enough."
		elif dark > 0:
			result["text"] = str(result["text"]) + " %d of them have no power. Join them by road or power line to a power plant with power to spare." % dark
	return result


func _build(a: Dictionary) -> Dictionary:
	var t: Vector2i = _tile_of(a)
	if not _inside(t):
		return _outside()
	var id: String = str(a.get("id", ""))
	var def: Dictionary = world.utilities.get_def(id) if world.utilities.has_def(id) else world.services.get_def(id)
	var result: Dictionary = _do(func() -> bool: return world.command_bus.place_service(t, id), "Built: %s" % str(def.get("name", id)), "It can't be built there")
	if result.has("text") and not id in ["power_line", "water_pipe"] and not _beside_road(t, def):
		result["text"] = str(result["text"]) + " It does not touch a road, so it serves nobody yet. Build a road to it, or undo."
	return result


func _beside_road(t: Vector2i, def: Dictionary) -> bool:
	var wide: Array = def.get("size", [1, 1]) as Array
	var area: Rect2i = Rect2i(t, Vector2i(int(wide[0]), int(wide[1])))
	for y: int in range(area.position.y - 1, area.end.y + 1):
		for x: int in range(area.position.x - 1, area.end.x + 1):
			var beside: bool = (x >= area.position.x and x < area.end.x) != (y >= area.position.y and y < area.end.y)
			if beside and world.road_graph.has_road(Vector2i(x, y)):
				return true
	return false


func _tax(a: Dictionary) -> Dictionary:
	var who: String = str(a.get("who", ""))
	var percent: float = clampf(_number(a, "percent", 9.0), 0.0, 20.0)
	if who in ["offices", "farming"]:
		return _do(func() -> bool: return world.command_bus.dispatch(CommandBus.CommandType.SET_TAX, {"kind": who, "pct": percent}), "Tax for %s is %.1f%%" % [who, percent], "The tax could not be changed")
	if not USES.has(who):
		return {"error": "who can be homes, shops, industry, offices or farming"}
	var level: int = ["all", "low", "middle", "high"].find(str(a.get("wealth", "all")))
	if level < 0:
		return {"error": "wealth can be low, middle, high or all"}
	var cat: int = int(Zones.Category[USES[who]])
	return _do(func() -> bool:
		var ok: bool = true
		for tier: int in ([1, 2, 3] if level == 0 else [level]):
			ok = world.command_bus.set_tax_rate(cat, tier, percent) and ok
		return ok, "Tax for %s is %.1f%%" % [who, percent], "The tax could not be changed")


func _junction(a: Dictionary) -> Dictionary:
	var t: Vector2i = _tile_of(a)
	if not _inside(t):
		return _outside()
	var to: String = str(a.get("to", ""))
	if to == "roundabout":
		return _do(func() -> bool: return world.command_bus.place_roundabout(t), "Built a roundabout", "A roundabout doesn't fit there")
	if not to in ["lights", "stop", "free"]:
		return {"error": "to can be lights, stop, free or roundabout"}
	return _do(func() -> bool: return world.command_bus.set_junction(t, to), "The junction now has: %s" % str((RoadGraph.CONTROLS[to] as Dictionary)["name"]).to_lower(), "There is no junction on that tile")


func _line(a: Dictionary) -> Dictionary:
	var stops: Array[Vector2i] = []
	if a.get("stops") is Array:
		for s_v: Variant in (a["stops"] as Array):
			stops.append(_point(s_v))
	for t: Vector2i in stops:
		if not _inside(t):
			return _outside()
	var vehicles: int = int(_number(a, "vehicles", 2.0))
	return _do(func() -> bool: return world.command_bus.build_transit_line(str(a.get("mode", "")), stops, vehicles, str(a.get("name", ""))), "The line runs", "The line can't be built")


## Runs one command and says what it cost, or why the game refused it.
func _do(command: Callable, done: String, refused: String, after: Callable = Callable()) -> Dictionary:
	world.last_action_error = ""
	var before: int = world.funds
	if not bool(command.call()):
		return {"error": world.last_action_error if not world.last_action_error.is_empty() else refused}
	var cost: int = before - world.funds
	return {"text": (str(after.call()) if after.is_valid() else done) + ("." if cost == 0 else ", for $%d." % cost if cost > 0 else ", $%d came in." % -cost) + _money()}


func _money() -> String:
	return " Money: $%d." % world.funds


# ---------------------------------------------------------------- Reading what the AI sent

func _say(v: Variant) -> Dictionary:
	return {"text": JSON.stringify(tidy(v))}


## Numbers from the data files arrive as 200.0. Whole ones read better, and cost the AI less, as 200.
static func tidy(v: Variant) -> Variant:
	if v is float:
		return int(v) if is_equal_approx(v as float, roundf(v as float)) else snappedf(v as float, 0.01)
	if v is Array:
		return (v as Array).map(func(item: Variant) -> Variant: return tidy(item))
	if v is Dictionary:
		var out: Dictionary = {}
		for key: Variant in (v as Dictionary):
			out[key] = tidy((v as Dictionary)[key])
		return out
	return v


static func _xy(t: Vector2i) -> Dictionary:
	return {"x": t.x, "y": t.y}


static func _demand(bar: float) -> String:
	return "%s (%d)" % ["high" if bar > 0.5 else "some" if bar > 0.1 else "none" if bar > -0.1 else "too many already", roundi(bar * 100.0)]


func _taxes(cat: int) -> Dictionary:
	return {"low": world.demand_model.get_tax_rate(cat, 1), "middle": world.demand_model.get_tax_rate(cat, 2), "high": world.demand_model.get_tax_rate(cat, 3)}


static func _number(a: Dictionary, key: String, fallback: float) -> float:
	var v: Variant = a.get(key)
	if v is String and (v as String).is_valid_float():
		v = (v as String).to_float()
	if not (v is float or v is int) or not is_finite(float(v)):
		return fallback
	return clampf(float(v), -1e9, 1e9)


static func _flag(a: Dictionary, key: String) -> bool:
	return str(a.get(key, false)).to_lower() == "true"


static func _point(v: Variant) -> Vector2i:
	return _tile_of(v as Dictionary) if v is Dictionary else Vector2i(-1, -1)


static func _tile_of(a: Dictionary) -> Vector2i:
	return Vector2i(int(_number(a, "x", -1.0)), int(_number(a, "y", -1.0)))


## The part of the wanted rectangle that is on the map.
func _rect(a: Dictionary) -> Rect2i:
	var t: Vector2i = _tile_of(a)
	var sz: Vector2i = Vector2i(int(_number(a, "width", 0.0)), int(_number(a, "height", 0.0)))
	if not _inside(t) or sz.x < 1 or sz.y < 1:
		return Rect2i()
	return Rect2i(t, sz).intersection(Rect2i(0, 0, world.width, world.height))


func _inside(t: Vector2i) -> bool:
	return world.terrain.in_tile_bounds(t.x, t.y)


func _outside() -> Dictionary:
	return {"error": "That is not on the map. x goes from 0 to %d and y from 0 to %d, and a rectangle needs a width and height" % [world.width - 1, world.height - 1]}
