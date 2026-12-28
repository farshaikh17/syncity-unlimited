extends RefCounted
## What the advisers gained from Gemini's day work: a first step for money trouble, and a spoken line on each item.


static func run(assert_fn: Callable) -> void:
	var w: SimWorld = SimWorld.new()
	w.funds = 5000
	w.budget.last_net = -500
	w.budget.last_service_upkeep = 600
	var money: Dictionary = _find(Advisors.advise(w), "net_loss")
	assert_fn.call(str(money.get("text", "")).contains("Best first step: Trim service budgets"), "a losing city is told the first step")
	assert_fn.call(not str((money.get("voice", {}) as Dictionary).get("line1", "")).is_empty(), "the money item carries a spoken line")

	w.budget.last_tax_income = 2000
	w.budget.last_service_upkeep = 0
	w.funds = -100
	var debt: Dictionary = _find(Advisors.advise(w), "debt")
	assert_fn.call(str(debt.get("text", "")).contains("Best first step: Raise taxes"), "with no services to trim, a city in debt is told to raise taxes")

	for item: Dictionary in Advisors.advise(w):
		assert_fn.call(item.get("voice") is Dictionary, "every advice item has a voice entry")


static func _find(advice: Array[Dictionary], problem: String) -> Dictionary:
	for a: Dictionary in advice:
		if str(a["problem"]) == problem:
			return a
	return {}
