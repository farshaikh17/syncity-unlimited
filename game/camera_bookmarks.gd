class_name CameraBookmarks
extends Node
## Four saved camera places. Ctrl+F6 to Ctrl+F9 save the view, F6 to F9 glide back to it.
## They are kept per city seed in user://camera_bookmarks.json.

signal message(text: String)

const KEYS: Array[Key] = [KEY_F6, KEY_F7, KEY_F8, KEY_F9]
const FILE: String = "user://camera_bookmarks.json"

var slots: Dictionary = {}
var _rig: CameraRig
var _seed: int = 0


func setup(rig: CameraRig, city_seed: int) -> void:
	_rig = rig
	_seed = city_seed
	slots = _load()


func save_slot(i: int) -> void:
	if _rig == null or i < 0 or i >= KEYS.size():
		return
	slots[str(i)] = _rig.get_view()
	_store()
	message.emit("Saved camera place %d. Press F%d to come back." % [i + 1, i + 6])


func go_to_slot(i: int) -> void:
	if _rig == null or i < 0 or i >= KEYS.size():
		return
	if not slots.has(str(i)):
		message.emit("Nothing saved in place %d yet. Press Ctrl+F%d to save the view." % [i + 1, i + 6])
		return
	_rig.set_view(slots[str(i)] as Dictionary)


func _unhandled_key_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k == null or not k.pressed or k.echo or _rig == null or not _rig.input_enabled:
		return
	var i: int = KEYS.find(k.keycode)
	if i < 0:
		return
	if k.ctrl_pressed or k.meta_pressed:
		save_slot(i)
	else:
		go_to_slot(i)
	get_viewport().set_input_as_handled()


func _load() -> Dictionary:
	if not FileAccess.file_exists(FILE):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	if data is Dictionary and (data as Dictionary).get(str(_seed)) is Dictionary:
		return (data as Dictionary)[str(_seed)] as Dictionary
	return {}


func _store() -> void:
	var all: Dictionary = {}
	if FileAccess.file_exists(FILE):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if data is Dictionary:
			all = data as Dictionary
	all[str(_seed)] = slots
	var f: FileAccess = FileAccess.open(FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(all))
