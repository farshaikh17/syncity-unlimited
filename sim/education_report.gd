class_name EducationReport
extends RefCounted
## Schools and universities: how educated the city is, where that comes from, and what it does to jobs, industry and wealth.
## The effects themselves already run in the city (DemandModel: `education` decides the share of farm, heavy, high-tech and
## office jobs and how many homes are middle or high wealth; CivicsSystem: coverage plus high school and college seats decide
## `education`). This only explains them. A screen shows describe(world):
## {"level" 0..100, "stage" String, "parts" [{"label", "points", "note"}], "gaps" [{"label", "seats", "wanted", "short"}],
##  "job_shares" {"farming", "heavy", "manufacturing", "high_tech", "offices"} (each 0..1), "wealth_shares" [low, middle, high] (sum 1),
##  "ten_more" {"high_tech", "heavy", "high_wealth"} (change in share if education were 10 points higher), "advice" String}.


static func describe(world: SimWorld) -> Dictionary:
	var c: CivicsSystem = world.civics
	var dm: DemandModel = world.demand_model
	var edu_cfg: Dictionary = c.get_part("education")
	var mix: Dictionary = world.aging.city_mix()
	var children: int = int(mix["children"])
	var places: Dictionary = world.services.count_places(world.budget)
	var school_seats: int = roundi(world.services.sum_bonus("school_places") * world.budget.get_funding("education"))
	var high_seats: int = int(places.get("high_places", 0))
	var college_seats: int = int(places.get("college_places", 0))
	var high_wanted: int = ceili(world.aging.high_school_demand(children))
	var college_wanted: int = ceili(float(dm.pop_total) * float(edu_cfg.get("college_share", 0.05)))
	var local: float = float(c.cover["education"]) * float(edu_cfg.get("local_weight", 50.0))
	var high: float = clampf(float(high_seats) / maxf(1.0, float(high_wanted)), 0.0, 1.0) * float(edu_cfg.get("high_weight", 30.0))
	var college: float = clampf(float(college_seats) / maxf(1.0, float(college_wanted)), 0.0, 1.0) * float(edu_cfg.get("college_weight", 20.0))
	var extra: float = world.policies.points("education") + world.services.sum_bonus("education_bonus")
	var parts: Array[Dictionary] = [
		{"label": "Schools near homes", "points": roundi(local), "note": "up to %d" % int(edu_cfg.get("local_weight", 50.0))},
		{"label": "High school seats", "points": roundi(high), "note": "up to %d" % int(edu_cfg.get("high_weight", 30.0))},
		{"label": "College seats", "points": roundi(college), "note": "up to %d" % int(edu_cfg.get("college_weight", 20.0))},
		{"label": "Policies and special buildings", "points": roundi(extra), "note": ""},
	]
	var gaps: Array[Dictionary] = [
		{"label": "Elementary places", "seats": school_seats, "wanted": children, "short": school_seats < children},
		{"label": "High school seats", "seats": high_seats, "wanted": high_wanted, "short": high_seats < high_wanted},
		{"label": "College seats", "seats": college_seats, "wanted": college_wanted, "short": college_seats < college_wanted and dm.pop_total >= 500},
	]
	var now: Dictionary = _effects(dm, dm.education)
	var up: Dictionary = _effects(dm, minf(100.0, dm.education + 10.0))
	var advice: String = ""
	if bool(gaps[0]["short"]) and children > 0:
		advice = "Build elementary schools: %d children have no place." % (children - school_seats)
	elif bool(gaps[1]["short"]) and high_wanted > 0:
		advice = "Build a high school: %d more seats are wanted. Without one, offices and high-tech stay small." % (high_wanted - high_seats)
	elif bool(gaps[2]["short"]):
		advice = "Build a college or university: high-tech industry and wealthy homes need it."
	elif dm.education < 100.0 and not world.services.service_buildings.is_empty():
		advice = "Schools are keeping up. More libraries, policies or a university raise it further."
	if dm.blocked_kinds.has("high_tech") and dm.education > 35.0:
		advice = (advice + " High-tech work also needs medium or dense industrial land.").strip_edges()
	return {"level": dm.education, "stage": SchoolYears.stage_label(dm.education * 2.0), "parts": parts, "gaps": gaps,
		"job_shares": now["jobs"], "wealth_shares": now["wealth"],
		"ten_more": {"high_tech": float(up["jobs"]["high_tech"]) - float(now["jobs"]["high_tech"]),
			"heavy": float(up["jobs"]["heavy"]) - float(now["jobs"]["heavy"]),
			"high_wealth": float(up["wealth"][2]) - float(now["wealth"][2])},
		"advice": advice}


## Job and wealth shares at an education level, without changing the city.
static func _effects(dm: DemandModel, level: float) -> Dictionary:
	var saved: float = dm.education
	# The report says what schooling can do, so work that has no dense industrial land yet still shows its share.
	var blocked: Dictionary = dm.blocked_kinds
	dm.blocked_kinds = {}
	dm.education = level
	var jobs: Dictionary = dm._kind_shares()
	var tiers: Array[float] = dm._tier_shares()
	dm.education = saved
	dm.blocked_kinds = blocked
	var sum: float = maxf(0.0001, tiers[0] + tiers[1] + tiers[2])
	return {"jobs": jobs, "wealth": [tiers[0] / sum, tiers[1] / sum, tiers[2] / sum]}
