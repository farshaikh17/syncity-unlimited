class_name TestMenuPicturesAll
extends RefCounted
## Verifies that all build menu cards across zones, services, utilities, transport,
## parks, and landmarks have valid textures, manifests, and contact sheets (Job A3).


static func run(assert_fn: Callable) -> void:
	# 1. Verify Category Manifests and High-Resolution Master Assets
	var categories: Dictionary = {
		"zones": 10,
		"services": 19,
		"utilities": 20,
		"transport": 12,
		"parks": 14,
		"landmarks": 23,
	}

	for cat_name: String in categories:
		var manifest_path: String = "res://assets/menu_pictures/%s/MANIFEST.json" % cat_name
		assert_fn.call(FileAccess.file_exists(manifest_path), "Manifest exists for category '%s'" % cat_name)
		var text: String = FileAccess.get_file_as_string(manifest_path)
		var manifest: Dictionary = JSON.parse_string(text) as Dictionary
		assert_fn.call(manifest != null, "Manifest parsed successfully for '%s'" % cat_name)
		assert_fn.call(manifest.get("count", 0) == categories[cat_name], "Manifest item count correct for '%s' (%d)" % [cat_name, categories[cat_name]])
		var pics: Array = manifest.get("pictures", []) as Array
		assert_fn.call(pics.size() == categories[cat_name], "Manifest picture list length matches for '%s'" % cat_name)
		for pic: Dictionary in pics:
			var hires_path: String = str(pic.get("hires_path", ""))
			var card_path: String = str(pic.get("card_path", ""))
			assert_fn.call(FileAccess.file_exists(hires_path), "Master hires image exists: %s" % hires_path)
			assert_fn.call(ResourceLoader.exists(card_path, "Texture2D"), "Card texture exists: %s" % card_path)

	# 2. Verify Dark and Light Contact Sheets for Safar's Visual Inspection
	assert_fn.call(FileAccess.file_exists("res://docs/captures/menus/MENU_PICTURES_ZONES_SERVICES_DARK.png"), "Zones & services dark contact sheet exists")
	assert_fn.call(FileAccess.file_exists("res://docs/captures/menus/MENU_PICTURES_ZONES_SERVICES_LIGHT.png"), "Zones & services light contact sheet exists")

	# 3. Verify Build Menu Cards in BottomToolbar.ITEMS
	var menu_categories: Array[String] = [
		"homes", "shops", "industry", "dezone",
		"services", "schools",
		"power", "water", "sewage", "mines",
		"transit",
		"parks", "waterfront",
		"rewards", "future", "special"
	]

	for category: String in menu_categories:
		if not BottomToolbar.ITEMS.has(category):
			continue
		for item: Dictionary in BottomToolbar.ITEMS[category]:
			var id: String = CardPicture.id_of(item)
			if id.is_empty():
				continue
			var card: CardPicture = CardPicture.create(id)
			assert_fn.call(card.has_picture(), "Category '%s' item '%s' (%s) has valid picture" % [category, item.get("label", ""), id])
			assert_fn.call(card._texture != null, "Category '%s' item '%s' (%s) loads card texture" % [category, item.get("label", ""), id])
			card.free()

	# 4. Specific checks for previously missing cards now connected
	var new_cards: Array[String] = [
		"zone_0", "water_pipe", "lines", "beach", "promenade",
		"riverfront_walk", "marina", "pier", "lifeguard_post",
		"cafe", "freight_station", "cruise_port"
	]
	for nc_id: String in new_cards:
		var card: CardPicture = CardPicture.create(nc_id)
		assert_fn.call(card.has_picture(), "Newly connected card '%s' has_picture()" % nc_id)
		assert_fn.call(card._texture != null, "Newly connected card '%s' has non-null _texture" % nc_id)
		card.free()
