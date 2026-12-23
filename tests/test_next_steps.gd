extends RefCounted
## The mayor's advisor names the most pressing things first.


static func run(assert_fn: Callable) -> void:
	var advice: Array[Dictionary] = [
		{"advisor": Advisors.Id.ENVIRONMENT, "severity": Advisors.Severity.WARN},
		{"advisor": Advisors.Id.FINANCE, "severity": Advisors.Severity.GOOD},
		{"advisor": Advisors.Id.PLANNING, "severity": Advisors.Severity.INFO},
		{"advisor": Advisors.Id.UTILITIES, "severity": Advisors.Severity.WARN},
		{"advisor": Advisors.Id.TRANSPORT, "severity": Advisors.Severity.URGENT},
	]
	var order: Array = Advisors.next_steps(advice).map(func(a: Dictionary) -> int: return int(a["advisor"]))
	assert_fn.call(order == [Advisors.Id.TRANSPORT, Advisors.Id.UTILITIES, Advisors.Id.ENVIRONMENT], "Urgent comes first, then what matters most among equals (%s)" % str(order))
	var fine: Array[Dictionary] = [{"advisor": Advisors.Id.FINANCE, "severity": Advisors.Severity.GOOD}]
	assert_fn.call(Advisors.next_steps(fine).is_empty(), "Good news is not a thing to fix")

	var empty: SimWorld = SimWorld.new(1, 48, 48)
	assert_fn.call(not Advisors.next_steps(Advisors.advise(empty)).is_empty(), "A new city is told where to begin")

	var far: SimWorld = SimWorld.new(1, 48, 48)
	far.zone_layer.set_value(10, 10, Zones.Type.RESIDENTIAL_LOW)
	var told: String = ""
	for a: Dictionary in Advisors.next_steps(Advisors.advise(far)):
		told += str(a["text"])
	assert_fn.call(told.contains("not beside a road"), "Zones away from any road are explained (%s)" % told)
