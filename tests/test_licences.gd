class_name TestLicences
extends RefCounted
## V3-98: every shipped picture, model, sound and font is credited, and the licences can be read in the game.


static func run(check: Callable) -> void:
	var credits: String = FileAccess.get_file_as_string("res://assets/CREDITS.md")
	var patterns: Array[String] = []
	var re: RegEx = RegEx.create_from_string("`(assets/[^`]+)`")
	for m: RegExMatch in re.search_all(credits):
		var p: String = m.get_string(1)
		patterns.append(p + "*" if p.ends_with("/") else p)
	var missing: Array[String] = []
	_walk("res://assets", patterns, missing)
	check.call(patterns.size() > 10 and missing.is_empty(), "Licences: every asset is credited %s" % str(missing))
	var text: String = Licences.text()
	check.call(text.contains(Engine.get_license_text()) and text.contains("FreeType") and text.contains("SIL OPEN FONT LICENSE"), "Licences: Godot, its parts and the font")

	check.call(FileAccess.get_file_as_string("res://export_presets.cfg").contains("assets/fonts/OFL*.txt") and text.contains("The Space Grotesk Project Authors"), "Licences: shipped font licences are included by the Windows export filter and credits")


static func _walk(dir: String, patterns: Array[String], missing: Array[String]) -> void:
	for sub: String in DirAccess.get_directories_at(dir):
		_walk(dir + "/" + sub, patterns, missing)
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".import") or file.ends_with(".uid") or file == "CREDITS.md" or file == "OFL.txt":
			continue
		var path: String = (dir + "/" + file).trim_prefix("res://")
		if not patterns.any(func(p: String) -> bool: return path.match(p)):
			missing.append(path)
