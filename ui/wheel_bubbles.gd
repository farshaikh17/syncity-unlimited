class_name WheelBubbles
extends Control
## The group bubbles that pop out round the Build button: half along one edge, half up or down the
## other, always towards the side of the screen with more room.

signal chosen(choice: Dictionary)

const SIZE: float = 58.0
const FIRST: float = 70.0 # from the middle of Build to the middle of the first bubble
const STEP: float = 66.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Where bubble `index` of `total` goes, for a Build button centred at `hub`.
static func spot(index: int, total: int, hub: Vector2, area: Vector2) -> Vector2:
	var across: int = ceili(float(total) / 2.0)
	var x_way: float = -1.0 if hub.x > area.x * 0.5 else 1.0
	var y_way: float = -1.0 if hub.y > area.y * 0.5 else 1.0
	if index < across:
		return hub + Vector2(x_way * (FIRST + STEP * index), 0.0)
	return hub + Vector2(0.0, y_way * (FIRST + STEP * (index - across)))


func lay(choices: Array, hub: Vector2, area: Vector2, current: String, glowing: String) -> void:
	clear()
	for i: int in choices.size():
		var choice: Dictionary = choices[i] as Dictionary
		var id: String = "remove" if choice.has("remove") else str(choice["group"])
		var on: bool = id == current
		var b: Button = Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.set_meta("label", str(choice["name"]))
		b.set_meta("choice", id)
		var fill: Color = WheelStyle.accent() if on else WheelStyle.ground(0.94)
		WheelStyle.round_button(b, SIZE, fill, Color.WHITE if on else WheelStyle.wash(0.2))
		WheelStyle.round_face(b, str(choice["icon"]), str(choice["name"]), WheelStyle.on_accent() if on else WheelStyle.ink(), 22.0, 11 if str(choice["name"]).length() < 9 else 10)
		if id == glowing and not on:
			b.modulate = Color(1.0, 0.78, 0.35)
		b.size = Vector2(SIZE, SIZE)
		b.position = spot(i, choices.size(), hub, area) - b.size * 0.5
		b.pressed.connect(func() -> void: chosen.emit(choice))
		add_child(b)
		if not UiTheme.reduce_motion and is_inside_tree() and not visible:
			b.pivot_offset = b.size * 0.5
			b.scale = Vector2.ONE * 0.4
			b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.12).set_delay(0.012 * i)
	visible = true


func clear() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()


## The two strips the bubbles take up, so the wheel can keep off them.
static func strips(total: int, hub: Vector2, area: Vector2) -> Array[Rect2]:
	var across: int = ceili(float(total) / 2.0)
	var half: Vector2 = Vector2(SIZE, SIZE) * 0.5
	var row: Rect2 = Rect2(hub - half, Vector2(SIZE, SIZE)).expand(spot(across - 1, total, hub, area) - half).expand(spot(across - 1, total, hub, area) + half)
	var column: Rect2 = Rect2(hub - half, Vector2(SIZE, SIZE)).expand(spot(total - 1, total, hub, area) - half).expand(spot(total - 1, total, hub, area) + half)
	return [row, column]
