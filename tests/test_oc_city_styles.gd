class_name TestOCCityStyles
extends RefCounted
## V3-831 every city style grows buildings: every look in CityThemes.ORDER is a real theme with a
## name, and resolving a building's look for each style gives a real look.

static func run(assert_fn: Callable) -> void:
	assert_fn.call(CityThemes.ORDER.size() > 0, "City styles: there are styles to check")
	for theme: String in CityThemes.ORDER:
		assert_fn.call(CityThemes.is_theme(theme), "City styles: %s is a real theme" % theme)
		assert_fn.call(not CityThemes.theme_name(theme).is_empty(), "City styles: %s has a name" % theme)
		assert_fn.call(not CityThemes.theme_text(theme).is_empty() or theme == "mono", "City styles: %s has a description" % theme)

	# Resolving a building's look through each district style gives a real look (never crashes).
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	for theme: String in CityThemes.ORDER:
		var look: String = CityThemes.resolve("", "", {}, theme, 1)
		assert_fn.call(not look.is_empty(), "City styles: resolving %s gives a look (%s)" % [theme, look])

	# The classic and mixed pseudo-themes resolve without crashing.
	assert_fn.call(CityThemes.resolve(CityThemes.CLASSIC, "", {}, "", 1) == "", "City styles: classic resolves to no look")
	assert_fn.call(CityThemes.is_theme(CityThemes.MIXED) == false, "City styles: mixed is not a single theme")
