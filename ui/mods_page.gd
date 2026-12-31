class_name ModsPage
extends VBoxContainer
## The Mods page of the start menu: every mod with a switch, what a mod can and can't do, and what is wrong with one.

signal restart_requested()

const PROMISE: String = "A mod can add buildings, city rules, colours, scenarios and trophies, and change prices and other numbers. It can't run programs, open your files or use the internet. Every mod is off until you switch it on."

var _restart: Button
var _restart_note: Label


func _init() -> void:
	add_theme_constant_override("separation", UiTheme.SPACE_8)
	add_child(_wrapped(PROMISE, 14, UiTheme.TEXT))
	if ModLoader.skipped_after_crash:
		add_child(_wrapped("The game didn't start properly last time with mods on, so all mods are off for now. Switch off the newest one, then restart.", 14, UiTheme.WARN))
	var mods: Array[Dictionary] = ModLoader.list_mods()
	var chosen: Array[String] = ModLoader.read_choice()
	for mod: Dictionary in mods:
		add_child(HSeparator.new())
		var id: String = str(mod["id"])
		var pick: CheckButton = CheckButton.new()
		pick.name = "Mod_" + id.validate_node_name()
		pick.text = str(mod["name"])
		pick.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		pick.button_pressed = chosen.has(id)
		pick.toggled.connect(func(on: bool) -> void:
			ModLoader.choose(id, on)
			_refresh_restart())
		add_child(pick)
		var by: String = "Version %s%s. " % [str(mod["version"]), " by " + str(mod["author"]) if not str(mod["author"]).is_empty() else ""]
		add_child(_wrapped(by + str(mod["description"]), 13, UiTheme.MUTED))
	if mods.is_empty():
		add_child(_wrapped("No mods found.", 14, UiTheme.MUTED))
	add_child(HSeparator.new())
	_restart_note = _wrapped("Mods are switched when the game starts.", 14, UiTheme.WARN)
	add_child(_restart_note)
	_restart = UiTheme.button("Restart the game now", func() -> void: restart_requested.emit())
	_restart.name = "Restart"
	add_child(_restart)
	add_child(_wrapped("To add a mod, put its folder in the mods folder and open this page again. An example to copy is in there.", 13, UiTheme.MUTED))
	add_child(UiTheme.button("Open the mods folder", func() -> void:
		ModLoader.prepare_player_folder()
		OS.shell_open(ProjectSettings.globalize_path(ModLoader.PLAYER_DIR))))
	if not ModLoader.errors.is_empty():
		add_child(_wrapped("Skipped, because something is wrong in the mod:", 14, UiTheme.WARN))
		for e: String in ModLoader.errors.slice(0, 20):
			add_child(_wrapped(e, 12, UiTheme.MUTED))
	_refresh_restart()


func _refresh_restart() -> void:
	var needed: bool = ModLoader.needs_restart()
	_restart.visible = needed
	_restart_note.visible = needed


func _wrapped(text: String, font_size: int, color: Color) -> Label:
	var l: Label = UiTheme.label(text, font_size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(240, 0)
	return l
