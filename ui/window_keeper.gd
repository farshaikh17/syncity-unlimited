class_name WindowKeeper
extends Node
## Keeps one window open at a time, so windows never pile up on each other, and lets Esc close the open one.

## The open window changed; null when the last one closed.
signal changed(window: Control)

var _windows: Array[Control] = []
var _closers: Dictionary = {} # window -> Callable that closes it properly


## Adds a window once; safe to call again when another city is opened.
func watch(window: Control, closer: Callable) -> void:
	if window == null or _closers.has(window):
		return
	_windows.append(window)
	_closers[window] = closer
	window.visibility_changed.connect(_on_visibility.bind(window))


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
