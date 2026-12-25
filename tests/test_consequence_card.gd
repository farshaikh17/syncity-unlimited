class_name TestConsequenceCard
extends RefCounted

static func run(assert_fn: Callable) -> void:
	var card = ConsequenceCard.new()
	assert_fn.call(card != null, "ConsequenceCard can be instantiated")
	card.free()
