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
				draw_line(Vector2(12, y), Vector2(12, y + 2.5), Color(0.1, 0.14, 0.18), 1.6)
		"traffic":
			_fill([7, 2, 17, 2, 17, 22, 7, 22])
			for lamp: int in range(3):
				draw_circle(Vector2(12, 6.0 + float(lamp) * 6.0), 2.2, Color(0.1, 0.14, 0.18))
		"homes":
			_fill([12, 3, 22, 12, 19, 12, 19, 21, 5, 21, 5, 12, 2, 12])
			draw_rect(Rect2(10, 14, 4, 7), Color(0.1, 0.14, 0.18))
		"shops":
			_fill([3, 4, 21, 4, 22, 10, 2, 10])
			_fill([4, 11, 20, 11, 20, 21, 4, 21])
			draw_rect(Rect2(6, 13, 6, 5), Color(0.1, 0.14, 0.18))
			draw_rect(Rect2(14, 13, 4, 8), Color(0.1, 0.14, 0.18))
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
			draw_polyline(PackedVector2Array([Vector2(4, 9), Vector2(20, 9)]), Color(0.1, 0.14, 0.18), 1.4)
			draw_polyline(PackedVector2Array([Vector2(9, 9), Vector2(12, 21), Vector2(15, 9)]), Color(0.1, 0.14, 0.18), 1.2)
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
		"views":
			for i: int in range(3):
				var y: float = 6.0 + float(i) * 5.0
				_fill([12, y - 4, 22, y + 1, 12, y + 6, 2, y + 1], tint.darkened(0.35 - float(i) * 0.17))
		"lock":
			draw_rect(Rect2(5, 11, 14, 10), tint)
			draw_arc(Vector2(12, 11), 4.5, PI, TAU, 16, tint, 2.4)
		"transit":
			_fill([4, 3, 20, 3, 21, 17, 3, 17])
			draw_rect(Rect2(6, 6, 12, 5), Color(0.1, 0.14, 0.18))
			draw_circle(Vector2(7.5, 14), 1.1, Color(0.1, 0.14, 0.18))
			draw_circle(Vector2(16.5, 14), 1.1, Color(0.1, 0.14, 0.18))
			draw_circle(Vector2(7.5, 19.5), 2.0, tint)
			draw_circle(Vector2(16.5, 19.5), 2.0, tint)
		"people":
			draw_circle(Vector2(12, 7), 4.2, tint)
			_fill([4, 21, 5, 15, 9, 12.5, 15, 12.5, 19, 15, 20, 21])


func _fill(coords: Array, color: Color = Color.TRANSPARENT) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(0, coords.size(), 2):
		pts.append(Vector2(float(coords[i]), float(coords[i + 1])))
	draw_colored_polygon(pts, tint if color == Color.TRANSPARENT else color)
