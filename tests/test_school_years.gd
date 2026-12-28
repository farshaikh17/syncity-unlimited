extends RefCounted
## Checks written by Gemini for sim/school_years.gd.


static func run(assert_fn: Callable) -> void:
	var z: Dictionary = SchoolYears.step_year({"population": 0, "education_eq": 20.0})
	assert_fn.call(int(z["jobs"]["total"]) == 0 and int(z["students_enrolled"]) == 0, "zero population yields zero jobs and students")

	var base: Dictionary = {
		"year": 0,
		"population": 20000,
		"education_eq": 20.0,
		"elem_coverage": 0.9,
		"high_coverage": 0.7,
		"college_coverage": 0.5,
		"library_coverage": 0.4,
		"funding_pct": 100.0,
	}
	assert_fn.call(SchoolYears.step_year(base) == SchoolYears.step_year(base), "identical inputs yield identical output")

	var y1: Dictionary = SchoolYears.step_year(base)
	assert_fn.call(float(y1["education_eq"]) > 20.0 and float(y1["education_eq"]) < 45.0, "education rises gradually in year 1")

	var hist30: Array = SchoolYears.simulate_years(base, 30)
	var last30: Dictionary = hist30[hist30.size() - 1]
	var first30: Dictionary = hist30[0]
	assert_fn.call(float(last30["education_eq"]) > 120.0, "full school pipeline reaches high education over 30 years")
	assert_fn.call(int(last30["jobs"]["dirty"]) < int(first30["jobs"]["dirty"]), "dirty industry shrinks as city gets educated")
	assert_fn.call(int(last30["jobs"]["high_tech"]) > int(first30["jobs"]["high_tech"]), "high-tech jobs grow with education")
	assert_fn.call(int(last30["jobs"]["offices"]) > int(first30["jobs"]["offices"]), "office jobs grow with education")

	var job_sum: int = int(last30["jobs"]["dirty"]) + int(last30["jobs"]["manufacturing"]) + int(last30["jobs"]["high_tech"]) + int(last30["jobs"]["offices"])
	assert_fn.call(job_sum == int(last30["jobs"]["total"]), "job categories sum exactly to total jobs")

	var nosch: Dictionary = {"population": 10000, "education_eq": 120.0, "elem_coverage": 0.0, "high_coverage": 0.0, "college_coverage": 0.0, "library_coverage": 0.0, "funding_pct": 0.0}
	var d1: Dictionary = SchoolYears.step_year(nosch)
	var d15: Array = SchoolYears.simulate_years(nosch, 15)
	assert_fn.call(float(d1["education_eq"]) > 100.0 and float(d1["education_eq"]) < 120.0, "education declines slowly without schools")
	assert_fn.call(float(d15[d15.size() - 1]["education_eq"]) < float(d1["education_eq"]), "education continues declining over 15 years without schools")

	var neg: Dictionary = SchoolYears.step_year({
		"population": -5000,
		"education_eq": -100.0,
		"elem_coverage": -1.0,
		"high_coverage": -2.0,
		"college_coverage": -3.0,
		"library_coverage": -4.0,
		"funding_pct": -50.0,
	})
	assert_fn.call(int(neg["population"]) == 0 and float(neg["education_eq"]) == 0.0, "negative inputs clamped to zero")

	var huge: Dictionary = SchoolYears.step_year({
		"population": 9999999,
		"education_eq": 999.0,
		"elem_coverage": 9.0,
		"high_coverage": 9.0,
		"college_coverage": 9.0,
		"library_coverage": 9.0,
		"funding_pct": 999.0,
	})
	assert_fn.call(int(huge["population"]) == SchoolYears.MAX_POP_CAP and float(huge["education_eq"]) <= SchoolYears.EDU_MAX, "huge inputs capped safely")

	var t_col_only: float = SchoolYears.compute_target_education(0.0, 0.0, 1.0, 0.0, 100.0)
	var t_full: float = SchoolYears.compute_target_education(1.0, 1.0, 1.0, 0.0, 100.0)
	assert_fn.call(t_full > t_col_only * 5.0, "college alone is weak without elementary and high schools")

	var t_nolib: float = SchoolYears.compute_target_education(0.8, 0.6, 0.0, 0.0, 100.0)
	var t_lib: float = SchoolYears.compute_target_education(0.8, 0.6, 0.0, 1.0, 100.0)
	assert_fn.call(t_lib > t_nolib, "libraries raise target education")

	var t_100: float = SchoolYears.compute_target_education(1.0, 1.0, 0.5, 0.5, 100.0)
	var t_40: float = SchoolYears.compute_target_education(1.0, 1.0, 0.5, 0.5, 40.0)
	assert_fn.call(t_40 < t_100, "funding cut lowers achievable education")

	assert_fn.call(float(last30["wage_multiplier"]) > float(first30["wage_multiplier"]), "higher education raises city wage multiplier")
	assert_fn.call(SchoolYears.compute_target_education(0.0, 0.0, 0.0, 0.0, 100.0) == 0.0, "zero coverage yields zero target")

	var mix_low: Dictionary = SchoolYears.compute_target_job_mix(10.0)
	var mix_high: Dictionary = SchoolYears.compute_target_job_mix(180.0)
	var sum_low: float = float(mix_low["dirty"]) + float(mix_low["manufacturing"]) + float(mix_low["high_tech"]) + float(mix_low["offices"])
	var sum_high: float = float(mix_high["dirty"]) + float(mix_high["manufacturing"]) + float(mix_high["high_tech"]) + float(mix_high["offices"])
	assert_fn.call(absf(sum_low - 1.0) < 0.001, "low-EQ job mix sums to 1.0")
	assert_fn.call(absf(sum_high - 1.0) < 0.001, "high-EQ job mix sums to 1.0")

	assert_fn.call(SchoolYears.stage_label(15.0).contains("dirty"), "low EQ stage mentions dirty industry")
	assert_fn.call(SchoolYears.stage_label(160.0).contains("high-tech"), "high EQ stage mentions high-tech")
	assert_fn.call(SchoolYears.simulate_years(base, 0).is_empty(), "0 years simulation returns empty list")
	assert_fn.call(SchoolYears.simulate_years(base, -5).is_empty(), "negative years simulation returns empty list")

	var elem_only: Array = SchoolYears.simulate_years(
		{"population": 10000, "education_eq": 15.0, "elem_coverage": 1.0, "high_coverage": 0.0, "college_coverage": 0.0, "library_coverage": 0.0, "funding_pct": 100.0},
		30
	)
	assert_fn.call(float(elem_only[elem_only.size() - 1]["education_eq"]) < 70.0, "elementary-only city caps below high school level")

	var no_stu: Dictionary = SchoolYears.step_year({"population": 20000, "elem_coverage": 0.0, "high_coverage": 0.0, "college_coverage": 0.0})
	assert_fn.call(int(y1["students_enrolled"]) > int(no_stu["students_enrolled"]), "coverage drives enrolled student count")
	assert_fn.call(int(first30["year"]) == 1 and int(last30["year"]) == 30, "year counter increments cleanly")

	var big_hist: Array = SchoolYears.simulate_years(
		{"population": 200000, "education_eq": 20.0, "elem_coverage": 1.0, "high_coverage": 1.0, "college_coverage": 0.9, "library_coverage": 0.8, "funding_pct": 100.0},
		40
	)
	var last_big: Dictionary = big_hist[big_hist.size() - 1]
	assert_fn.call(int(last_big["jobs"]["total"]) == 104000 and float(last_big["education_eq"]) > 140.0, "200k city scales smoothly over 40 years")
