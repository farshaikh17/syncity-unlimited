class_name MusicPage
extends VBoxContainer
## The list where the player chooses what music plays. Every choice counts at once.

signal changed

var _settings: GameSettings
var _player: MusicPlayer
var _now: Label
var _list: VBoxContainer
var _skip: Button


## The player can be missing, as when the game runs without sound. The choices still work then.
func setup(settings: GameSettings, player: MusicPlayer) -> void:
	_settings = settings
	_player = player
	add_theme_constant_override("separation", 8)
	var on: CheckBox = CheckBox.new()
	on.text = "Play music"
	on.button_pressed = settings.music_on
	on.toggled.connect(func(value: bool) -> void:
		_settings.music_on = value
		_commit())
	add_child(on)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	_now = UiTheme.label("", 14, UiTheme.MUTED)
	_now.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_now.clip_text = true
	row.add_child(_now)
	_skip = UiTheme.button("Next track", func() -> void:
		if _player != null:
			_player.skip())
	row.add_child(_skip)
	add_child(UiTheme.label("What should play?", 14, UiTheme.MUTED))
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
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 300)
	add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	add_child(UiTheme.button("Open the folder for my own music", func() -> void:
		DirAccess.make_dir_recursive_absolute(MusicLibrary.OWN_DIR)
		OS.shell_open(ProjectSettings.globalize_path(MusicLibrary.OWN_DIR))))
	var tip: Label = UiTheme.label("Put MP3, OGG or WAV files there, then open this page again.", 13, UiTheme.MUTED)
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
		_list.add_child(UiTheme.label(str(mood["name"]), 14, UiTheme.ACCENT.lightened(0.3)))
		if here.is_empty():
			_list.add_child(UiTheme.label("There are no music files in your folder yet.", 13, UiTheme.MUTED))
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
	row.add_child(UiTheme.button("Play", func() -> void:
		if _player == null:
			return
		if not box.button_pressed:
			box.button_pressed = true
		if not _player.play(track):
			_now.text = "This file can't be played"))


func _commit() -> void:
	_settings.save_to_file()
	changed.emit()


func _process(_delta: float) -> void:
	if _player == null or _now == null:
		return
	_skip.disabled = not _settings.music_on or not _settings.sound
	if not _settings.sound:
		_now.text = "Sounds are off in Settings"
	elif not _player.current_title.is_empty():
		_now.text = "Now playing: " + _player.current_title
	elif _settings.music_on and _player.playlist().is_empty():
		_now.text = "Nothing is ticked, so no music plays"
	elif not _now.text.begins_with("This file"):
		_now.text = ""
