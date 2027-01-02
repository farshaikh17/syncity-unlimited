class_name ToolIcon
extends Control
## Our own line icons, drawn in code: one thickness, round ends, no fills. Shapes are laid out on a 24x24 grid and scaled to the control.

const STROKE: float = 1.8

var icon_id: String = ""
var tint: Color = UiTheme.TEXT
var menu_texture: Texture2D
## Takes the current text colour whenever it is drawn, so it stays visible after a dark/light switch.
var follows_text: bool = false


static func create(p_id: String, p_size: float, p_tint: Color = UiTheme.TEXT) -> ToolIcon:
	var icon: ToolIcon = ToolIcon.new()
	icon.icon_id = p_id
	icon.tint = p_tint
	icon.custom_minimum_size = Vector2(p_size, p_size)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return icon


## Only build-menu rail icons use the approved art. Other HUD controls
## (close, map, speed, and so on) keep their original symbols.
static func create_menu(p_id: String, p_size: float, p_tint: Color = UiTheme.TEXT) -> ToolIcon:
	var icon: ToolIcon = create(p_id, p_size, p_tint)
	icon.menu_texture = MenuArt.texture(MenuArt.rail_path(p_id))
	return icon


func set_tint(color: Color) -> void:
	tint = color
	queue_redraw()


func _draw() -> void:
	if menu_texture != null:
		var scaled: Vector2 = menu_texture.get_size() * minf(size.x / menu_texture.get_width(), size.y / menu_texture.get_height())
		draw_texture_rect(menu_texture, Rect2((size - scaled) * 0.5, scaled), false)
		return
	if follows_text:
		tint = UiTheme.TEXT
	var icon_tex: Texture2D = IconSet.get_texture(icon_id, minf(size.x, size.y))
	if icon_tex != null:
		var scaled: Vector2 = icon_tex.get_size() * minf(size.x / icon_tex.get_width(), size.y / icon_tex.get_height())
		draw_texture_rect(icon_tex, Rect2((size - scaled) * 0.5, scaled), false, tint)
		return
	var s: float = minf(size.x, size.y) / 24.0
	draw_set_transform((size - Vector2(24.0, 24.0) * s) * 0.5, 0.0, Vector2(s, s))
	match icon_id:
		"select":
			_line([6, 3.5, 6, 18.5, 10, 14.8, 12.6, 20.5, 15, 19.4, 12.4, 13.9, 17.6, 13.6], true)
		"roads":
			_line([8.5, 3.5, 4, 20.5])
			_line([15.5, 3.5, 20, 20.5])
			_line([12, 4, 12, 6.5])
			_line([12, 10.5, 12, 13.5])
			_line([12, 17.5, 12, 20.5])
		"traffic":
			_line([8, 2.5, 16, 2.5, 16, 21.5, 8, 21.5], true)
			for lamp: int in range(3):
				_dot(12, 6.5 + float(lamp) * 5.5, 1.7)
		"homes":
			_line([3, 11.5, 12, 3.8, 21, 11.5])
			_line([5.5, 9.8, 5.5, 20.5, 18.5, 20.5, 18.5, 9.8])
			_line([10, 20.2, 10, 14.5, 14, 14.5, 14, 20.2])
		"shops":
			_line([4.5, 3.5, 19.5, 3.5, 21.5, 9.5, 2.5, 9.5], true)
			_line([4.5, 9.8, 4.5, 20.5, 19.5, 20.5, 19.5, 9.8])
			_line([13.5, 20.2, 13.5, 13.5, 16.5, 13.5, 16.5, 20.2])
			_line([7, 13.5, 10.5, 13.5])
		"industry":
			_line([3, 20.5, 3, 10.5, 8.5, 14, 8.5, 10.5, 14, 14, 14.8, 3.5, 18.6, 3.5, 20.5, 20.5], true)
			_line([7, 17.3, 9, 17.3])
			_line([13, 17.3, 15, 17.3])
		"power":
			_line([13.5, 2.8, 5, 13.5, 11.2, 13.5, 10, 21.2, 19, 10.3, 12.6, 10.3], true)
		"water":
			var drop: Array = [12, 2.8]
			for i: int in range(17):
				var a: float = deg_to_rad(-28.0 + float(i) * 236.0 / 16.0)
				drop.append_array([12.0 + cos(a) * 6.6, 14.6 + sin(a) * 6.6])
			_line(drop, true)
			_curve(12, 14.6, 3.4, 95, 165)
		"services":
			_ring(12, 12, 9)
			_line([12, 7.8, 12, 16.2])
			_line([7.8, 12, 16.2, 12])
		"schools":
			_line([12, 4.5, 22, 9.3, 12, 14.1, 2, 9.3], true)
			_line([6.3, 11.8, 6.3, 17, 9, 19, 12, 19.6, 15, 19, 17.7, 17, 17.7, 11.8])
			_line([22, 9.6, 22, 15.5])
		"parks":
			_line([12, 21.2, 12, 11])
			_line([12, 15.5, 15, 12.8])
			_ring(12, 9.4, 6.6)
		"rewards":
			var star: Array = []
			for i: int in range(10):
				var a: float = -PI * 0.5 + float(i) * PI / 5.0
				var reach: float = 9.8 if i % 2 == 0 else 4.4
				star.append_array([12.0 + cos(a) * reach, 12.8 + sin(a) * reach])
			_line(star, true)
		"special":
			_line([7, 4, 17, 4, 21.5, 9.3, 12, 20.8, 2.5, 9.3], true)
			_line([2.8, 9.3, 21.2, 9.3])
			_line([8.5, 9.5, 12, 20.2, 15.5, 9.5])
		"future":
			_line([12, 2.5, 12, 6])
			_line([9.5, 20.5, 10.3, 6.5, 13.7, 6.5, 14.5, 20.5])
			_line([5.5, 10.2, 18.5, 10.2])
			_line([7.5, 14.6, 16.5, 14.6])
			_line([4, 20.5, 20, 20.5])
		"bulldoze":
			_line([7, 11, 7, 5, 12.5, 5, 14.5, 11])
			_line([3, 11, 16.5, 11, 16.5, 15, 3, 15], true)
			_line([19, 8.5, 20, 16, 22, 19.5, 18.2, 19.5])
			_line([16.8, 13, 19.4, 13])
			_line([5, 19.5, 14.5, 19.5])
		"pause":
			_line([8.5, 5, 8.5, 19], false, 3.0)
			_line([15.5, 5, 15.5, 19], false, 3.0)
		"play1", "play2", "play3":
			var count: int = int(icon_id.right(1))
			var wide: float = [10.0, 7.6, 5.8][count - 1]
			var gap: float = [0.0, 1.0, 0.8][count - 1]
			var total: float = wide * float(count) + gap * float(count - 1)
			var left: float = 12.0 - total * 0.5 + (0.8 if count == 1 else 0.0)
			for i: int in range(count):
				var x: float = left + float(i) * (wide + gap)
				_line([x, 12.0 - wide * 0.68, x + wide * 0.92, 12, x, 12.0 + wide * 0.68], true)
		"graphs":
			_line([3.5, 3.5, 3.5, 20.5, 20.5, 20.5])
			_line([7, 15.5, 11, 10.5, 14.5, 13, 20, 6])
		"hall":
			_line([12, 3, 21, 8.3, 3, 8.3], true)
			for x: float in [5.5, 12.0, 18.5]:
				_line([x, 11.3, x, 17])
			_line([3, 20.5, 21, 20.5])
		"world":
			_ring(12, 12, 9)
			_line([3.2, 12, 20.8, 12])
			var side: Array = []
			for i: int in range(25):
				var a: float = TAU * float(i) / 24.0
				side.append_array([12.0 + cos(a) * 4.0, 12.0 + sin(a) * 9.0])
			_line(side)
		"settings":
			# Three sliders, the conventional settings symbol.
			_line([4, 6, 20, 6])
			_line([4, 12, 20, 12])
			_line([4, 18, 20, 18])
			_dot(9, 6, 2.2)
			_dot(15, 12, 2.2)
			_dot(10, 18, 2.2)
		"menu":
			for y: float in [6.0, 12.0, 18.0]:
				_line([4, y, 20, y])
		"undo", "redo":
			var turn: float = 1.0 if icon_id == "undo" else -1.0
			_stroke(_mirrored([4.5, 9, 14, 9, 17.2, 10.2, 19, 13.4, 17.6, 17, 14.2, 18.6, 8, 18.6], turn), STROKE)
			_stroke(_mirrored([8.8, 4.6, 4.4, 9, 8.8, 13.4], turn), STROKE)
		"cheats":
			_line([4, 20, 13.5, 10.5])
			for spark: Vector3 in [Vector3(17, 7, 3.6), Vector3(8, 5.5, 2.0), Vector3(19, 15.5, 2.0)]:
				_line([spark.x, spark.y - spark.z, spark.x, spark.y + spark.z], false, 1.5)
				_line([spark.x - spark.z, spark.y, spark.x + spark.z, spark.y], false, 1.5)
		"close":
			_line([6, 6, 18, 18])
			_line([18, 6, 6, 18])
		"back":
			_line([14.5, 5, 7.5, 12, 14.5, 19])
		"more_next":
			_line([9.5, 5, 16.5, 12, 9.5, 19])
		"views":
			_line([12, 3.5, 21, 8.2, 12, 12.9, 3, 8.2], true)
			_line([3, 12.4, 12, 17.1, 21, 12.4])
			_line([3, 16.4, 12, 21.1, 21, 16.4])
		"lock":
			_line([5.5, 11, 18.5, 11, 18.5, 20.5, 5.5, 20.5], true)
			_line([8, 10.8, 8, 7.5])
			_line([16, 10.8, 16, 7.5])
			_curve(12, 7.5, 4, 180, 360)
			_dot(12, 15.7, 1.4)
		"transit":
			_line([5, 3.5, 19, 3.5, 19, 17, 5, 17], true)
			_line([5.2, 11.3, 18.8, 11.3])
			_dot(8.3, 14.2, 1.1)
			_dot(15.7, 14.2, 1.1)
			_line([7.5, 17.4, 7.5, 20.3])
			_line([16.5, 17.4, 16.5, 20.3])
		"people":
			_ring(12, 7.5, 4)
			_line([4.5, 20.5, 4.5, 18, 7, 15.2, 9.5, 14.5, 14.5, 14.5, 17, 15.2, 19.5, 18, 19.5, 20.5])
		"money":
			_ring(12, 12, 9)
			_line([15, 8.8, 13, 7.6, 10.5, 7.8, 9.2, 9.4, 10, 11.2, 14, 12.8, 14.9, 14.5, 13.6, 16.2, 11, 16.4, 9, 15.2], false, 1.6)
			_line([12, 5.9, 12, 18.1], false, 1.6)
		"shield":
			_line([12, 2.8, 20, 5.6, 19.4, 13, 16.6, 17.8, 12, 21.2, 7.4, 17.8, 4.6, 13, 4, 5.6], true)
			_line([8.5, 11.8, 11, 14.3, 15.6, 9.2])
		"planning":
			_line([3.5, 3.5, 20.5, 3.5, 20.5, 20.5, 3.5, 20.5], true)
			_line([3.8, 10, 11, 10, 11, 20.2])
			_line([11, 14.5, 20.2, 14.5])
			_line([14.5, 3.8, 14.5, 14.2])
		"sun":
			_ring(12, 12, 4)
			for ray: Array in [[12, 2, 12, 5], [12, 19, 12, 22], [2, 12, 5, 12], [19, 12, 22, 12], [5, 5, 7, 7], [17, 17, 19, 19], [19, 5, 17, 7], [7, 17, 5, 19]] as Array[Array]:
				_line(ray)
		"bulb":
			_line([9, 18, 15, 18])
			_line([10, 21, 14, 21])
			_curve(12, 9.5, 6.2, -205, 25)
			_line([6.4, 12.1, 8.8, 15.2, 15.2, 15.2, 17.6, 12.1])
		"zones":
			_line([4, 4, 11, 4, 11, 11, 4, 11], true)
			_line([13, 4, 20, 4, 20, 11, 13, 11], true)
			_line([4, 13, 11, 13, 11, 20, 4, 20], true)
			_line([13, 13, 20, 13, 20, 20, 13, 20], true)


## A line with round ends and corners. The points lie on the 24x24 grid.
func _line(coords: Array, closed: bool = false, width: float = STROKE) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(0, coords.size(), 2):
		pts.append(Vector2(float(coords[i]), float(coords[i + 1])))
	if closed:
		pts.append(pts[0])
	_stroke(pts, width)


func _stroke(pts: PackedVector2Array, width: float) -> void:
	draw_polyline(pts, tint, width, true)
	if tint.a >= 1.0:
		for p: Vector2 in pts:
			draw_circle(p, width * 0.5, tint, true, -1.0, true)


func _dot(x: float, y: float, radius: float) -> void:
	draw_circle(Vector2(x, y), radius, tint, true, -1.0, true)


func _ring(x: float, y: float, radius: float) -> void:
	draw_arc(Vector2(x, y), radius, 0.0, TAU, 40, tint, STROKE, true)


## A piece of a circle, from one angle to another in degrees.
func _curve(x: float, y: float, radius: float, from: float, to: float) -> void:
	draw_arc(Vector2(x, y), radius, deg_to_rad(from), deg_to_rad(to), 20, tint, STROKE, true)


## Points of an arrow that turns left, or its mirror image.
func _mirrored(coords: Array, side: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(0, coords.size(), 2):
		pts.append(Vector2(12.0 + (float(coords[i]) - 12.0) * side, float(coords[i + 1])))
	return pts


func _fill(coords: Array) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(0, coords.size(), 2):
		pts.append(Vector2(float(coords[i]), float(coords[i + 1])))
	draw_colored_polygon(pts, tint)
	pts.append(pts[0])
	draw_polyline(pts, tint, 0.8, true)
