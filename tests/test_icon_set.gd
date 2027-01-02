class_name TestIconSet
extends RefCounted
## Verifies the 100-icon set manifest, resolution tiers, alias mapping, and ToolIcon integration.


static func run(assert_fn: Callable) -> void:
	# 1. Manifest loading and counts
	var manifest: Dictionary = IconSet.get_manifest()
	assert_fn.call(not manifest.is_empty(), "IconSet: manifest loads successfully")
	var ids: Array[String] = IconSet.get_all_ids()
	assert_fn.call(ids.size() == 100, "IconSet: manifest contains exactly 100 icons (found %d)" % ids.size())

	# 2. Canonical resolution & aliases
	assert_fn.call(IconSet.canonical_id("roads") == "roads", "IconSet: canonical ID preserves exact name")
	assert_fn.call(IconSet.canonical_id("sun") == "theme_day", "IconSet: 'sun' alias maps to 'theme_day'")
	assert_fn.call(IconSet.canonical_id("money") == "treasury", "IconSet: 'money' alias maps to 'treasury'")
	assert_fn.call(IconSet.canonical_id("traffic") == "view_traffic", "IconSet: 'traffic' alias maps to 'view_traffic'")
	assert_fn.call(IconSet.canonical_id("utilities") == "power", "IconSet: 'utilities' alias maps to 'power'")
	assert_fn.call(IconSet.canonical_id("bus") == "transit_bus", "IconSet: 'bus' alias maps to 'transit_bus'")

	# 3. has_icon checks
	assert_fn.call(IconSet.has_icon("roads"), "IconSet: has_icon('roads') is true")
	assert_fn.call(IconSet.has_icon("sun"), "IconSet: has_icon('sun') alias is true")
	assert_fn.call(IconSet.has_icon("view_traffic"), "IconSet: has_icon('view_traffic') is true")
	assert_fn.call(not IconSet.has_icon("definitely_not_an_icon_12345"), "IconSet: non-existent ID returns false")

	# 4. Path resolution across size tiers
	var path_24: String = IconSet.get_icon_path("roads", 24.0)
	assert_fn.call(path_24 == "res://assets/icons/icon_set/png_24/roads_24.png", "IconSet: size 24 resolves to png_24 tier")
	var path_48: String = IconSet.get_icon_path("roads", 32.0)
	assert_fn.call(path_48 == "res://assets/icons/icon_set/png_48/roads_48.png", "IconSet: size 32 resolves to png_48 tier")
	var path_96: String = IconSet.get_icon_path("roads", 64.0)
	assert_fn.call(path_96 == "res://assets/icons/icon_set/png_96/roads_96.png", "IconSet: size 64 resolves to png_96 tier")
	var svg_path: String = IconSet.get_svg_path("roads")
	assert_fn.call(svg_path == "res://assets/icons/icon_set/svg/roads.svg", "IconSet: SVG path resolves correctly")

	# 5. ToolIcon creation and instantiation
	var icon_control: ToolIcon = ToolIcon.create("roads", 24.0)
	assert_fn.call(icon_control != null, "ToolIcon: successfully created for 'roads'")
	assert_fn.call(icon_control.icon_id == "roads", "ToolIcon: icon_id preserved")
	icon_control.queue_redraw()
	icon_control.free()

	# 6. ToolIcon creation for new set icons
	var view_icon: ToolIcon = ToolIcon.create("view_pollution", 32.0)
	assert_fn.call(view_icon != null, "ToolIcon: successfully created for new icon 'view_pollution'")
	view_icon.queue_redraw()
	view_icon.free()
