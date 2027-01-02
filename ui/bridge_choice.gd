class_name BridgeChoice
extends RefCounted
## Small original side-view diagrams in the actual selector. All prices are the actual command costs.
static var _icons: Dictionary = {}

static func fill(choice: OptionButton, rg: RoadGraph, road_type: String, selected: String, tile: Vector2i = Vector2i(-1, -1)) -> void:
	# Theme changes redraw the existing preview without rebuilding the
	# list or changing the selected bridge and its actual cost.
	if not choice.has_meta("bridge_palette_listener"):
		choice.set_meta("bridge_palette_listener", true)
		choice.theme_changed.connect(func() -> void: _refresh_icons(choice))
	choice.clear()
	for id: String in BridgeTypes.TYPES:
		var price: int = BridgeTypes.retrofit_cost(rg, tile, id) if tile.x >= 0 else BridgeTypes.unit_extra(rg, road_type, id)
		choice.add_icon_item(_icon(id), "%s · %s%s" % [BridgeTypes.name_of(id), "+" if tile.x < 0 else "", UiTheme.money(price)])
		var i: int = choice.item_count - 1
		choice.set_item_metadata(i, id)
		if id == selected:
			choice.select(i)


static func _refresh_icons(choice: OptionButton) -> void:
	for i: int in range(choice.item_count):
		var id: String = str(choice.get_item_metadata(i))
		if id in BridgeTypes.TYPES:
			var texture: ImageTexture = _icon(id)
			if choice.get_item_icon(i) != texture:
				choice.set_item_icon(i, texture)


static func _icon(id: String) -> ImageTexture:
	var c: Color = UiTheme.TEXT
	var key: String = id + ":" + c.to_html()
	if _icons.has(key):
		return _icons[key] as ImageTexture
	var img: Image = Image.create(48, 24, false, Image.FORMAT_RGBA8)
	img.fill(Color.TRANSPARENT)
	_line(img, Vector2i(1, 15), Vector2i(46, 15), c)
	_line(img, Vector2i(1, 16), Vector2i(46, 16), c)
	match id:
		"stone", "arch", "viaduct":
			for x: int in [4, 24]:
				_line(img, Vector2i(x, 22), Vector2i(x+10, 16), c)
				_line(img, Vector2i(x+10, 16), Vector2i(x+20, 22), c)
		"truss", "cantilever", "trestle":
			var y: int = 21 if id == "trestle" else 5
			for x: int in [4, 14, 24, 34]:
				_line(img, Vector2i(x, 15), Vector2i(x+5, y), c)
				_line(img, Vector2i(x+5, y), Vector2i(x+10, 15), c)
		"suspension", "cable", "lift", "drawbridge":
			for x: int in [12, 35]:
				_line(img, Vector2i(x, 2), Vector2i(x, 22), c)
				_line(img, Vector2i(x, 2), Vector2i(24, 14), c)
			if id == "lift":
				_line(img, Vector2i(12, 2), Vector2i(35, 2), c)
		_:
			for x: int in [8, 24, 40]:
				_line(img, Vector2i(x, 16), Vector2i(x, 22), c)
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_icons[key] = tex
	return tex


static func _line(img: Image, a: Vector2i, b: Vector2i, c: Color) -> void:
	var n: int = maxi(absi(b.x-a.x), absi(b.y-a.y))
	for i: int in range(n+1):
		var pt: Vector2i = Vector2i(Vector2(a).lerp(Vector2(b), float(i)/maxi(1,n)).round())
		img.set_pixelv(pt, c)
