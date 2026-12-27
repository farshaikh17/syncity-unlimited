class_name NewsEngine
extends RefCounted
## Picks ticker lines that fit what is really happening in the city. A line is never shown again
## until 40 other lines have been shown.

const NO_REPEAT: int = 40

const MORE_PATH: String = "res://data/city_news.json"

static var _all: Array = []

var _history: Array[int] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(seed_value: int = 0) -> void:
	if seed_value == 0:
		_rng.randomize()
	else:
		_rng.seed = seed_value


## The built-in lines and the extra ones in data/city_news.json, read once.
static func all_lines() -> Array:
	if _all.is_empty():
		_all = NewsLines.LINES.duplicate()
		var file: FileAccess = FileAccess.open(MORE_PATH, FileAccess.READ)
		if file != null:
			var parsed: Variant = JSON.parse_string(file.get_as_text())
			if parsed is Array:
				_all.append_array(parsed as Array)
	return _all


## The set of things that are true about the city right now.
static func tags_for(w: SimWorld, night: bool) -> Dictionary:
	var t: Dictionary = {"any": true}
	var d: DemandModel = w.demand_model
	var pop: int = d.pop_total
	if w.buildings.is_empty():
		t["empty"] = true
	elif pop < 120:
		t["small"] = true
	elif pop < 1200:
		t["town"] = true
	else:
		t["city"] = true
	if pop >= 4000:
		t["big"] = true
	t["night" if night else "day"] = true
	var net: int = w.budget.last_net
	if w.funds < 0:
		t["broke"] = true
	elif net < 0:
		t["thin"] = true
	elif net > 0:
		t["black"] = true
	if w.funds > 200000 and net >= 0:
		t["rich"] = true
	var power: Dictionary = w.utilities.get_balance(w, "power_plant")
	if int(power["supply"]) > 0:
		t["power_tight" if int(power["use"]) * 100 > int(power["supply"]) * 85 else "power_ok"] = true
	var water: Dictionary = w.utilities.get_balance(w, "water_source")
	if int(water["supply"]) > 0 and int(water["use"]) * 100 > int(water["supply"]) * 85:
		t["water_tight"] = true
	var no_power: int = 0
	var no_water: int = 0
	var abandoned: int = 0
	var dirty_homes: int = 0
	var peak_pollution: float = 0.0
	var crime_sum: float = 0.0
	for b_v: Variant in w.buildings.values():
		var b: Dictionary = b_v as Dictionary
		var o: Vector2i = b["origin"] as Vector2i
		if not bool(b.get("has_power", true)):
			no_power += 1
		if int(b.get("density", 1)) >= 2 and not bool(b.get("has_water", true)):
			no_water += 1
		if bool(b.get("abandoned", false)):
			abandoned += 1
		var p: float = w.pollution_air_layer.get_value(o.x, o.y)
		peak_pollution = maxf(peak_pollution, p)
		if p > 30.0 and int(b.get("zone_cat", 0)) == Zones.Category.RESIDENTIAL:
			dirty_homes += 1
		crime_sum += w.crime_layer.get_value(o.x, o.y)
	if no_power > 0:
		t["blackout"] = true
	if no_water > 0:
		t["dry"] = true
	if abandoned > 0:
		t["abandoned"] = true
	if dirty_homes > 0:
		t["dirty"] = true
	elif peak_pollution < 10.0 and pop > 0:
		t["clean"] = true
	if not w.buildings.is_empty():
		var crime_avg: float = crime_sum / float(w.buildings.size())
		if crime_avg > 55.0:
			t["crime_high"] = true
		elif crime_avg < 35.0:
			t["crime_low"] = true
	var workers: int = int(float(pop) * float((w.tuning.get("demand", {}) as Dictionary).get("workers_per_resident", 0.5)))
	var jobs: int = d.jobs_c + d.jobs_i
	if pop >= 60 and jobs < workers * 8 / 10:
		t["jobs_short"] = true
	elif pop >= 60 and jobs > workers * 12 / 10:
		t["jobs_plenty"] = true
	if w.park_tiles.size() > 0:
		t["parks"] = true
	elif pop > 300:
		t["no_parks"] = true
	for u_v: Variant in w.utilities.utility_buildings.values():
		var def_id: String = str((u_v as Dictionary).get("def_id", ""))
		if def_id == "coal_plant":
			t["coal"] = true
		elif def_id == "wind_turbine":
			t["wind"] = true
	if d.bar_r > 0.35:
		t["homes_hungry"] = true
	if d.bar_c > 0.35:
		t["shops_hungry"] = true
	if d.bar_i > 0.35:
		t["industry_hungry"] = true
	var rg: RoadGraph = w.road_graph
	var worst: float = 0.0
	for eid_v: Variant in w.traffic.edge_volumes.keys():
		var eid: int = int(eid_v)
		if eid >= 0 and eid < rg.edges.size():
			worst = maxf(worst, float(w.traffic.edge_volumes[eid]) / maxf(1.0, float(rg.edges[eid].get("capacity", 400.0))))
	if worst > 1.0:
		t["jam"] = true
	elif not rg.edges.is_empty() and pop > 200:
		t["clear"] = true
	return t


## Fills the numbers into the text.
static func fill(text: String, w: SimWorld) -> String:
	var net: int = w.budget.last_net
	return text.replace("{city}", w.city_name).replace("{pop}", UiTheme.number(w.demand_model.pop_total)).replace("{funds}", UiTheme.money(w.funds)).replace("{net}", UiTheme.money(net)).replace("{net_abs}", UiTheme.money(absi(net)))


static func eligible(line: Array, tags: Dictionary) -> bool:
	for need: String in str(line[0]).split(",", false):
		if not tags.has(need):
			return false
	return true


## Chooses the next line. Lines about real conditions are three times as likely as general ones.
func next_line(w: SimWorld, night: bool) -> String:
	var tags: Dictionary = tags_for(w, night)
	var pool: Array[int] = []
	var weights: Array[float] = []
	var total: float = 0.0
	var lines: Array = all_lines()
	for i: int in range(lines.size()):
		var line: Array = lines[i]
		if _history.has(i) or not eligible(line, tags):
			continue
		var wt: float = 1.0 if str(line[0]) == "any" else 3.0
		pool.append(i)
		weights.append(wt)
		total += wt
	if pool.is_empty():
		_history.clear()
		return "{city} is quiet today.".replace("{city}", w.city_name)
	var pick: float = _rng.randf() * total
	var chosen: int = pool[pool.size() - 1]
	for k: int in range(pool.size()):
		pick -= weights[k]
		if pick <= 0.0:
			chosen = pool[k]
			break
	_history.append(chosen)
	while _history.size() > NO_REPEAT:
		_history.pop_front()
	return fill(str(lines[chosen][1]), w)
