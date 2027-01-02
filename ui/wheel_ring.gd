class_name WheelRing
extends Control
## The round menu itself: slices around an empty middle. It draws and reports clicks; WheelMenu fills it.

signal slice_hovered(index: int)
signal slice_pressed(index: int)
signal back_pressed()

const INNER: float = 0.40 # of the radius

var count: int = 0
var lit: int = -1
var current: int = -1 # the tool already in hand
var glow: int = -1 # the guide wants this one opened


func slice_angle(index: int) -> float:
	return -PI / 2.0 + TAU * float(index) / float(maxi(1, count))


## Where a slice's picture and words belong, from the middle of the ring.
func slice_centre(index: int) -> Vector2:
	return Vector2.from_angle(slice_angle(index)) * size.x * 0.5 * (1.0 + INNER) * 0.5


func slice_at(at: Vector2) -> int:
	var from: Vector2 = at - size * 0.5
	var r: float = from.length() / (size.x * 0.5)
	if count == 0 or r > 1.0 or r < INNER:
		return -1
	var step: float = TAU / float(count)
	return int(floor(fposmod(from.angle() + PI / 2.0 + step / 2.0, TAU) / step)) % count


func _has_point(at: Vector2) -> bool:
	return (at - size * 0.5).length() <= size.x * 0.5


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var over: int = slice_at((event as InputEventMouseMotion).position)
		if over != lit:
			lit = over
			queue_redraw()
			slice_hovered.emit(over)
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click == null or not click.pressed:
		return
	if click.button_index == MOUSE_BUTTON_LEFT:
		var at: int = slice_at(click.position)
		if at >= 0:
			slice_pressed.emit(at)
		elif (click.position - size * 0.5).length() < size.x * 0.5 * INNER:
			back_pressed.emit()
	elif click.button_index == MOUSE_BUTTON_RIGHT:
		back_pressed.emit()
	accept_event()


## See-through dark slices with the map showing between them; the chosen one is filled and stands out.
func _draw() -> void:
	if count <= 0:
		return
	var mid: Vector2 = size * 0.5
	var outer: float = size.x * 0.5
	var inner: float = outer * INNER
	var step: float = TAU / float(count)
	var gap: float = 0.018 if count > 1 else 0.0
	var chosen: int = lit if lit >= 0 else current
	for i: int in count:
		var a0: float = slice_angle(i) - step / 2.0 + gap
		var a1: float = slice_angle(i) + step / 2.0 - gap
		var far: float = outer + (6.0 if i == chosen else 0.0)
		var points: PackedVector2Array = PackedVector2Array()
		var parts: int = maxi(6, int(48.0 / float(count)))
		for p: int in parts + 1:
			points.append(mid + Vector2.from_angle(lerpf(a0, a1, float(p) / parts)) * far)
		for p: int in parts + 1:
			points.append(mid + Vector2.from_angle(lerpf(a1, a0, float(p) / parts)) * inner)
		var fill: Color = WheelStyle.accent() if i == chosen else WheelStyle.ground(0.9)
		draw_colored_polygon(points, fill)
		points.append(points[0])
		draw_polyline(points, Color(fill, fill.a * 0.6), 1.0, true)
		if i == glow and i != chosen:
			draw_arc(mid, outer - 3.0, a0, a1, 24, WheelStyle.accent(), 5.0, true)
	draw_circle(mid, inner - 6.0, WheelStyle.ground(0.9), true, -1.0, true)
