class_name ToolIcon
extends Control
## Small line icons drawn in code for the build menu. Shapes are laid out on a 24x24 grid and scaled to the control.

var icon_id: String = ""
var tint: Color = UiTheme.TEXT


static func create(p_id: String, p_size: float, p_tint: Color = UiTheme.TEXT) -> ToolIcon:
	var icon: ToolIcon = ToolIcon.new()
	icon.icon_id = p_id
	icon.tint = p_tint
	icon.custom_minimum_size = Vector2(p_size, p_size)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return icon


func set_tint(color: Color) -> void:
	tint = color
	queue_redraw()


func _draw() -> void:
	var s: float = minf(size.x, size.y) / 24.0
	draw_set_transform((size - Vector2(24.0, 24.0) * s) * 0.5, 0.0, Vector2(s, s))
	match icon_id:
		"select":
			_fill([6, 3, 6, 19, 10, 15, 13, 21, 16, 20, 13, 14, 18, 14])
		"roads":
			_fill([9, 3, 15, 3, 21, 21, 3, 21])
			for y: float in [5.0, 10.0, 16.0]:
				draw_line(Vector2(12, y), Vector2(12, y + 2.5), _gap_color(), 1.6)
		"traffic":
			_fill([7, 2, 17, 2, 17, 22, 7, 22])
			for lamp: int in range(3):
				draw_circle(Vector2(12, 6.0 + float(lamp) * 6.0), 2.2, _gap_color())
		"homes":
			_fill([12, 3, 22, 12, 19, 12, 19, 21, 5, 21, 5, 12, 2, 12])
			draw_rect(Rect2(10, 14, 4, 7), _gap_color())
		"shops":
			_fill([3, 4, 21, 4, 22, 10, 2, 10])
			_fill([4, 11, 20, 11, 20, 21, 4, 21])
			draw_rect(Rect2(6, 13, 6, 5), _gap_color())
			draw_rect(Rect2(14, 13, 4, 8), _gap_color())
		"industry":
			_fill([2, 21, 2, 11, 8, 14, 8, 11, 14, 14, 14, 5, 18, 5, 19, 21])
			draw_circle(Vector2(18, 3), 1.8, tint)
		"power":
			_fill([14, 2, 5, 13, 11, 13, 9, 22, 19, 10, 13, 10])
		"water":
			var drop: PackedVector2Array = PackedVector2Array([Vector2(12, 2)])
			for i: int in range(13):
				var a: float = deg_to_rad(-25.0 + float(i) * 230.0 / 12.0)
				drop.append(Vector2(12, 15) + Vector2(cos(a), sin(a)) * 6.8)
			draw_colored_polygon(drop, tint)
		"services":
			_fill([9, 3, 15, 3, 15, 9, 21, 9, 21, 15, 15, 15, 15, 21, 9, 21, 9, 15, 3, 15, 3, 9, 9, 9])
		"schools":
			_fill([12, 4, 23, 9, 12, 14, 1, 9])
			_fill([6, 13, 12, 16, 18, 13, 18, 18, 12, 21, 6, 18])
			draw_line(Vector2(21, 10), Vector2(21, 17), tint, 1.6)
		"parks":
			draw_circle(Vector2(12, 9), 6.5, tint)
			draw_circle(Vector2(7.5, 12), 4.5, tint)
			draw_circle(Vector2(16.5, 12), 4.5, tint)
			draw_rect(Rect2(10.8, 14, 2.4, 8), tint.darkened(0.25))
		"rewards":
			var star: PackedVector2Array = PackedVector2Array()
			for i: int in range(10):
				var a: float = -PI * 0.5 + float(i) * PI / 5.0
				star.append(Vector2(12, 12.6) + Vector2(cos(a), sin(a)) * (10.5 if i % 2 == 0 else 4.6))
			draw_colored_polygon(star, tint)
		"special":
			_fill([12, 2, 20, 9, 12, 22, 4, 9])
			draw_polyline(PackedVector2Array([Vector2(4, 9), Vector2(20, 9)]), _gap_color(), 1.4)
			draw_polyline(PackedVector2Array([Vector2(9, 9), Vector2(12, 21), Vector2(15, 9)]), _gap_color(), 1.2)
		"future":
			_fill([12, 1, 14, 20, 10, 20])
			draw_rect(Rect2(5, 9, 14, 2.4), tint)
			draw_rect(Rect2(7, 14.5, 10, 2.0), tint.darkened(0.15))
			draw_rect(Rect2(4, 20, 16, 2.0), tint.darkened(0.3))
		"bulldoze":
			_fill([8, 5, 14, 5, 15, 11, 8, 11])
			_fill([4, 11, 17, 11, 17, 15, 4, 15])
			_fill([18, 8, 20, 8, 22, 19, 18, 19])
			draw_circle(Vector2(6.5, 18), 2.4, tint)
			draw_circle(Vector2(14.5, 18), 2.4, tint)
		"pause":
			draw_rect(Rect2(6, 4, 4, 16), tint)
			draw_rect(Rect2(14, 4, 4, 16), tint)
		"play1", "play2", "play3":
			var count: int = int(icon_id.right(1))
			var wide: float = [12.0, 9.5, 7.5][count - 1]
			var left: float = 12.0 - wide * float(count) * 0.5 + (1.0 if count == 1 else 0.0)
			for i: int in range(count):
				var x: float = left + float(i) * wide
				_fill([x, 12.0 - wide * 0.72, x + wide, 12, x, 12.0 + wide * 0.72])
		"graphs":
			draw_rect(Rect2(3, 19, 18, 2), tint)
			draw_rect(Rect2(4, 12, 4, 6), tint)
			draw_rect(Rect2(10, 7, 4, 11), tint)
			draw_rect(Rect2(16, 3, 4, 15), tint)
		"hall":
			_fill([12, 2, 22, 8, 2, 8])
			for x: float in [4.0, 10.5, 17.0]:
				draw_rect(Rect2(x, 9.5, 3, 8), tint)
			draw_rect(Rect2(2, 19, 20, 3), tint)
		"world":
			draw_circle(Vector2(12, 12), 10.0, tint)
			_fill([5, 9, 9, 5, 12, 6, 13, 10, 9, 13, 8, 17, 5, 13], _gap_color())
			_fill([15, 12, 19, 11, 20, 14, 16, 19, 14, 17], _gap_color())
		"menu":
			for y: float in [5.0, 11.0, 17.0]:
				draw_rect(Rect2(3, y, 18, 3), tint)
		"undo", "redo":
			var turn: float = 1.0 if icon_id == "undo" else -1.0
			draw_polyline(_mirrored([8, 9, 14, 9, 17, 10.2, 18.4, 13, 17, 16.6, 14, 18.4, 8, 18.4], turn), tint, 2.6)
			draw_colored_polygon(_mirrored([9.5, 3.5, 9.5, 14.5, 3, 9], turn), tint)
		"cheats":
			draw_line(Vector2(4, 20), Vector2(14, 10), tint, 2.8)
			for star: Vector2 in [Vector2(17.5, 6.5), Vector2(8, 6), Vector2(19, 15)]:
				_fill([star.x, star.y - 4, star.x + 1.1, star.y - 1.1, star.x + 4, star.y, star.x + 1.1, star.y + 1.1, star.x, star.y + 4, star.x - 1.1, star.y + 1.1, star.x - 4, star.y, star.x - 1.1, star.y - 1.1])
		"close":
			draw_line(Vector2(5, 5), Vector2(19, 19), tint, 3.0)
			draw_line(Vector2(19, 5), Vector2(5, 19), tint, 3.0)
		"views":
			for i: int in range(3):
				var y: float = 6.0 + float(i) * 5.0
				_fill([12, y - 4, 22, y + 1, 12, y + 6, 2, y + 1], tint.darkened(0.35 - float(i) * 0.17))
		"lock":
			draw_rect(Rect2(5, 11, 14, 10), tint)
			draw_arc(Vector2(12, 11), 4.5, PI, TAU, 16, tint, 2.4)
		"transit":
			_fill([4, 3, 20, 3, 21, 17, 3, 17])
			draw_rect(Rect2(6, 6, 12, 5), _gap_color())
			draw_circle(Vector2(7.5, 14), 1.1, _gap_color())
			draw_circle(Vector2(16.5, 14), 1.1, _gap_color())
			draw_circle(Vector2(7.5, 19.5), 2.0, tint)
			draw_circle(Vector2(16.5, 19.5), 2.0, tint)
		"people":
			draw_circle(Vector2(12, 7), 4.2, tint)
			_fill([4, 21, 5, 15, 9, 12.5, 15, 12.5, 19, 15, 20, 21])


## Windows, doors and gaps inside a shape: the colour of what lies behind the picture.
func _gap_color() -> Color:
	return UiTheme.PICKED if tint == UiTheme.ON_PICKED else UiTheme.PANEL


## Points of an arrow that turns left, or its mirror image.
func _mirrored(coords: Array, side: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(0, coords.size(), 2):
		pts.append(Vector2(12.0 + (float(coords[i]) - 12.0) * side, float(coords[i + 1])))
	return pts


func _fill(coords: Array, color: Color = Color.TRANSPARENT) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(0, coords.size(), 2):
		pts.append(Vector2(float(coords[i]), float(coords[i + 1])))
	draw_colored_polygon(pts, tint if color == Color.TRANSPARENT else color)
