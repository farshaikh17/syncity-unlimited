class_name Neighbourhoods
extends RefCounted
## How happy each part of town is, and why (V3-402). Painted districts are neighbourhoods; homes outside them are grouped by
## where they lie in the city. Worked out when asked, from the same numbers that decide growth, and never saved.

const HAPPY: int = 70
const CONTENT: int = 45
## The things that please or bother people at home, in the order Query.desirability_factors gives them.
const WHAT: Array[String] = ["land value", "police, fire, clinic and school cover", "parks", "dirty air", "crime", "traffic", "rubbish", "noise"]
const HELP: Array[String] = ["Land value rises with parks, services and clean air.", "Add police, fire, a clinic and a school nearby.", "Put a park or plaza nearby.",
	"Move dirty industry and power away, or use cleaner power.", "Add a police station nearby.", "Widen or add roads, or add public transport.", "Add a landfill or recycling centre.", "Plant trees and parks beside noisy roads and industry."]
const PLACES: Array[String] = ["North west", "North", "North east", "West", "Centre", "East", "South west", "South", "South east"]


## One entry per neighbourhood with people in it, the unhappiest first:
## {"name", "people", "score" 0..100, "word", "likes", "dislikes", "help", "unpowered", "dry"}.
static func report(w: SimWorld) -> Array[Dictionary]:
	var homes: Array[Dictionary] = []
	var lo: Vector2i = Vector2i(w.width, w.height)
	var hi: Vector2i = Vector2i.ZERO
	for b_v: Variant in w.buildings.values():
		var b: Dictionary = b_v as Dictionary
		if int(b["zone_cat"]) != Zones.Category.RESIDENTIAL or bool(b.get("abandoned", false)) or int(b["residents"]) <= 0:
			continue
		homes.append(b)
		var o: Vector2i = b["origin"] as Vector2i
		lo = Vector2i(mini(lo.x, o.x), mini(lo.y, o.y))
		hi = Vector2i(maxi(hi.x, o.x), maxi(hi.y, o.y))
	var full: float = float((w.tuning.get("desirability", {}) as Dictionary).get("high_threshold", 115.0))
	var areas: Dictionary = {} # name -> sums
	for b: Dictionary in homes:
		var at: Vector2i = b["origin"] as Vector2i
		var name: String = _name(w, at, lo, hi)
		if not areas.has(name):
			var none: Array[float] = []
			none.resize(WHAT.size())
			none.fill(0.0)
			areas[name] = {"people": 0, "score": 0.0, "points": none, "ages": {}, "unpowered": 0, "dry": 0}
		var a: Dictionary = areas[name] as Dictionary
		var people: int = int(b["residents"])
		a["people"] = int(a["people"]) + people
		AgingSystem.add_mix(a["ages"], w.aging.ages.get(int(b.get("id", -1)), {}))
		a["score"] = float(a["score"]) + clampf(w.desirability_r_layer.get_value(at.x, at.y) / full, 0.0, 1.0) * 100.0 * people
		var factors: Array[Dictionary] = Query.desirability_factors(w, at, Zones.Category.RESIDENTIAL)
		var points: Array[float] = a["points"] as Array[float]
		for i: int in range(factors.size()):
			points[i] += float(factors[i]["points"]) * people
		var noise: float = w.noise_layer.get_value(at.x, at.y)
		points[WHAT.size() - 1] += noise * 0.10 * people
		if _near_casino(w, at):
			a["score"] = maxf(0.0, a["score"] - 8.0 * people)
		a["unpowered"] = int(a["unpowered"]) + (0 if bool(b.get("has_power", true)) else people)
		a["dry"] = int(a["dry"]) + (0 if bool(b.get("has_water", true)) else people)
	var out: Array[Dictionary] = []
	for name_v: Variant in areas.keys():
		var a: Dictionary = areas[name_v] as Dictionary
		var people: int = int(a["people"])
		var points: Array[float] = a["points"] as Array[float]
		var best: int = -1
		var worst: int = -1
		for i: int in range(WHAT.size()):
			var mean: float = points[i] / people
			if mean >= 1.0 and (best < 0 or points[i] > points[best]):
				best = i
			if mean <= -1.0 and (worst < 0 or points[i] < points[worst]):
				worst = i
		var score: int = roundi(float(a["score"]) / people)
		var n_ages: Dictionary = a["ages"] as Dictionary
		var n_care: float = w.aging.care_coverage(w, n_ages) if w.aging != null else 1.0
		var n_shortfalls: Dictionary = w.aging.needs(w, n_ages, n_care) if w.aging != null else {}
		var n_age_happy: Dictionary = {
			"children": w.aging.happiness(float(score), float(n_shortfalls.get("children", 0.0))) if w.aging != null else score,
			"adults": w.aging.happiness(float(score), float(n_shortfalls.get("adults", 0.0))) if w.aging != null else score,
			"elderly": w.aging.happiness(float(score), float(n_shortfalls.get("elderly", 0.0))) if w.aging != null else score,
		}
		out.append({"name": str(name_v), "people": people, "score": score,
			"word": "happy" if score >= HAPPY else ("content" if score >= CONTENT else "unhappy"),
			"likes": WHAT[best] if best >= 0 else "", "dislikes": WHAT[worst] if worst >= 0 else "", "help": HELP[worst] if worst >= 0 else "",
			"unpowered": int(a["unpowered"]), "dry": int(a["dry"]), "ages": a["ages"], "age_happiness": n_age_happy})
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(x["score"]) < int(y["score"]))
	return out


## True when a tile lies within a casino's trouble radius.
static func _near_casino(w: SimWorld, at: Vector2i) -> bool:
	for s_v: Variant in w.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		var def_id: String = str(s["def_id"])
		if def_id != "casino" and def_id != "casino_resort":
			continue
		var o: Vector2i = s["origin"] as Vector2i
		var sz: Vector2i = s["size"] as Vector2i
		var radius: int = 14 if def_id == "casino" else 24
		var closest: Vector2i = at - at.clamp(o, o + sz - Vector2i.ONE)
		if closest.length_squared() <= float(radius * radius):
			return true
	return false


static func _name(w: SimWorld, at: Vector2i, lo: Vector2i, hi: Vector2i) -> String:
	var id: int = w.wide.districts.district_at(at)
	if id != 0:
		return str((w.wide.districts.districts[id] as Dictionary)["name"])
	var size: Vector2i = (hi - lo) + Vector2i.ONE
	var cx: int = clampi((at.x - lo.x) * 3 / size.x, 0, 2)
	var cy: int = clampi((at.y - lo.y) * 3 / size.y, 0, 2)
	return PLACES[cy * 3 + cx]
