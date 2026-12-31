class_name AiPage
extends VBoxContainer
## The AI player page of the start menu: a switch, and the few steps that join the game to an AI program the first time.

const PROMISE: String = "Let an AI, such as Claude, play your city while you watch. It uses the same tools, prices and limits as you. A sign shows what it does, and Stop ends it at once. A copy of your city is saved first."
const SMALL_PRINT: String = "The switch is off each time the game starts. Only programs on this computer can connect, and they can only play: they can't reach your files through the game. What the AI sees of your city goes to the company that runs it, and playing uses up your plan's limit there."
const CLAUDE_PAGE: String = "https://claude.ai/download"

var _player: AiPlayer
var _switch: CheckButton
var _state: Label
var _note: Label


func setup(player: AiPlayer) -> void:
	_player = player
	add_theme_constant_override("separation", UiTheme.SPACE_8)
	add_child(_wrapped(PROMISE, 14, UiTheme.TEXT))
	_switch = CheckButton.new()
	_switch.name = "Switch"
	_switch.text = "AI player"
	_switch.button_pressed = player.is_on()
	_switch.toggled.connect(_on_switched)
	add_child(_switch)
	_state = _wrapped("", 14, UiTheme.MUTED)
	_state.name = "State"
	add_child(_state)
	add_child(HSeparator.new())
	add_child(_wrapped("Only the first time", 16, UiTheme.TEXT))
	add_child(_wrapped("1. Install the Claude app for Windows and sign in.", 14, UiTheme.TEXT))
	add_child(UiTheme.button("Get the Claude app", func() -> void: OS.shell_open(CLAUDE_PAGE)))
	add_child(_wrapped("2. Add the game to Claude. Claude opens and asks: press Install.", 14, UiTheme.TEXT))
	var add: Button = UiTheme.button("Add the game to Claude", _add_to_claude)
	add.name = "Add"
	add_child(add)
	_note = _wrapped("", 13, UiTheme.WARN)
	_note.visible = false
	add_child(_note)
	add_child(HSeparator.new())
	add_child(_wrapped(SMALL_PRINT, 13, UiTheme.MUTED))
	add_child(UiTheme.button("Files for other AI programs", _show_files))
	_refresh()


func _on_switched(on: bool) -> void:
	if on and not _player.switch_on():
		_switch.set_pressed_no_signal(false)
		_state.text = "It could not be switched on. Another program may be in the way. Restart the computer and try again."
		return
	if not on:
		_player.switch_off()
	_refresh()


func _refresh() -> void:
	_state.text = "On. Go into your city, then write in Claude: Play my Syncity city" if _player.is_on() else "Off. No AI can reach the game."
	_state.add_theme_color_override("font_color", UiTheme.GOOD if _player.is_on() else UiTheme.MUTED)


func _add_to_claude() -> void:
	if not AiSetup.write_files():
		_tell("The files could not be written. Is the disk full?")
		return
	var opened: bool = OS.shell_open(ProjectSettings.globalize_path(AiSetup.EXTENSION)) == OK
	_tell("Claude should open now. Nothing happened? Install the Claude app first, or press the button below and in Claude open Settings, Extensions, Advanced settings, Install Extension, and pick Syncity.mcpb." if opened else "Windows found no program for this file. Install the Claude app first, then press this again.")


func _show_files() -> void:
	if AiSetup.write_files():
		OS.shell_open(ProjectSettings.globalize_path(AiSetup.DIR))
	else:
		_tell("The files could not be written. Is the disk full?")


func _tell(text: String) -> void:
	_note.text = text
	_note.visible = true


func _wrapped(text: String, font_size: int, color: Color) -> Label:
	var l: Label = UiTheme.label(text, font_size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(240, 0)
	return l
