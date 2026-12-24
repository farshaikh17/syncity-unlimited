class_name TestGooseCivics
extends RefCounted
## Tests for sim/civics.gd: rating_word, life_expectancy, measure, step_month.

static func run(assert_fn: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	var civics: CivicsSystem = world.civics

	# rating_word for each band.
	assert_fn.call(CivicsSystem.rating_word(90.0) == "Loved", "Civics: rating_word(90) is Loved")
	assert_fn.call(CivicsSystem.rating_word(70.0) == "Popular", "Civics: rating_word(70) is Popular")
	assert_fn.call(CivicsSystem.rating_word(50.0) == "Fine", "Civics: rating_word(50) is Fine")
	assert_fn.call(CivicsSystem.rating_word(35.0) == "Unpopular", "Civics: rating_word(35) is Unpopular")
	assert_fn.call(CivicsSystem.rating_word(20.0) == "Hated", "Civics: rating_word(20) is Hated")

	# life_expectancy = 48 + health * 0.38.
	civics.health = 50.0
	assert_fn.call(civics.life_expectancy() == 67.0, "Civics: life_expectancy at health 50 is 67.0")
	civics.health = 100.0
	assert_fn.call(civics.life_expectancy() == 86.0, "Civics: life_expectancy at health 100 is 86.0")
	civics.health = 0.0
	assert_fn.call(civics.life_expectancy() == 48.0, "Civics: life_expectancy at health 0 is 48.0")

	# measure on an empty world leaves averages at defaults.
	civics.measure(world)
	assert_fn.call(civics.avg_crime == 0.0, "Civics: measure on empty world has avg_crime 0")
	assert_fn.call(civics.avg_air == 0.0, "Civics: measure on empty world has avg_air 0")
	assert_fn.call(civics.avg_land_value == 64.0, "Civics: measure on empty world has avg_land_value 64.0")
	assert_fn.call(civics.cover["education"] == 0.0, "Civics: measure on empty world has education cover 0")

	# step_month on an empty world keeps values in valid range.
	civics.step_month(world)
	assert_fn.call(civics.rating >= 0.0 and civics.rating <= 100.0, "Civics: step_month keeps rating in range")
	assert_fn.call(civics.health >= 0.0 and civics.health <= 100.0, "Civics: step_month keeps health in range")
	assert_fn.call(civics.education >= 0.0 and civics.education <= 100.0, "Civics: step_month keeps education in range")

