class_name MusicPage
extends VBoxContainer
## The list where the player chooses what music plays. Every choice counts at once.

signal changed

var _settings: GameSettings
var _player: MusicPlayer
var _now: Label
var _list: VBoxContainer
var _skip: Button
var _music_toggle: CheckBox


## The player can be missing, as when the game runs without sound. The choices still work then.
func setup(settings: GameSettings, player: MusicPlayer) -> void:
	_settings = settings
	_player = player
	add_theme_constant_override("separation", UiTheme.SPACE_8)
	_music_toggle = CheckBox.new()
	_music_toggle.text = "Play music"
	_music_toggle.button_pressed = settings.music_on
	_music_toggle.toggled.connect(func(value: bool) -> void:
		_settings.music_on = value
		_commit())
	add_child(_music_toggle)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTheme.SPACE_8)
	add_child(row)
	_now = UiTheme.label("", UiTheme.FONT_BODY, UiTheme.MUTED)
	_now.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_now.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(_now)
	_skip = UiTheme.button("Next track", func() -> void:
		if _player != null:
			_player.skip())
	row.add_child(_skip)
	add_child(UiTheme.label("What should play?", UiTheme.FONT_BODY, UiTheme.MUTED))
	var choice: OptionButton = OptionButton.new()
	choice.add_item("Everything")
	choice.set_item_metadata(0, MusicLibrary.ALL)
	for mood: Dictionary in MusicLibrary.MOODS:
		choice.add_item("Only: " + str(mood["name"]))
		choice.set_item_metadata(choice.item_count - 1, mood["id"])
		if str(mood["id"]) == settings.music_choice:
			choice.selected = choice.item_count - 1
	choice.item_selected.connect(func(index: int) -> void:
		_settings.music_choice = str(choice.get_item_metadata(index))
		_commit()
		_fill())
	add_child(choice)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_list)
	add_child(UiTheme.button("Open the folder for my own music", func() -> void:
		DirAccess.make_dir_recursive_absolute(MusicLibrary.OWN_DIR)
		OS.shell_open(ProjectSettings.globalize_path(MusicLibrary.OWN_DIR))))
	var tip: Label = UiTheme.label("Put MP3, OGG or WAV files there, then open this page again.", UiTheme.FONT_SMALL, UiTheme.MUTED)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(tip)
	_fill()


func _fill() -> void:
	for old: Node in _list.get_children():
		_list.remove_child(old)
		old.queue_free()
	var all: Array[Dictionary] = MusicLibrary.tracks(_player.own_dir if _player != null else MusicLibrary.OWN_DIR)
	for mood: Dictionary in MusicLibrary.MOODS:
		if _settings.music_choice != MusicLibrary.ALL and _settings.music_choice != str(mood["id"]):
			continue
		var here: Array[Dictionary] = all.filter(func(t: Dictionary) -> bool: return str(t["mood"]) == str(mood["id"]))
		if here.is_empty() and _settings.music_choice == MusicLibrary.ALL:
			continue
		_list.add_child(UiTheme.label(str(mood["name"]), UiTheme.FONT_EMPHASIS, UiTheme.TEXT))
		if here.is_empty():
			_list.add_child(UiTheme.label("There are no music files in your folder yet.", UiTheme.FONT_SMALL, UiTheme.MUTED))
		for track: Dictionary in here:
			_add_row(track)


func _add_row(track: Dictionary) -> void:
	var id: String = str(track["id"])
	var row: HBoxContainer = HBoxContainer.new()
	_list.add_child(row)
	var box: CheckBox = CheckBox.new()
	box.text = str(track["name"])
	box.clip_text = true
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.button_pressed = not _settings.music_skipped.has(id)
	box.toggled.connect(func(value: bool) -> void:
		_settings.music_skipped.erase(id)
		if not value:
			_settings.music_skipped.append(id)
		_commit())
	row.add_child(box)
	row.add_child(UiTheme.button("Play", _request_track.bind(track, box)))


## Explicit Play can turn music back on, but never overrides a master mute or
## changes a player's chosen volume. Explain those conditions instead.
func _request_track(track: Dictionary, box: CheckBox) -> void:
	if _player == null or not _mute_reason().is_empty():
		return
	if not _settings.music_on:
		_music_toggle.button_pressed = true
	if not box.button_pressed:
		box.button_pressed = true
	if not _player.play(track):
		_now.text = "This file can't be played"


func _mute_reason() -> String:
	if not _settings.sound:
		return "Sounds are off in Settings"
	if _settings.master_volume <= 0.001:
		return "Overall volume is zero — raise it in Settings"
	if _settings.music_volume <= 0.001:
		return "Music volume is zero — raise it in Settings"
	return ""


func _commit() -> void:
	_settings.save_to_file()
	changed.emit()


func _process(_delta: float) -> void:
	if _now == null:
		return
	var muted: String = _mute_reason()
	_skip.disabled = _player == null or not _settings.music_on or not muted.is_empty()
	if not muted.is_empty():
		_now.text = muted
	elif not _settings.music_on:
		_now.text = "Music is off — press Play or switch it on"
	elif _player == null:
		_now.text = "Audio playback unavailable"
	elif not _player.current_title.is_empty() and _player.is_playing():
		_now.text = "Now playing: " + _player.current_title
	elif _player.playlist().is_empty():
		_now.text = "Nothing is ticked, so no music plays"
	elif not _now.text.begins_with("This file"):
		_now.text = "Waiting for the next track…"
