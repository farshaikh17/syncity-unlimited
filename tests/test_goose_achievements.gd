class_name TestGooseAchievements
extends RefCounted
## Tests for sim/achievements.gd: evaluate, is_unlocked.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	var achievements: AchievementSystem = AchievementSystem.new()

	# is_unlocked: not unlocked on fresh world
	assert_fn.call(achievements.is_unlocked("first_town") == false, "Achievements: is_unlocked false on fresh world")

	# is_unlocked: returns false for non-existent id
	assert_fn.call(achievements.is_unlocked("nonexistent") == false, "Achievements: is_unlocked false for unknown id")

	# defs: loaded from achievements.json
	assert_fn.call(achievements.defs.size() > 0, "Achievements: defs loaded from JSON")

	# evaluate: runs on fresh world, first_town still not locked (pop too low)
	achievements.evaluate(world)
	assert_fn.call(achievements.is_unlocked("first_town") == false, "Achievements: is_unlocked still false after evaluate")

	# is_unlocked: true after manually adding to unlocked list
	achievements.unlocked.append("first_town")
	assert_fn.call(achievements.is_unlocked("first_town") == true, "Achievements: is_unlocked true after adding")

	# evaluate: skips already-unlocked achievements, stays true
	achievements.evaluate(world)
	assert_fn.call(achievements.is_unlocked("first_town") == true, "Achievements: is_unlocked stays true after evaluate")

