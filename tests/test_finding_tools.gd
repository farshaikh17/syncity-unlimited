class_name TestFindingTools
extends RefCounted
## Verification tests for G-01 (PLAYTEST-1 items 3.1 to 3.4):
## - Every tool shows from the start in a new city, locked ones greyed with how to unlock them.
## - Homes, shops and industry each show plain Low, Medium and High density.
## - Zoning says Free to zone and explains buildings grow by themselves; Farm Estate shows its real cost.
## - Landmarks (rewards, special, future) are non-empty and show what is coming and how to earn it.


static func run(check: Callable) -> void:
	_all_tools_visible_from_start(check)
	_clear_zone_densities_and_pricing(check)
	_landmarks_show_coming_and_how_to_earn(check)


static func _make_toolbar() -> Array:
	var world: SimWorld = SimWorld.new(42, 32, 32)
	var tc: ToolController = ToolController.new()
	tc.sim_world = world
	var bar: BottomToolbar = BottomToolbar.new()
	bar.setup(tc)
	return [world, tc, bar]


static func _all_tools_visible_from_start(check: Callable) -> void:
	var ctx: Array = _make_toolbar()
	var tc: ToolController = ctx[1] as ToolController
	var bar: BottomToolbar = ctx[2] as BottomToolbar
	var missing: Array[String] = []
	var unexplained: Array[String] = []
	for cat_v: Variant in BottomToolbar.ITEMS.keys():
		var cat: String = str(cat_v)
		bar.open_category(cat)
		var expected_count: int = (BottomToolbar.ITEMS[cat] as Array).size()
		if bar._cards.size() != expected_count:
			missing.append("%s (%d/%d)" % [cat, bar._cards.size(), expected_count])
		for btn_v: Variant in bar._cards.keys():
			var btn: Button = btn_v as Button
			var item: Dictionary = bar._cards[btn] as Dictionary
			if btn.disabled:
				var reason: String = bar._lock_reason(item)
				if reason.is_empty() or reason == "Locked":
					unexplained.append(str(item["label"]))
	check.call(missing.is_empty(), "G-01 3.1: Every build tray shows all tools from the start in a new city (missing: %s)" % str(missing))
	check.call(unexplained.is_empty(), "G-01 3.1: Every locked tool explains how to unlock it (unexplained: %s)" % str(unexplained))
	bar.free()
	tc.free()


static func _clear_zone_densities_and_pricing(check: Callable) -> void:
	var ctx: Array = _make_toolbar()
	var tc: ToolController = ctx[1] as ToolController
	var bar: BottomToolbar = ctx[2] as BottomToolbar
	var expected_titles: Dictionary = {
		"homes": ["Low Density Homes", "Medium Density Homes", "High Density Homes"],
		"shops": ["Low Density Shops", "Medium Density Shops", "High Density Shops"],
		"industry": ["Low Density Industry", "Medium Density Industry", "High Density Industry"],
	}
	for cat: String in expected_titles.keys():
		bar.open_category(cat)
		var shown: Array[String] = []
		for btn_v: Variant in bar._cards.keys():
			var item: Dictionary = bar._cards[btn_v] as Dictionary
			shown.append(BottomToolbar._card_title(item))
		for title: String in expected_titles[cat] as Array:
			check.call(shown.has(title), "G-01 3.2: %s tray clearly shows '%s'" % [cat, title])

	bar.open_category("industry")
	var workshop_btn: Button = null
	for btn_v: Variant in bar._cards.keys():
		var item: Dictionary = bar._cards[btn_v] as Dictionary
		if str(item["label"]) == "Workshops":
			workshop_btn = btn_v as Button
	check.call(workshop_btn != null, "G-01 3.3: Low Density Industry (Workshops) card exists")
	if workshop_btn != null:
		bar._explain(workshop_btn)
		check.call(bar._price_text(bar._cards[workshop_btn]) == "Free to zone" and bar._info_stats.text.contains("grow by themselves"),
			"G-01 3.3: Zone cards say Free to zone and explain buildings grow by themselves")
	bar.open_category("power")
	var farm_btn: Button = null
	for btn_v: Variant in bar._cards.keys():
		var item: Dictionary = bar._cards[btn_v] as Dictionary
		if str(item["label"]) == "Farm Estate":
			farm_btn = btn_v as Button
	check.call(farm_btn != null, "G-01 3.3: Farm Estate card is visible from the start")
	if farm_btn != null:
		bar._explain(farm_btn)
		check.call(bar._price_text(bar._cards[farm_btn]) == "$2,000" and bar._info_stats.text.contains("$2,000") and bar._info_stats.text.contains("Opens at 60 people"),
			"G-01 3.3: Farm Estate shows its $2,000 build cost and unlock population instead of reading as free")
	bar.free()
	tc.free()


static func _landmarks_show_coming_and_how_to_earn(check: Callable) -> void:
	var ctx: Array = _make_toolbar()
	var tc: ToolController = ctx[1] as ToolController
	var bar: BottomToolbar = ctx[2] as BottomToolbar
	for cat: String in ["rewards", "special", "future"]:
		bar.open_category(cat)
		check.call(not bar._cards.is_empty(), "G-01 3.4: Landmarks '%s' tray is not empty in a new city" % cat)
		check.call(bar._coming_note.visible and not bar._coming_note.text.is_empty(),
			"G-01 3.4: Landmarks '%s' tray shows what is coming next" % cat)
	bar.open_category("rewards")
	var statue_btn: Button = null
	var mind_btn: Button = null
	for btn_v: Variant in bar._cards.keys():
		var item: Dictionary = bar._cards[btn_v] as Dictionary
		if str(item["label"]) == "City Statue":
			statue_btn = btn_v as Button
		elif str(item["label"]) == "Mind Campus":
			mind_btn = btn_v as Button
	if statue_btn != null:
		bar._explain(statue_btn)
		check.call(bar._info_stats.text.contains("How to earn") and bar._info_stats.text.contains("200 people") and bar._info_stats.text.contains("mayor rating 55+"),
			"G-01 3.4: City Statue shows population and mayor rating needed to earn it")
	if mind_btn != null:
		bar._explain(mind_btn)
		check.call(bar._info_stats.text.contains("8,000 people") and bar._info_stats.text.contains("20,000 people to start"),
			"G-01 3.4: Mind Campus shows milestone and mega-project population needed")
	bar.free()
	tc.free()
