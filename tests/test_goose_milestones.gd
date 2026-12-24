class_name TestGooseMilestones
extends RefCounted
## Tests for sim/milestones.gd: evaluate, is_unlocked, next_milestone, unlock_all.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)

	# evaluate(0) unlocks the first milestone (hamlet at population 0).
	var first: Array[String] = world.milestones.evaluate(0)
	assert_fn.call(first.has("hamlet"), "Milestones: evaluate(0) unlocks hamlet")
	assert_fn.call(world.milestones.current_name == "Hamlet", "Milestones: current name becomes Hamlet")

	# After hamlet, its unlock keys are available.
	assert_fn.call(world.milestones.is_unlocked("street"), "Milestones: street unlocked after hamlet")
	assert_fn.call(world.milestones.is_unlocked("zone_low"), "Milestones: zone_low unlocked after hamlet")

	# zone_high is not unlocked yet (needs town at population 200).
	assert_fn.call(not world.milestones.is_unlocked("zone_high"), "Milestones: zone_high not unlocked at population 0")

	# evaluate(60) unlocks village.
	var second: Array[String] = world.milestones.evaluate(60)
	assert_fn.call(second.has("village"), "Milestones: evaluate(60) unlocks village")
	assert_fn.call(world.milestones.is_unlocked("fire_station"), "Milestones: fire_station unlocked after village")

	# next_milestone(60) is town (population 200).
	var nxt: Dictionary = world.milestones.next_milestone(60)
	assert_fn.call(str(nxt.get("id", "")) == "town", "Milestones: next_milestone(60) is town")

	# next_milestone(0) is village (population 60).
	var nxt0: Dictionary = world.milestones.next_milestone(0)
	assert_fn.call(str(nxt0.get("id", "")) == "village", "Milestones: next_milestone(0) is village")

	# next_milestone(8000) is empty (no more milestones after mega).
	var nxt_max: Dictionary = world.milestones.next_milestone(8000)
	assert_fn.call(nxt_max.is_empty(), "Milestones: next_milestone(8000) is empty")

	# evaluate(60) again returns nothing new (already unlocked).
	var again: Array[String] = world.milestones.evaluate(60)
	assert_fn.call(again.is_empty(), "Milestones: evaluate(60) a second time unlocks nothing")

	# unlock_all() makes everything unlocked.
	world.milestones.unlock_all()
	assert_fn.call(world.milestones.is_unlocked("zone_high"), "Milestones: zone_high unlocked after unlock_all()")
	assert_fn.call(world.milestones.is_unlocked("nuclear_plant"), "Milestones: nuclear_plant unlocked after unlock_all()")
