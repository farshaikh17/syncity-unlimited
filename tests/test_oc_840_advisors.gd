class_name TestOc840Advisors
extends RefCounted
## V3-840: every advisor message and warning appears in a city that has that problem.
## Break things on purpose and check the right advisor notices them.

static func _city() -> SimWorld:
	var world: SimWorld = ShowcaseBuilder.build_showcase_world()
	world.funds = 120000
	return world


static func run(assert_fn: Callable) -> void:
	_finance(assert_fn)
	_utilities(assert_fn)
	_health(assert_fn)
	_safety(assert_fn)
	_planning(assert_fn)


## Break the city budget and check the finance advisor complains about money.
static func _finance(assert_fn: Callable) -> void:
	var w: SimWorld = _city()
	w.funds = -5000
	var text: String = ""
	for a: Dictionary in Advisors.advise(w):
		if int(a["advisor"]) == Advisors.Id.FINANCE:
			text = str(a["text"])
	assert_fn.call(not text.is_empty(), "Advisors: the finance adviser speaks when the city is in debt")
	assert_fn.call(text.contains("$5,000") or text.contains("5,000"), "Advisors: the finance adviser quotes the real debt ($5,000)")


## Break the power supply and the rubbish collection and check the utilities advisor.
static func _utilities(assert_fn: Callable) -> void:
	var w: SimWorld = _city()
	var victim: Dictionary = w.buildings.values()[0] as Dictionary
	victim["has_power"] = false
	w.civics.garbage_stress = 0.7
	var text: String = ""
	for a: Dictionary in Advisors.advise(w):
		text += str(a["text"]) + "\n"
	assert_fn.call(text.contains("no power"), "Advisors: the utilities adviser reports a building with no power")
	assert_fn.call(text.contains("Rubbish is piling up"), "Advisors: the utilities adviser reports rubbish piling up")


## Break health and the environment and check the health and environment advisors.
static func _health(assert_fn: Callable) -> void:
	var w: SimWorld = _city()
	w.civics.dirty_water = 0.3
	w.civics.health = 30.0
	var text: String = ""
	for a: Dictionary in Advisors.advise(w):
		text += str(a["text"]) + "\n"
	assert_fn.call(text.contains("tap water is dirty"), "Advisors: the health adviser reports dirty tap water")
	assert_fn.call(text.contains("Public health is only 30"), "Advisors: the health adviser reports low public health")


## Start a fire and check the safety advisor.
static func _safety(assert_fn: Callable) -> void:
	var w: SimWorld = _city()
	var victim: Dictionary = w.buildings.values()[0] as Dictionary
	w.fires.ignite(w, int(victim["id"]))
	var text: String = ""
	for a: Dictionary in Advisors.advise(w):
		if int(a["advisor"]) == Advisors.Id.SAFETY:
			text += str(a["text"]) + "\n"
	assert_fn.call(text.contains("on fire right now"), "Advisors: the safety adviser reports a burning building")


## Abandon a building and check the planning advisor.
static func _planning(assert_fn: Callable) -> void:
	var w: SimWorld = _city()
	var victim: Dictionary = w.buildings.values()[0] as Dictionary
	victim["abandoned"] = true
	var text: String = ""
	for a: Dictionary in Advisors.advise(w):
		if int(a["advisor"]) == Advisors.Id.PLANNING:
			text += str(a["text"]) + "\n"
	assert_fn.call(text.contains("abandoned"), "Advisors: the planning adviser reports abandoned buildings")
