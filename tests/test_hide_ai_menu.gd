## Test: AI player menu is hidden when SHOW_AI_MENU is false
## The AI player functionality remains for MCP use, but the menu entry is hidden.

static func run(check: Callable) -> void:
	_ui_has_show_ai_menu_constant(check)
	_popup_pages_excludes_ai(check)
	_home_buttons_excludes_ai_player(check)


static func _ui_has_show_ai_menu_constant(check: Callable) -> void:
	## The MainMenu should have SHOW_AI_MENU = false by default
	var main_menu_script: String = "ui/main_menu.gd"
	var exists: bool = FileAccess.file_exists("res://" + main_menu_script)
	check.call(exists, "MainMenu script exists")
	
	# Read the file and check SHOW_AI_MENU constant
	var file: FileAccess = FileAccess.open("res://" + main_menu_script, FileAccess.READ)
	if file != null:
		var content: String = file.get_as_text()
		file.close()
		var has_show_ai_menu: bool = content.contains("FeatureAvailability.AI_PLAYER_MENU_VISIBLE") and FeatureAvailability.AI_PLAYER_MENU_VISIBLE == false
		check.call(has_show_ai_menu, "MainMenu reads the AI-menu switch from FeatureAvailability, and it is off")
	else:
		check.call(false, "Cannot read MainMenu script")


static func _popup_pages_excludes_ai(check: Callable) -> void:
	## The popup menu in region home should not have AI Player item
	var main_menu_script: String = "ui/main_menu.gd"
	var file: FileAccess = FileAccess.open("res://" + main_menu_script, FileAccess.READ)
	if file != null:
		var content: String = file.get_as_text()
		file.close()
		
		# Check that pages array excludes "ai" when SHOW_AI_MENU is false
		var has_conditional_pages: bool = content.contains('["mods", "help", "controls"] if not FeatureAvailability.AI_PLAYER_MENU_VISIBLE')
		check.call(has_conditional_pages, "MainMenu has conditional pages array")
	else:
		check.call(false, "Cannot read MainMenu script")


static func _home_buttons_excludes_ai_player(check: Callable) -> void:
	## The AI Player button in home page should be conditional
	var main_menu_script: String = "ui/main_menu.gd"
	var file: FileAccess = FileAccess.open("res://" + main_menu_script, FileAccess.READ)
	if file != null:
		var content: String = file.get_as_text()
		file.close()
		
		# Check that AI Player button is conditional with SHOW_AI_MENU
		var has_conditional_ai: bool = content.contains("if FeatureAvailability.AI_PLAYER_MENU_VISIBLE:")
		check.call(has_conditional_ai, "AI Player button is conditionally shown")
	else:
		check.call(false, "Cannot read MainMenu script")