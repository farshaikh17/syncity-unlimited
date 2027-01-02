class_name TestRoadMenuPictures
extends RefCounted
## Verifies that all road, bridge and traffic tools have valid menu card pictures.


static func run(assert_fn: Callable) -> void:
	# 1. Primary road cards in BottomToolbar.ITEMS["roads"]
	for item: Dictionary in BottomToolbar.ITEMS["roads"]:
		var id: String = CardPicture.id_of(item)
		var card: CardPicture = CardPicture.create(id)
		assert_fn.call(card.has_picture(), "Road item '%s' (%s) has valid picture" % [item.get("label", ""), id])
		var path: String = "res://assets/cards/%s.png" % id
		assert_fn.call(ResourceLoader.exists(path, "Texture2D"), "Road item '%s' texture exists at %s" % [id, path])
		assert_fn.call(card._texture != null, "Road item '%s' card loads texture" % id)
		card.free()

	# 2. Traffic cards in BottomToolbar.ITEMS["traffic"]
	for item: Dictionary in BottomToolbar.ITEMS["traffic"]:
		var id: String = CardPicture.id_of(item)
		var card: CardPicture = CardPicture.create(id)
		assert_fn.call(card.has_picture(), "Traffic tool '%s' (%s) has valid picture" % [item.get("label", ""), id])
		var path: String = "res://assets/cards/%s.png" % id
		assert_fn.call(ResourceLoader.exists(path, "Texture2D"), "Traffic tool '%s' texture exists at %s" % [id, path])
		assert_fn.call(card._texture != null, "Traffic tool '%s' card loads texture" % id)
		card.free()

	# 3. Road sizes in RoadOptions.SIZES
	for group: Array in RoadOptions.SIZES:
		for item: Dictionary in group:
			var rid: String = str(item["id"])
			var card: CardPicture = CardPicture.create(rid)
			assert_fn.call(card.has_picture(), "Road size '%s' has valid picture" % rid)
			assert_fn.call(card._texture != null, "Road size '%s' card loads texture" % rid)
			card.free()

	# 4. Bridge styles
	var bridge_styles: Array[String] = [
		"bridge_arch", "bridge_beam", "bridge_cable", "bridge_cantilever",
		"bridge_causeway", "bridge_drawbridge", "bridge_lift", "bridge_stone",
		"bridge_suspension", "bridge_trestle", "bridge_truss", "bridge_viaduct"
	]
	for b_id: String in bridge_styles:
		var card: CardPicture = CardPicture.create(b_id)
		assert_fn.call(card.has_picture(), "Bridge style '%s' has picture" % b_id)
		assert_fn.call(ResourceLoader.exists("res://assets/cards/%s.png" % b_id, "Texture2D"), "Bridge style '%s' file exists" % b_id)
		card.free()

	# 5. High-resolution master assets and manifest exist
	assert_fn.call(FileAccess.file_exists("res://assets/menu_pictures/roads/MANIFEST.json"), "Road menu pictures manifest exists")
	assert_fn.call(FileAccess.file_exists("res://docs/captures/menus/MENU_PICTURES_ROADS_TRANSIT_DARK.png"), "Roads & transit dark contact sheet exists")
	assert_fn.call(FileAccess.file_exists("res://docs/captures/menus/MENU_PICTURES_ROADS_TRANSIT_LIGHT.png"), "Roads & transit light contact sheet exists")
