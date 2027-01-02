extends RefCounted
## The imported textures must come from the actual geometry generator, not a
## stand-in glyph, and the transit toolbar must resolve those textures.
const Generator = preload("res://tools/make_transit_card_pictures.gd")
const Portrait = preload("res://tools/card_mesh_portrait.gd")


static func run(assert_fn: Callable) -> void:
	var defs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/transit.json")) as Dictionary
	for id: String in Generator.IDS:
		var path: String = "res://assets/cards/%s.png" % id
		var picture: CardPicture = CardPicture.create(id)
		assert_fn.call(picture._texture != null and picture.has_picture(), "%s card loads its actual model thumbnail" % id)
		picture.free()
		var image: Image = Image.new()
		image.load_png_from_buffer(FileAccess.get_file_as_bytes(path))
		var rendered: Image = Portrait.portrait(Generator.stop_mesh(id, Color(str(defs["modes"][id]["color"]))))
		assert_fn.call(image != null and rendered != null and image.get_size() == Vector2i(256, 152) and _matches(image, rendered) and image.get_used_rect().has_area(), "%s thumbnail matches the game's stop/track mesh" % id)
	for item: Dictionary in BottomToolbar.ITEMS["transit"]:
		if item.has("transit"):
			var picture: CardPicture = CardPicture.create(CardPicture.id_of(item))
			assert_fn.call(picture._texture != null, "%s resolves a real-model thumbnail" % item["label"])
			picture.free()

	for id: String in Generator.LANDMARKS:
		var picture: CardPicture = CardPicture.create(id)
		var image: Image = Image.new()
		image.load_png_from_buffer(FileAccess.get_file_as_bytes("res://assets/cards/%s.png" % id))
		assert_fn.call(picture._texture != null and _matches(image, Portrait.portrait(Generator.landmark_mesh(id))), "%s card matches its real landmark mesh" % id)
		picture.free()

	for category: String in ["services", "parks"]:
		for item: Dictionary in BottomToolbar.ITEMS[category]:
			var id: String = str(item.get("service", item.get("tool", "")))
			if id in ["day_centre", "care_home", "cemetery", "crematorium", "trees"]:
				assert_fn.call(CardPicture.id_of(item) == id, "%s uses its own real mesh rather than another building's picture" % id)
	# The side-menu branch already rendered these actual road meshes; both
	# menu layouts must use precisely the same texture assets.
	for id: String in ["street", "road", "avenue", "boulevard", "grand_boulevard", "one_way", "highway", "expressway", "bridge", "tunnel", "roundabout", "footbridge", "flyover", "ramp", "interchange", "cloverleaf", "trumpet"]:
		var picture: CardPicture = CardPicture.create(id)
		assert_fn.call(picture._texture != null and picture._texture.get_size() == Vector2(256, 152), "%s uses the existing real road mesh card" % id)
		picture.free()


## Allow one percent of pixels to differ slightly due to CPU raster rounding.
static func _matches(a: Image, b: Image) -> bool:
	if a == null or b == null or a.is_empty() or b.is_empty() or a.get_size() != b.get_size():
		return false
	var differences: int = 0
	var data_a: PackedByteArray = a.get_data()
	var data_b: PackedByteArray = b.get_data()
	for i: int in range(0, data_a.size(), 4):
		for channel: int in range(4):
			if absi(int(data_a[i + channel]) - int(data_b[i + channel])) > 3:
				differences += 1
				break
	return a.get_used_rect().has_area() and differences <= a.get_width() * a.get_height() * 0.01
