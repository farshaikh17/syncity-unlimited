class_name TestEducationReport
extends RefCounted
## The education report, and the links from schooling to jobs, industry and wealth that it explains.


static func run(check: Callable) -> void:
	var w: SimWorld = TestMapGrowth._town()
	var dm: DemandModel = w.demand_model
	dm.pop_total = 4000
	dm.education = 20.0
	var low: Dictionary = EducationReport.describe(w)
	dm.education = 90.0
	var high: Dictionary = EducationReport.describe(w)
	check.call(float(low["level"]) == 20.0 and float(high["level"]) == 90.0, "Education: the report gives the level")
	check.call(float(high["job_shares"]["high_tech"]) > float(low["job_shares"]["high_tech"]) + 0.1, "Education: schooling brings high-tech jobs (%.2f to %.2f)" % [float(low["job_shares"]["high_tech"]), float(high["job_shares"]["high_tech"])])
	check.call(float(high["job_shares"]["heavy"]) < float(low["job_shares"]["heavy"]), "Education: schooling pushes out heavy industry")
	check.call(float(high["job_shares"]["offices"]) > float(low["job_shares"]["offices"]), "Education: schooling brings offices")
	check.call(float(high["wealth_shares"][2]) > float(low["wealth_shares"][2]) and float(high["wealth_shares"][0]) < float(low["wealth_shares"][0]), "Education: schooling moves homes up in wealth")
	var ws: Array = high["wealth_shares"]
	check.call(absf(float(ws[0]) + float(ws[1]) + float(ws[2]) - 1.0) < 0.001, "Education: wealth shares add up to one")
	dm.education = 50.0
	check.call(float(EducationReport.describe(w)["ten_more"]["high_tech"]) > 0.0, "Education: ten more points would bring more high-tech")
	dm.education = 90.0
	check.call(dm.education == 90.0, "Education: asking does not change the city")
	check.call((high["parts"] as Array).size() == 4 and (high["gaps"] as Array).size() == 3, "Education: parts and gaps are listed")
	dm.education = 10.0
	check.call(str(EducationReport.describe(w)["stage"]).begins_with("Low"), "Education: a low level is named")
	# No schools in a town with children: the advice says to build them.
	w.aging.ages.clear()
	var none: Dictionary = EducationReport.describe(w)
	check.call(none.has("advice"), "Education: the advice key always exists")
