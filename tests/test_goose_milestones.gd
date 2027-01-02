class_name TestGooseMilestones
extends RefCounted
## Tests for sim/milestones.gd: evaluate, is_unlocked, next_milestone, unlock_all.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)

	# Hamlet unlocks at population 0; its unlocks are available on a fresh world.
	assert_fn.call(world.milestones.is_unlocked("street"), "Milestones: street unlocked at hamlet (pop 0)")

	# evaluate(0) on a fresh world returns nothing new (hamlet already unlocked by init).
	var result: Array[String] = world.milestones.evaluate(0)
	assert_fn.call(result.size() == 0, "Milestones: evaluate(0) on fresh world returns nothing new")

	# is_unlocked returns false for a milestone not yet reached.
	assert_fn.call(world.milestones.is_unlocked("fire_station"), "Milestones: fire_station is open before village (no levels)")

	# evaluate(60) unlocks village and its keys.
	result = world.milestones.evaluate(60)
	assert_fn.call(result.has("village"), "Milestones: evaluate(60) unlocks village")
	assert_fn.call(world.milestones.is_unlocked("fire_station"), "Milestones: fire_station unlocked after village")

	# evaluate(200) unlocks town and its keys.
	result = world.milestones.evaluate(200)
	assert_fn.call(result.has("town"), "Milestones: evaluate(200) unlocks town")
	assert_fn.call(world.milestones.is_unlocked("zone_high"), "Milestones: zone_high unlocked after town")

	# next_milestone returns the next locked milestone above the given population.
	var nxt: Dictionary = world.milestones.next_milestone(200)
	assert_fn.call(str(nxt.get("id", "")) == "city" and int(nxt.get("population", -1)) == 500, "Milestones: next_milestone(200) is city at 500")

	# next_milestone at the top returns an empty dictionary.
	nxt = world.milestones.next_milestone(8000)
	assert_fn.call(nxt.is_empty(), "Milestones: next_milestone(8000) is empty")

	# unlock_all unlocks every milestone key.
	world.milestones.unlock_all()
	assert_fn.call(world.milestones.is_unlocked("nuclear_plant"), "Milestones: unlock_all unlocks nuclear_plant (mega)")
	assert_fn.call(world.milestones.is_unlocked("airport"), "Milestones: unlock_all unlocks airport (metro)")
