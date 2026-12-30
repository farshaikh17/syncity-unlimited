class_name BridgeChoice
extends RefCounted
## Small original side-view diagrams in the actual selector. All prices are the actual command costs.
static var _icons: Dictionary = {}

static func fill(choice: OptionButton, rg: RoadGraph, road_type: String, selected: String, tile: Vector2i = Vector2i(-1, -1)) -> void:
	choice.clear()
	var choices: Array[String] = [BridgeTypes.AUTO]
	for style: String in BridgeTypes.TYPES:
		choices.append(style)
	for id: String in choices:
		var price: int = BridgeTypes.retrofit_cost(rg, tile, id) if tile.x >= 0 else BridgeTypes.unit_extra(rg, road_type, id)
		choice.add_icon_item(_icon(BridgeTypes.DEFAULT if id == BridgeTypes.AUTO else id), "%s · %s%s" % [BridgeTypes.name_of(id), "+" if tile.x < 0 else "", UiTheme.money(price)])
		var i: int = choice.item_count - 1
		choice.set_item_metadata(i, id)
		if id == selected:
			choice.select(i)


static func _icon(id: String) -> ImageTexture:
	if _icons.has(id):
		return _icons[id] as ImageTexture
	var img: Image = Image.create(48, 24, false, Image.FORMAT_RGBA8)
	img.fill(Color("#263238"))
	var c: Color = Color("#e3bd74")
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
	_icons[id] = tex
	return tex


static func _line(img: Image, a: Vector2i, b: Vector2i, c: Color) -> void:
	var n: int = maxi(absi(b.x-a.x), absi(b.y-a.y))
	for i: int in range(n+1):
		var pt: Vector2i = Vector2i(Vector2(a).lerp(Vector2(b), float(i)/maxi(1,n)).round())
		img.set_pixelv(pt, c)
