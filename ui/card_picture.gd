class_name CardPicture
extends Control
## The picture on a build card: the building itself (assets/cards, made by tools/make_card_pictures.gd), or a small drawing for
## roads, traffic tools and transport. Drawings are laid out on 118x70.

const GRASS: Color = Color("62754f")
const ASPHALT: Color = Color("4a5056")
const PAVEMENT: Color = Color("c3c6c2")
const LINE: Color = Color("f4f1e4")
const YELLOW: Color = Color("ffc233")
const SKY: Color = Color("37444c")
const SIGN_BLUE: Color = Color("2464a8")
const SIGN_RED: Color = Color("c8352c")

var picture_id: String = ""
var locked: bool = false
var _texture: Texture2D
var _approved_icon: Texture2D


static func create(p_id: String, p_locked: bool = false) -> CardPicture:
	var p: CardPicture = CardPicture.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.clip_contents = true
	p.show_id(p_id, p_locked)
	return p


## Changes the picture. A dim one stands for something locked or abandoned.
func show_id(p_id: String, dim: bool = false) -> void:
	picture_id = p_id
	locked = dim
	_texture = MenuArt.texture(MenuArt.card_path(p_id))
	_approved_icon = MenuArt.texture(MenuArt.approved_card_path(p_id))
	modulate = Color(0.50, 0.55, 0.60) if dim else Color.WHITE
	queue_redraw()


## The picture that belongs to an entry of the build menu.
static func id_of(item: Dictionary) -> String:
	if item.has("picture"):
		return str(item["picture"])
	if item.has("zone"):
		return "zone_%d" % int(item["zone"])
	for key: String in ["service", "road", "tool", "transit", "panel", "waterfront"]:
		if item.has(key):
			return str(item[key])
	return ""


func has_picture() -> bool:
	return _texture != null or picture_id.begins_with("median_") or picture_id.begins_with("walk_") or picture_id.begins_with("bridge_") or picture_id in ["zone_0", "street", "road", "avenue", "boulevard", "grand_boulevard", "one_way", "bridge", "tunnel", "highway", "expressway", "ramp", "trumpet", "cloverleaf", "interchange", "roundabout", "junction_lights", "junction_stop", "lanes", "footpath", "cycle_path", "footbridge", "flyover", "reshape", "bus_lane", "trucks", "flip", "jams", "toll", "bus", "tram", "metro", "train", "highspeed", "monorail", "ferry", "skytrain", "lines", "power_line", "water_pipe", "geothermal_plant", "casino", "casino_resort", "sewage_plant", "sewage_outlet", "beach", "promenade", "riverfront_walk", "marina", "pier", "lifeguard_post", "cafe", "cruise_port", "freight_station"]


func _draw() -> void:
	if _texture != null:
		draw_rect(Rect2(Vector2.ZERO, size), SKY)
		var scaled: Vector2 = _texture.get_size() * minf(size.x / _texture.get_width(), size.y / _texture.get_height())
		draw_texture_rect(_texture, Rect2((size - scaled) * 0.5, scaled), false)
		# Retain the actual building/road portrait. The approved tool image
		# only occupies spare space above it, never covers the mesh or text.
		var spare: float = floorf((size.y - scaled.y) * 0.5)
		var icon_size: float = minf(22.0, minf(spare, size.x))
		if _approved_icon != null and _approved_icon != _texture and icon_size >= 12.0:
			var art_size: Vector2 = _approved_icon.get_size() * minf(icon_size / _approved_icon.get_width(), icon_size / _approved_icon.get_height())
			draw_texture_rect(_approved_icon, Rect2(Vector2(size.x - art_size.x, (spare - art_size.y) * 0.5), art_size), false)
		return
	draw_rect(Rect2(Vector2.ZERO, size), GRASS)
	draw_set_transform(Vector2.ZERO, 0.0, size / Vector2(118, 70))
	if picture_id.begins_with("median_") or picture_id.begins_with("walk_"):
		_road_option()
		return
	match picture_id:
		"zone_0":
			draw_rect(Rect2(41, 17, 36, 36), LINE, false, 2.0)
			draw_line(Vector2(44, 50), Vector2(74, 20), LINE, 2.5, true)
		"street":
			_road(16, 0)
		"road":
			_road(26, 1)
		"avenue":
			_road(44, 2)
			for x: float in [12.0, 36.0, 60.0, 84.0, 108.0]:
				draw_circle(Vector2(x, 35), 4.5, Color("4f7a3a"))
		"boulevard":
			_road(58, 2)
			_dashes(Vector2(0, 19), Vector2(118, 19))
			_dashes(Vector2(0, 51), Vector2(118, 51))
		"one_way":
			_road(32, 1)
			_arrow([26, 26, 79, 26], Vector2.RIGHT)
			_arrow([26, 44, 79, 44], Vector2.RIGHT)
		"bridge":
			draw_rect(Rect2(0, 0, 118, 70), Color("3e7fa6"))
			for x: float in [26.0, 84.0]:
				draw_rect(Rect2(x, 37, 8, 25), PAVEMENT)
			draw_rect(Rect2(0, 22, 118, 24), PAVEMENT)
			draw_rect(Rect2(0, 25, 118, 18), ASPHALT)
			_dashes(Vector2(0, 34), Vector2(118, 34))
		"tunnel":
			_road(26, 1)
			draw_rect(Rect2(40, 0, 38, 70), GRASS)
			draw_rect(Rect2(40, 20, 38, 30), Color("26343c"))
			draw_dashed_line(Vector2(40, 35), Vector2(78, 35), LINE, 1.6, 8.0)
		"highway":
			for y: float in [10.0, 38.0]:
				draw_rect(Rect2(0, y, 118, 22), ASPHALT)
				draw_line(Vector2(0, y + 1.5), Vector2(118, y + 1.5), LINE, 1.2)
				draw_line(Vector2(0, y + 20.5), Vector2(118, y + 20.5), LINE, 1.2)
				_dashes(Vector2(0, y + 11), Vector2(118, y + 11))
		"ramp":
			_way([0, 20, 118, 20], 16)
			_way([20, 70, 34, 48, 62, 32, 118, 24], 9)
		"trumpet":
			_way([0, 16, 118, 16], 12)
			draw_arc(Vector2(73, 38), 11, 0, TAU, 28, LINE, 8.4, true)
			draw_arc(Vector2(73, 38), 11, 0, TAU, 28, ASPHALT, 6, true)
			_way([59, 70, 59, 46, 56, 36, 48, 27, 36, 20, 20, 17], 7)
			_way([59, 56, 66, 58, 84, 52, 94, 38, 104, 22, 118, 18], 6)
		"cloverleaf":
			for c: Vector2 in [Vector2(41, 19), Vector2(77, 19), Vector2(41, 51), Vector2(77, 51)]:
				draw_arc(c, 11, 0, TAU, 24, ASPHALT, 6)
			_way([59, 0, 59, 70], 11)
			_way([0, 35, 118, 35], 11)
		"interchange":
			_way([59, 0, 59, 70], 10)
			_way([6, 35, 59, 10, 112, 35, 59, 60, 6, 35], 6)
			_way([0, 35, 118, 35], 13)
		"roundabout":
			_way([0, 35, 118, 35], 13)
			_way([59, 0, 59, 70], 13)
			draw_circle(Vector2(59, 35), 25, ASPHALT)
			draw_circle(Vector2(59, 35), 11, GRASS)
			draw_arc(Vector2(59, 35), 11, 0, TAU, 32, LINE, 1.4)
		"junction_lights":
			_junction()
			draw_rect(Rect2(46, 6, 26, 58), Color("22282c"))
			for i: int in range(3):
				draw_circle(Vector2(59, 16 + i * 19), 7.5, [Color("ff5a4a"), YELLOW, Color("52d273")][i])
		"junction_stop":
			_junction()
			_octagon(28, Color.WHITE)
			_octagon(25.5, SIGN_RED)
			_words("STOP", 19)
		"lanes":
			draw_rect(Rect2(14, 0, 90, 70), ASPHALT)
			for x: float in [44.0, 74.0]:
				_dashes(Vector2(x, 0), Vector2(x, 70))
			_arrow([29, 60, 29, 30, 20, 24], Vector2(-1, 0))
			_arrow([59, 60, 59, 22], Vector2(0, -1))
			_arrow([89, 60, 89, 30, 98, 24], Vector2(1, 0))
		"footbridge":
			draw_rect(Rect2(0, 48, 118, 18), ASPHALT)
			draw_rect(Rect2(22, 22, 74, 7), Color("cfcac0"))
			for x: float in [22.0, 90.0]:
				draw_rect(Rect2(x, 29, 6, 22), Color("aeb8be"))
			draw_circle(Vector2(58, 11), 4.0, Color("3f4a52"))
			draw_rect(Rect2(55, 15, 6, 8), Color("a14f3f"))
		"flyover":
			draw_rect(Rect2(0, 52, 118, 14), ASPHALT)
			draw_rect(Rect2(48, 40, 22, 30), ASPHALT)
			for x: float in [30.0, 86.0]:
				draw_rect(Rect2(x, 30, 5, 24), Color("aeb8be"))
			draw_polyline(PackedVector2Array([Vector2(0, 50), Vector2(26, 28), Vector2(92, 28), Vector2(118, 50)]), Color("cfcac0"), 7.0)
		"footpath":
			draw_rect(Rect2(0, 18, 118, 34), Color("cfc6b2"))
			for x: float in [20.0, 58.0, 96.0]:
				draw_circle(Vector2(x, 14), 9.0, Color("5c8f45"))
			for x: float in [34.0, 74.0]:
				draw_circle(Vector2(x, 29), 4.0, Color("3f4a52"))
				draw_rect(Rect2(x - 3, 33, 6, 12), Color("a14f3f"))
		"cycle_path":
			draw_rect(Rect2(0, 20, 118, 30), Color("33857a"))
			for x: float in [40.0, 76.0]:
				draw_arc(Vector2(x, 38), 10.0, 0.0, TAU, 20, Color.WHITE, 2.5)
			draw_polyline(PackedVector2Array([Vector2(40, 38), Vector2(52, 24), Vector2(68, 24), Vector2(76, 38), Vector2(56, 38), Vector2(52, 24)]), Color.WHITE, 2.5)
		"reshape":
			draw_rect(Rect2(0, 6, 118, 58), ASPHALT)
			draw_rect(Rect2(0, 26, 118, 18), Color("5c8f45"))
			for x: float in [18.0, 46.0, 74.0, 102.0]:
				draw_circle(Vector2(x, 35), 6.0, Color("3f6e2f"))
			_dashes(Vector2(0, 16), Vector2(118, 16))
			_dashes(Vector2(0, 54), Vector2(118, 54))
		"bus_lane":
			draw_rect(Rect2(0, 6, 118, 58), ASPHALT)
			draw_rect(Rect2(0, 36, 118, 26), Color("a8443c"))
			_dashes(Vector2(0, 35), Vector2(118, 35))
			_vehicle(Rect2(36, 40, 46, 18), YELLOW)
		"trucks":
			_sign_ring()
			draw_rect(Rect2(43, 27, 20, 15), Color("22282c"))
			draw_rect(Rect2(64, 32, 10, 10), Color("22282c"))
			draw_circle(Vector2(49, 44), 3.2, Color("22282c"))
			draw_circle(Vector2(69, 44), 3.2, Color("22282c"))
			draw_line(Vector2(42, 18), Vector2(76, 52), SIGN_RED, 4)
		"toll":
			_road(30, 0)
			draw_circle(Vector2(59, 34), 15, Color("e8b83a"))
			draw_string(ThemeDB.fallback_font, Vector2(53, 42), "$", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("22282c"))
		"flip":
			_road(30, 0)
			draw_rect(Rect2(22, 21, 74, 28), Color.WHITE)
			draw_rect(Rect2(24, 23, 70, 24), SIGN_BLUE)
			_arrow([32, 35, 76, 35], Vector2(1, 0))
		"jams":
			_junction()
			for p: Vector2 in [Vector2(6, 38), Vector2(24, 38), Vector2(72, 24), Vector2(90, 24), Vector2(108, 24)]:
				_vehicle(Rect2(p, Vector2(14, 8)), Color("ff6a55"))
			for y: float in [2.0, 14.0, 48.0, 60.0]:
				_vehicle(Rect2(50 if y < 30.0 else 61, y, 8, 11), Color("ff6a55"))
		"bus":
			_side_view(YELLOW, 1, false)
		"tram":
			_side_view(Color("d8543f"), 2, true)
		"metro":
			draw_rect(Rect2(0, 0, 118, 70), Color("3a2f28"))
			draw_circle(Vector2(59, 40), 30, Color("20262a"))
			draw_rect(Rect2(38, 24, 42, 36), Color("c9d3d8"))
			draw_rect(Rect2(43, 29, 32, 14), Color("26343c"))
			draw_circle(Vector2(45, 52), 3, YELLOW)
			draw_circle(Vector2(73, 52), 3, YELLOW)
		"train":
			_side_view(Color("2f6f9f"), 3, true)
		"highspeed":
			_side_view(Color("e8ecf2"), 3, true)
			draw_rect(Rect2(8, 40, 102, 4), Color("c0392b"))
		"skytrain":
			draw_rect(Rect2(0, 0, 118, 70), SKY)
			for b: Rect2 in [Rect2(8, 34, 16, 36), Rect2(28, 24, 14, 46), Rect2(76, 28, 18, 42), Rect2(98, 38, 14, 32)]:
				draw_rect(b, Color("8fb3c4"))
			draw_rect(Rect2(0, 62, 118, 8), ASPHALT)
			for x: float in [22.0, 88.0]:
				draw_rect(Rect2(x, 44, 6, 22), Color("aeb8be"))
			draw_rect(Rect2(0, 38, 118, 7), Color("e4e9ec"))
			for i: int in range(3):
				draw_rect(Rect2(14 + i * 30, 20, 29, 20), Color.WHITE)
				draw_rect(Rect2(17 + i * 30, 24, 23, 8), Color("26343c"))
				draw_rect(Rect2(14 + i * 30, 34, 29, 3), Color("35d0e0"))
		"monorail":
			draw_rect(Rect2(0, 0, 118, 70), SKY)
			draw_rect(Rect2(0, 62, 118, 8), ASPHALT)
			for x: float in [28.0, 84.0]:
				draw_rect(Rect2(x, 42, 6, 24), Color("aeb8be"))
			draw_rect(Rect2(0, 38, 118, 6), Color("cfcac0"))
			draw_rect(Rect2(30, 22, 60, 16), Color("e0587a"))
			for x: int in range(5):
				draw_rect(Rect2(34 + x * 11, 26, 8, 6), Color("26343c"))
		"ferry":
			draw_rect(Rect2(0, 0, 118, 70), SKY)
			draw_rect(Rect2(0, 46, 118, 24), Color("3e7fa6"))
			draw_colored_polygon(PackedVector2Array([Vector2(18, 38), Vector2(102, 38), Vector2(90, 54), Vector2(28, 54)]), Color("f2f5f4"))
			draw_rect(Rect2(34, 26, 46, 12), Color("f2f5f4"))
			for x: int in range(4):
				draw_rect(Rect2(38 + x * 11, 29, 7, 5), Color("26343c"))
			draw_rect(Rect2(60, 14, 9, 12), SIGN_RED)
		"lines":
			draw_rect(Rect2(0, 0, 118, 70), Color("f2f5f4"))
			_stops([10, 56, 40, 56, 62, 34, 108, 34], Color("d8543f"))
			_stops([10, 16, 46, 16, 72, 42, 72, 62], SIGN_BLUE)
		"power_line":
			draw_rect(Rect2(0, 0, 118, 44), SKY)
			for x: float in [30.0, 88.0]:
				draw_line(Vector2(x - 7, 64), Vector2(x, 12), Color("5d666c"), 2)
				draw_line(Vector2(x + 7, 64), Vector2(x, 12), Color("5d666c"), 2)
				draw_line(Vector2(x - 13, 20), Vector2(x + 13, 20), Color("5d666c"), 2.5)
			for off: float in [-12.0, 12.0]:
				draw_polyline(PackedVector2Array([Vector2(0, 26), Vector2(30 + off, 21), Vector2(59 + off, 28), Vector2(88 + off, 21), Vector2(118, 26)]), Color("2b3338"), 1.2, true)
		"water_pipe":
			draw_rect(Rect2(0, 16, 118, 54), Color("8a6a4c"))
			draw_rect(Rect2(0, 34, 118, 18), Color("4f9fd0"))
			draw_rect(Rect2(0, 37, 118, 4), Color("9fd2ee"))
			for x: float in [26.0, 84.0]:
				draw_rect(Rect2(x, 31, 8, 24), Color("3a7ea8"))


## A straight road across the card. `marks`: 0 none, 1 dashed middle, 2 a green middle with dashed lanes.
## Draw the changed strip in context, at the same scale across each set.
func _road_option() -> void:
	var median: bool = picture_id.begins_with("median_")
	var kind: String = picture_id.trim_prefix("median_" if median else "walk_")
	draw_rect(Rect2(0, 4, 118, 62), ASPHALT)
	_dashes(Vector2(0, 35), Vector2(118, 35))
	if kind in ["open", "remove"]:
		_arrow([42, 20, 76, 20], Vector2.RIGHT)
		_arrow([76, 50, 42, 50], Vector2.LEFT)
		return
	var rows: Array[float] = [13.0]
	if median:
		rows[0] = 35.0
	if kind == "both":
		rows.append(57.0)
	if kind.begins_with("side_") and int(kind.trim_prefix("side_")) >= 2:
		rows[0] = 57.0
	for y: float in rows:
		var paving: Color = PAVEMENT
		if kind in ["park", "trees"] and median:
			paving = GRASS
		elif kind == "cycle":
			paving = Color("33857a")
		draw_rect(Rect2(0, y - 8, 118, 16), paving)
		for x: float in [18.0, 45.0, 73.0, 100.0]:
			match kind:
				"trees":
					draw_circle(Vector2(x, y + 1), 6.7, Color("354d37"))
					draw_circle(Vector2(x, y - 1), 5.3, Color("7a9469"))
				"parking":
					draw_rect(Rect2(x - 11, y - 7, 22, 14), ASPHALT)
					draw_rect(Rect2(x - 11, y - 7, 22, 14), LINE, false, 1.2)
					_vehicle(Rect2(x - 7, y - 4, 14, 8), Color("83aab9"))
				"park":
					draw_line(Vector2(x - 10, y + 4), Vector2(x + 10, y - 4), PAVEMENT, 3.0, true)
				"cycle":
					draw_arc(Vector2(x - 5, y + 1), 3.5, 0, TAU, 12, LINE, 1.2, true)
					draw_arc(Vector2(x + 5, y + 1), 3.5, 0, TAU, 12, LINE, 1.2, true)
					draw_polyline(PackedVector2Array([Vector2(x - 5, y + 1), Vector2(x - 1, y - 4), Vector2(x + 5, y + 1)]), LINE, 1.2, true)
				"benches":
					draw_rect(Rect2(x - 7, y - 4, 14, 8), Color("614632"))
					draw_line(Vector2(x - 7, y), Vector2(x + 7, y), Color("ac8761"), 1.3)
				"statue":
					draw_rect(Rect2(x - 6, y - 6, 12, 12), Color("858783"))
					draw_circle(Vector2(x, y - 1), 3.6, LINE)
				"fountain":
					draw_circle(Vector2(x, y), 7, Color("626e72"))
					draw_circle(Vector2(x, y), 5, Color("63a9be"))
					draw_circle(Vector2(x, y), 2, LINE)
				_:
					draw_line(Vector2(x, y - 8), Vector2(x, y + 8), Color("889394"), 1.3)



func _road(wide: float, marks: int) -> void:
	var top: float = 35.0 - wide * 0.5
	draw_rect(Rect2(0, top - 5, 118, wide + 10), PAVEMENT)
	draw_rect(Rect2(0, top, 118, wide), ASPHALT)
	if marks == 1:
		_dashes(Vector2(0, 35), Vector2(118, 35))
	elif marks == 2:
		draw_rect(Rect2(0, 31, 118, 8), GRASS)
		_dashes(Vector2(0, top + 9), Vector2(118, top + 9))
		_dashes(Vector2(0, top + wide - 9), Vector2(118, top + wide - 9))


func _way(coords: Array, wide: float) -> void:
	var pts: PackedVector2Array = _points(coords)
	draw_polyline(pts, LINE, wide + 2.4, true)
	draw_polyline(pts, ASPHALT, wide, true)


func _points(coords: Array) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(0, coords.size(), 2):
		pts.append(Vector2(float(coords[i]), float(coords[i + 1])))
	return pts


func _dashes(from: Vector2, to: Vector2) -> void:
	draw_dashed_line(from, to, LINE, 1.6, 8.0)


func _junction() -> void:
	draw_rect(Rect2(0, 21, 118, 28), ASPHALT)
	draw_rect(Rect2(45, 0, 28, 70), ASPHALT)


func _arrow(coords: Array, dir: Vector2) -> void:
	var pts: PackedVector2Array = _points(coords)
	draw_polyline(pts, Color.WHITE, 4)
	var tip: Vector2 = pts[pts.size() - 1]
	var side: Vector2 = Vector2(-dir.y, dir.x) * 7.0
	draw_colored_polygon(PackedVector2Array([tip + side, tip + dir * 10.0, tip - side]), Color.WHITE)


func _octagon(radius: float, color: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(8):
		pts.append(Vector2(59, 35) + Vector2.from_angle(PI / 8.0 + float(i) * PI / 4.0) * radius)
	draw_colored_polygon(pts, color)


func _words(text: String, font_size: int) -> void:
	draw_string(UiTheme.FONT_BOLD, Vector2(0, 35.0 + float(font_size) * 0.36), text, HORIZONTAL_ALIGNMENT_CENTER, 118, font_size, Color.WHITE)


func _sign_ring() -> void:
	_road(30, 1)
	draw_circle(Vector2(59, 35), 29, SIGN_RED)
	draw_circle(Vector2(59, 35), 24, Color.WHITE)


func _vehicle(area: Rect2, color: Color) -> void:
	draw_rect(area, color)
	draw_rect(area.grow(-2.0), color.lightened(0.25))


## A bus, tram or train seen from the side, with `cars` parts.
func _side_view(color: Color, cars: int, rails: bool) -> void:
	draw_rect(Rect2(0, 0, 118, 48), SKY)
	draw_rect(Rect2(0, 56, 118, 14), PAVEMENT if rails else ASPHALT)
	if rails:
		draw_line(Vector2(0, 58), Vector2(118, 58), Color("5d666c"), 2)
	var wide: float = 66.0 if cars == 1 else 104.0 / float(cars) - 2.0
	var left: float = 26.0 if cars == 1 else 7.0
	for i: int in range(cars):
		var x: float = left + float(i) * (wide + 2.0)
		draw_rect(Rect2(x, 24, wide, 28), color)
		draw_rect(Rect2(x, 42, wide, 3), Color.WHITE)
		var n: int = maxi(2, int(wide / 14.0))
		for w: int in range(n):
			draw_rect(Rect2(x + 4.0 + float(w) * (wide - 4.0) / float(n), 28, (wide - 4.0) / float(n) - 4.0, 10), Color("26343c"))
		for wx: float in [x + wide * 0.22, x + wide * 0.78]:
			draw_circle(Vector2(wx, 53), 4.5, Color("22282c"))


func _stops(coords: Array, color: Color) -> void:
	var pts: PackedVector2Array = _points(coords)
	draw_polyline(pts, color, 5, true)
	for p: Vector2 in pts:
		draw_circle(p, 5, color)
		draw_circle(p, 2.6, Color.WHITE)
