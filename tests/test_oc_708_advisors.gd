class_name TestOc708Advisors
extends RefCounted
## V3-708: adviser state - an unsolved problem comes back stronger, the mood shows it,
## and an adviser can be fired and hired again.

static func _city() -> SimWorld:
	var world: SimWorld = ShowcaseBuilder.build_showcase_world()
	world.funds = 120000
	return world

static func _find(s: AdvisorState, pid: String):
	var p = null
	for cand: Variant in s.problems:
		if str(cand.id) == pid:
			p = cand
			break
	return p

static func run(assert_fn: Callable) -> void:
	_persistence(assert_fn)
	_fire_and_hire(assert_fn)

static func _persistence(assert_fn: Callable) -> void:
	var w: SimWorld = _city()
	var a: Advisors = Advisors.new()
	a.setup()
	var s: AdvisorState = a.advisor_state(Advisors.Id.UTILITIES)
	# One building loses power.
	var victim: Dictionary = w.buildings.values()[0] as Dictionary
	victim["has_power"] = false
	# month 1: problem opens, months 0, severity WARN (a single unpowered building).
	a.evaluate(w, 1)
	var p = _find(s, "no_power")
	assert_fn.call(p != null, "Advisers: the utilities adviser opens a no_power problem")
	assert_fn.call(int(p.months) == 0, "Advisers: a fresh problem has been open 0 months")
	assert_fn.call(int(p.severity) == Advisors.Severity.WARN, "Advisers: a fresh no_power problem starts at WARN")
	assert_fn.call(a.mood_of_state(Advisors.Id.UTILITIES) == Advisors.Severity.WARN, "Advisers: the mood shows the worst severity")
	# month 2: still open, months 1, no escalation yet.
	a.evaluate(w, 2)
	p = _find(s, "no_power")
	assert_fn.call(int(p.months) == 1, "Advisers: after month 2 the problem has been open 1 month")
	assert_fn.call(int(p.severity) == Advisors.Severity.WARN, "Advisers: still WARN after month 2")
	# month 3: escalates to URGENT, months reset.
	a.evaluate(w, 3)
	p = _find(s, "no_power")
	assert_fn.call(int(p.months) == 0, "Advisers: escalation resets the month count")
	assert_fn.call(int(p.severity) == Advisors.Severity.URGENT, "Advisers: an unsolved problem comes back stronger (URGENT)")
	assert_fn.call(a.mood_of_state(Advisors.Id.UTILITIES) == Advisors.Severity.URGENT, "Advisers: the mood worsens to urgent")
	# solved: power back.
	victim["has_power"] = true
	a.evaluate(w, 4)
	assert_fn.call(_find(s, "no_power") == null, "Advisers: a solved problem leaves the watch list")
	assert_fn.call(a.mood_of_state(Advisors.Id.UTILITIES) == Advisors.Severity.GOOD, "Advisers: the mood is all is well once solved")

static func _fire_and_hire(assert_fn: Callable) -> void:
	var w: SimWorld = _city()
	var a: Advisors = Advisors.new()
	a.setup()
	var s: AdvisorState = a.advisor_state(Advisors.Id.UTILITIES)
	assert_fn.call(a.fire(Advisors.Id.UTILITIES), "Advisers: firing an adviser succeeds")
	assert_fn.call(s.dismissed, "Advisers: a fired adviser is dismissed")
	assert_fn.call(a.mood_of_state(Advisors.Id.UTILITIES) == Advisors.Severity.GOOD, "Advisers: a fired adviser is silent")
	assert_fn.call(a.hire(Advisors.Id.UTILITIES, 2000), "Advisers: hiring an adviser succeeds")
	assert_fn.call(not s.dismissed, "Advisers: a hired adviser speaks again")
	assert_fn.call(s.loyalty == 70.0, "Advisers: a hired adviser starts with fresh loyalty")
