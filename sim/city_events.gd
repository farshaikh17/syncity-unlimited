class_name CityEvents
extends RefCounted
## Festivals, concerts, big matches, and seasonal city events (data/events.json). The mayor pays to hold one at a building
## that can host it. The takings come in at the end of the month, and while the event glow lasts it lifts sights, cheer,
## road traffic, and commercial/city demand.
## Extended for JOB 22 (Time and events): tracks active traffic/demand boosts and preferred-season turnout bonuses.

const DEFAULT_PATH: String = "res://data/events.json"
## Months before the same kind of event can be held again.
const REST: int = 3
## The share of the city's people who would turn out, on top of the visitors.
const TURNOUT: float = 0.3
## Turnout bonus when an event is held during its preferred season.
const SEASON_MATCH_BONUS: float = 1.2

static var _defs: Array[Dictionary] = []
static var _defs_read: bool = false

## The event paid for and waiting for the end of the month.
var planned: String = ""
var held: Dictionary = {} # event id -> the month it was last held
## What the last event still does: extra sight points, rating, traffic/demand boosts, and for how many more months.
var sights: float = 0.0
var cheer: float = 0.0
var months: int = 0
var active_id: String = ""
var traffic_boost: float = 1.0
var demand_c_boost: float = 1.0
var demand_r_boost: float = 1.0
var demand_i_boost: float = 1.0
var last_title: String = ""
var last_text: String = ""
## For the notice: set for the month in which an event took place.
var news: bool = false


const DEF_SHAPE: Dictionary = {"id": TYPE_STRING, "name": TYPE_STRING, "needs_people": TYPE_FLOAT, "cost": TYPE_FLOAT, "ticket": TYPE_FLOAT, "sights": TYPE_FLOAT, "cheer": TYPE_FLOAT, "months": TYPE_FLOAT, "venues": TYPE_DICTIONARY, "text": TYPE_STRING}


static func read_definitions(path: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for d: Dictionary in DefinitionJson.rows(DefinitionJson.read(path), DEF_SHAPE):
		if DefinitionJson.numeric_values(d["venues"]):
			result.append(d)
	return result


static func all() -> Array[Dictionary]:
	if not _defs_read:
		_defs = read_definitions(DEFAULT_PATH)
		_defs_read = true
	return _defs


static func find(id: String) -> Dictionary:
	for d: Dictionary in all():
		if str(d["id"]) == id:
			return d
	return {}


## The biggest crowd any one finished building in the city can hold for this event. 0 when there is nowhere to hold it.
static func seats(w: SimWorld, id: String) -> int:
	var venues: Dictionary = find(id).get("venues", {}) as Dictionary
	var best: int = 0
	for s_v: Variant in w.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if not venues.has(str(s["def_id"])) or s.has("broken") or s.has("unfinished"):
			continue
		var room: float = float(venues[str(s["def_id"])]) * (1.0 + 0.3 * Extensions.count(s, "stand"))
		best = maxi(best, roundi(room))
	return best


## Seasonal turnout multiplier: events held in their preferred season draw a larger crowd.
static func season_turnout_mult(w: SimWorld, id: String) -> float:
	var pref: String = str(find(id).get("preferred_season", "")).to_lower()
	if pref.is_empty():
		return 1.0
	var season_idx: int = WeatherSystem.season_for_month(w.month_count)
	var current: String = WeatherSystem.SEASON_NAMES[clampi(season_idx, 0, WeatherSystem.SEASON_NAMES.size() - 1)].to_lower()
	return SEASON_MATCH_BONUS if pref == current else 1.0


## How many would come if it were held today.
func crowd(w: SimWorld, id: String) -> int:
	var base: float = float(w.demand_model.pop_total) * TURNOUT + float(w.specialisations.amounts.get("tourism", 0.0))
	var wanting: int = roundi(base * season_turnout_mult(w, id))
	return mini(seats(w, id), wanting)


func takings(w: SimWorld, id: String) -> int:
	return roundi(float(crowd(w, id)) * float(find(id).get("ticket", 0.0)))


## Current road-traffic multiplier from an active city event (1.0 when none is active).
func traffic_mult() -> float:
	return traffic_boost if months > 0 else 1.0


## Current R/C/I demand multipliers from an active city event (all 1.0 when none is active).
func demand_mods() -> Dictionary:
	if months <= 0:
		return {"r": 1.0, "c": 1.0, "i": 1.0}
	return {"r": demand_r_boost, "c": demand_c_boost, "i": demand_i_boost}


## Why this event can't be held now; empty when it can.
func problem(w: SimWorld, id: String) -> String:
	var d: Dictionary = find(id)
	if d.is_empty():
		return "There is no such event"
	if planned != "":
		return "An event is already being got ready"
	if w.demand_model.pop_total < int(d["needs_people"]):
		return "Needs %d people in the city" % int(d["needs_people"])
	if seats(w, id) <= 0:
		var names: PackedStringArray = PackedStringArray()
		for v: Variant in (d["venues"] as Dictionary).keys():
			names.append(str(w.services.get_def(str(v)).get("name", v)))
		return "Needs somewhere to hold it: %s" % ", ".join(names)
	if held.has(id) and w.month_count - int(held[id]) < REST:
		return "Held not long ago. Again in %d months" % (REST - (w.month_count - int(held[id])))
	if w.funds < int(d["cost"]):
		return "Not enough funds (need $%d)" % int(d["cost"])
	return ""


func hold(w: SimWorld, id: String) -> String:
	var why: String = problem(w, id)
	if not why.is_empty():
		return why
	w.funds -= int(find(id)["cost"])
	planned = id
	held[id] = w.month_count
	return ""


func step_month(w: SimWorld) -> void:
	news = false
	if months > 0:
		months -= 1
		if months == 0:
			sights = 0.0
			cheer = 0.0
			active_id = ""
			traffic_boost = 1.0
			demand_c_boost = 1.0
			demand_r_boost = 1.0
			demand_i_boost = 1.0
	var d: Dictionary = find(planned)
	if d.is_empty():
		planned = ""
		return
	var came: int = crowd(w, planned)
	var money: int = takings(w, planned)
	w.funds += money
	sights = float(d["sights"])
	cheer = float(d["cheer"])
	months = int(d["months"])
	active_id = planned
	traffic_boost = float(d.get("traffic_mult", 1.12))
	demand_c_boost = float(d.get("demand_c_mult", 1.08))
	demand_r_boost = float(d.get("demand_r_mult", 1.0))
	demand_i_boost = float(d.get("demand_i_mult", 1.0))
	last_title = str(d["name"])
	last_text = "%d people came and it took in $%d." % [came, money]
	if planned == "big_match":
		# The same city in the same month always gets the same result.
		var won: bool = posmod(w.seed_value * 31 + w.month_count * 7919, 100) < 55
		cheer = float(d["cheer"]) * (2.0 if won else 0.5)
		last_text = ("The home team won! " if won else "The home team lost. ") + last_text
	planned = ""
	news = true
