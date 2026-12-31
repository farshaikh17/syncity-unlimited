class_name WindowKeeper
extends Node
## Keeps one window open at a time, so windows never pile up on each other, and lets Esc close the open one.

## The open window changed; null when the last one closed.
signal changed(window: Control)

var _windows: Array[Control] = []
var _opposite_dock: Array[Control] = []
var _build_dock_right: bool = false
var _closers: Dictionary = {} # window -> Callable that closes it properly


## Adds a window once; safe to call again when another city is opened.
func watch(window: Control, closer: Callable, opposite_dock: bool = false) -> void:
	if window == null or _closers.has(window):
		return
	_windows.append(window)
	_closers[window] = closer
	window.visibility_changed.connect(_on_visibility.bind(window))
	if opposite_dock:
		_opposite_dock.append(window)
		_place_opposite(window)


## Reports stay on the free side when the player moves the build rail.
## Only explicitly registered side windows move; centered dialogs and anchored dropdowns do not.
func set_build_dock_right(right: bool) -> void:
	_build_dock_right = right
	for window: Control in _opposite_dock:
		if is_instance_valid(window):
			_place_opposite(window)
	changed.emit(open_window())


func _place_opposite(window: Control) -> void:
	var anchor: float = 0.0 if _build_dock_right else 1.0
	if is_equal_approx(window.anchor_left, anchor) and is_equal_approx(window.anchor_right, anchor):
		return
	var width: Vector2 = window.size
	var edge: float = window.offset_left if anchor == 1.0 else -window.offset_right
	var old_y: float = window.position.y
	window.grow_horizontal = Control.GROW_DIRECTION_END if _build_dock_right else Control.GROW_DIRECTION_BEGIN
	window.set_anchor(SIDE_LEFT, anchor, true, true)
	window.set_anchor(SIDE_RIGHT, anchor, true, true)
	# Updating one offset at a time can stretch a min-sized panel across the
	# viewport. Restore its actual size first, then place its fixed edge.
	window.size = width
	window.position = Vector2(edge if _build_dock_right else window.get_parent_area_size().x - edge - window.size.x, old_y)


func is_side_report(window: Control) -> bool:
	return window != null and _opposite_dock.has(window)


func open_window() -> Control:
	for w: Control in _windows:
		if is_instance_valid(w) and w.visible:
			return w
	return null


## Returns false when no window was open, so the caller can do something else with the key.
func close_open() -> bool:
	var w: Control = open_window()
	if w == null:
		return false
	(_closers[w] as Callable).call()
	return true


func _on_visibility(window: Control) -> void:
	if window.visible:
		for other: Control in _windows:
			if other != window and is_instance_valid(other) and other.visible:
				(_closers[other] as Callable).call()
	changed.emit(open_window())
