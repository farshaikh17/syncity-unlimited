class_name TestConsequenceCard
extends RefCounted
## ConsequenceCard loads, opens, closes and carries its result.

static func run(assert_fn: Callable) -> void:
	print("--- TestConsequenceCard ---")
	var card = ConsequenceCard.new()
	assert_fn.call(card != null, "ConsequenceCard can be instantiated")
	assert_fn.call(not card.is_open(), "Card starts closed")
	var result: Dictionary = {
		"price": 50000,
		"monthly_upkeep": 300,
		"big": true,
		"benefits": {"power": 200, "water": 0, "jobs": 50, "visitors": 0, "land_value": 10, "happiness": 20, "homes_reached": 0},
		"risks": [{"name": "Flood", "chance": "high", "what": "the building and the land around it"}],
	}
	card.show(result, "coal_plant", Vector2i(10, 10))
	assert_fn.call(card.is_open(), "Card opens when shown")
	card.hide()
	assert_fn.call(not card.is_open(), "Card closes on hide")
	card.show(result, "solar_farm", Vector2i(3, 4))
	assert_fn.call(card.is_open(), "Card can be shown again")
	card.hide()
