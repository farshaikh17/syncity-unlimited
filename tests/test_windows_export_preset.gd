extends RefCounted
## T11: verify the Windows export manifest and the non-resource files it must carry.
## This runs in the ordinary headless source suite; it does not build Windows.

static func run(assert_true: Callable) -> void:
	var cfg := ConfigFile.new()
	var loaded := cfg.load("res://export_presets.cfg") == OK
	assert_true.call(loaded, "Windows export preset can be read")
	if not loaded:
		return
	assert_true.call(cfg.get_value("preset.0", "name", "") == "Windows", "Windows export preset name matches workflow")
	assert_true.call(cfg.get_value("preset.0", "platform", "") == "Windows Desktop", "Windows desktop export platform")
	assert_true.call(cfg.get_value("preset.0", "export_filter", "") == "all_resources", "Windows export includes imported game resources")
	assert_true.call(cfg.get_value("preset.0.options", "binary_format/architecture", "") == "x86_64", "Windows export uses x86_64")
	assert_true.call(not bool(cfg.get_value("preset.0.options", "binary_format/embed_pck", true)), "Windows export keeps the large PCK separate from the executable")
	var include_patterns: PackedStringArray = str(cfg.get_value("preset.0", "include_filter", "")).split(",", false)
	var exclude_patterns: PackedStringArray = str(cfg.get_value("preset.0", "exclude_filter", "")).split(",", false)
	for path: String in [
		"data/buildings.json", "data/policies.json", "data/SCREEN_TEXTS.json",
		"assets/showcase/title.city", "assets/showcase/sample_residential.city",
		"assets/showcase/sample_medium.city", "assets/showcase/sample_large.city",
		"assets/maps/mumbai.bin", "assets/fonts/OFL-inter.txt",
		"assets/fonts/OFL-plus-jakarta-sans.txt",
	]:
		assert_true.call(FileAccess.file_exists("res://" + path), "Export source exists: " + path)
		assert_true.call(_matches_any(path, include_patterns), "Export includes non-resource file: " + path)
		assert_true.call(not _matches_any(path, exclude_patterns), "Export does not exclude: " + path)
	for path: String in ["assets/icon/icon.ico", "assets/icon/icon.png", "assets/fonts/Inter.ttf", "assets/fonts/PlusJakartaSans.ttf", "scenes/main.tscn"]:
		assert_true.call(FileAccess.file_exists("res://" + path), "Required Windows resource exists: " + path)
	assert_true.call(cfg.get_value("preset.0.options", "application/icon", "") == "res://assets/icon/icon.ico", "Windows icon resolves to the checked source icon")
	# Bash must propagate Godot's exit code even when tee writes the log successfully.
	var workflow := FileAccess.get_file_as_string("res://.github/workflows/windows-build.yml")
	var smoke_start := workflow.find("- name: Check that the build starts")
	var next_step := workflow.find("- name:", smoke_start + 7) if smoke_start >= 0 else -1
	var smoke := workflow.substr(smoke_start, next_step - smoke_start) if smoke_start >= 0 and next_step > smoke_start else ""
	assert_true.call(smoke.contains("set -o pipefail") and smoke.contains("--main-pack build/Syncity/Syncity.pck"), "Windows smoke check propagates failure from the packed game itself")


static func _matches_any(path: String, patterns: PackedStringArray) -> bool:
	for pattern: String in patterns:
		if path.match(pattern.strip_edges()):
			return true
	return false
