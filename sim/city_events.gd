class_name CityEvents
extends RefCounted
## Festivals, concerts and big matches (data/events.json). The mayor pays to hold one at a building that can host it. The takings
## come in at the end of the month, and for a while the city draws more visitors and people like the mayor better.

const DEFAULT_PATH: String = "res://data/events.json"
## Months before the same kind of event can be held again.
const REST: int = 3
## The share of the city's people who would turn out, on top of the visitors.
const TURNOUT: float = 0.3

static var _defs: Array[Dictionary] = []

## The event paid for and waiting for the end of the month.
var planned: String = ""
var held: Dictionary = {} # event id -> the month it was last held
## What the last event still does: extra sight points and rating, and for how many more months.
var sights: float = 0.0
var cheer: float = 0.0
var months: int = 0
var last_title: String = ""
var last_text: String = ""
## For the notice: set for the month in which an event took place.
var news: bool = false


static func all() -> Array[Dictionary]:
	if _defs.is_empty():
		var file: FileAccess = FileAccess.open(DEFAULT_PATH, FileAccess.READ)
		if file != null:
			for d_v: Variant in JSON.parse_string(file.get_as_text()) as Array:
				_defs.append(d_v as Dictionary)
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


## How many would come if it were held today.
func crowd(w: SimWorld, id: String) -> int:
	var wanting: int = roundi(float(w.demand_model.pop_total) * TURNOUT + float(w.specialisations.amounts.get("tourism", 0.0)))
	return mini(seats(w, id), wanting)


func takings(w: SimWorld, id: String) -> int:
	return roundi(float(crowd(w, id)) * float(find(id).get("ticket", 0.0)))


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
	last_title = str(d["name"])
	last_text = "%d people came and it took in $%d." % [came, money]
	if planned == "big_match":
		# The same city in the same month always gets the same result.
		var won: bool = posmod(w.seed_value * 31 + w.month_count * 7919, 100) < 55
		cheer = float(d["cheer"]) * (2.0 if won else 0.5)
		last_text = ("The home team won! " if won else "The home team lost. ") + last_text
	planned = ""
	news = true
