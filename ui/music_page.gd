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
var _feedback: Label
var _play_buttons: Array[Button] = []
var _play_blocked_reason: String = ""


## The player can be missing, as when the game runs without sound. The choices still work then.
func setup(settings: GameSettings, player: MusicPlayer) -> void:
	_settings = settings
	_player = player
	add_theme_constant_override("separation", UiTheme.ROW_GAP)
	_music_toggle = CheckBox.new()
	_music_toggle.text = "Play music"
	_music_toggle.button_pressed = settings.music_on
	_music_toggle.toggled.connect(func(value: bool) -> void:
		_settings.music_on = value
		_commit())
	add_child(_music_toggle)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTheme.ROW_GAP)
	add_child(row)
	_now = UiTheme.label("", UiTheme.FONT_BODY, UiTheme.MUTED)
	_now.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_now.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(_now)
	_skip = UiTheme.button("Next track", func() -> void:
		if _player != null:
			_set_feedback("")
			_player.skip())
	UiTheme.enable_keyboard(_skip)
	row.add_child(_skip)
	_feedback = UiTheme.label("", UiTheme.FONT_SMALL)
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback.hide()
	add_child(_feedback)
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
	var open_folder: Button = UiTheme.button("Open my music folder", _open_music_folder)
	open_folder.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	UiTheme.enable_keyboard(open_folder)
	add_child(open_folder)
	var tip: Label = UiTheme.label("Put MP3, OGG or WAV files there, then open this page again.", UiTheme.FONT_SMALL, UiTheme.MUTED)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(tip)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", UiTheme.SPACE_8)
	add_child(_list)
	_fill()
	_process(0.0)


func _fill() -> void:
	_play_buttons.clear()
	for old: Node in _list.get_children():
		_list.remove_child(old)
		old.queue_free()
	var all: Array[Dictionary] = MusicLibrary.tracks(_music_folder())
	for mood: Dictionary in MusicLibrary.MOODS:
		if _settings.music_choice != MusicLibrary.ALL and _settings.music_choice != str(mood["id"]):
			continue
		var here: Array[Dictionary] = all.filter(func(t: Dictionary) -> bool: return str(t["mood"]) == str(mood["id"]))
		if here.is_empty() and _settings.music_choice == MusicLibrary.ALL:
			continue
		if _list.get_child_count() > 0:
			_list.add_child(HSeparator.new())
		_list.add_child(UiTheme.label(str(mood["name"]), UiTheme.FONT_EMPHASIS, UiTheme.TEXT))
		if here.is_empty():
			_list.add_child(UiTheme.label("There are no music files in your folder yet.", UiTheme.FONT_SMALL, UiTheme.MUTED))
		for track: Dictionary in here:
			_add_row(track)


func _add_row(track: Dictionary) -> void:
	var id: String = str(track["id"])
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTheme.ROW_GAP)
	_list.add_child(row)
	var box: CheckBox = CheckBox.new()
	box.text = str(track["name"])
	box.tooltip_text = box.text
	box.clip_text = true
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.button_pressed = not _settings.music_skipped.has(id)
	box.toggled.connect(func(value: bool) -> void:
		_settings.music_skipped.erase(id)
		if not value:
			_settings.music_skipped.append(id)
		_commit())
	row.add_child(box)
	var play: Button = UiTheme.button("Play", _request_track.bind(track, box))
	play.custom_minimum_size.x = 64.0
	play.disabled = not _play_blocked_reason.is_empty()
	play.tooltip_text = _play_blocked_reason
	UiTheme.enable_keyboard(play)
	row.add_child(play)
	_play_buttons.append(play)


## Explicit Play can turn music back on, but never overrides a master mute or
## changes a player's chosen volume. Explain those conditions instead.
func _request_track(track: Dictionary, box: CheckBox) -> void:
	if _player == null or not _mute_reason().is_empty():
		return
	_set_feedback("")
	if not _settings.music_on:
		_music_toggle.button_pressed = true
	if not box.button_pressed:
		box.button_pressed = true
	if not _player.play(track):
		_set_feedback("Could not play %s." % str(track["name"]))


func _music_folder() -> String:
	return _player.own_dir if _player != null else MusicLibrary.OWN_DIR


func _open_music_folder() -> void:
	var path: String = ProjectSettings.globalize_path(_music_folder())
	if DirAccess.make_dir_recursive_absolute(path) != OK or OS.shell_open(path) != OK:
		_set_feedback("Could not open the music folder.")
	else:
		_set_feedback("")


func _set_feedback(message: String) -> void:
	_feedback.text = message
	_feedback.visible = not message.is_empty()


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
	var blocked: String = muted if _player != null else "Audio playback unavailable"
	if blocked != _play_blocked_reason:
		_play_blocked_reason = blocked
		for button: Button in _play_buttons:
			button.disabled = not blocked.is_empty()
			button.tooltip_text = blocked
	var can_play: bool = _player != null and _settings.music_on and muted.is_empty()
	var playing: bool = can_play and _player.is_playing()
	var has_tracks: bool = playing or (can_play and not _player.playlist().is_empty())
	_skip.disabled = not has_tracks
	if not muted.is_empty():
		_now.text = muted
	elif not _settings.music_on:
		_now.text = "Music is off — press Play or switch it on"
	elif _player == null:
		_now.text = "Audio playback unavailable"
	elif playing and not _player.current_title.is_empty():
		_now.text = "Now playing: " + _player.current_title
	elif not has_tracks:
		_now.text = "Nothing is ticked, so no music plays"
	else:
		_now.text = "Waiting for the next track…"
