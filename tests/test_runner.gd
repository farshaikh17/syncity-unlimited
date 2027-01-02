extends SceneTree
## Minimal headless test runner for Syncity Unlimited.
## Run with: godot --headless --path . --script res://tests/test_runner.gd

var _failures: int = 0


func _init() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	print("Running Syncity Unlimited tests...")
	# Tests place buildings finished; the construction tests turn the building sequence back on.
	MegaProjects.instant_build = true
	_test_project_settings()
	_test_main_scene_loads_and_instantiates()
	var kept_children: Array[Node] = root.get_children()
	for file_name: String in _part_of(_find_test_files()):
		# A file that does not load must fail the run. Calling into it would stop
		# this function before quit(), and Godot would then run for ever.
		var script: GDScript = load("res://tests/" + file_name) as GDScript
		if script == null or not script.can_instantiate():
			_assert_true(false, file_name + " does not load (see the error above)")
			continue
		await script.call("run", _assert_true)
		# Nodes a test left in the tree (menus, panels) would all re-theme themselves on
		# every later theme change and, after many files, overflow the message queue.
		for child: Node in root.get_children():
			if not kept_children.has(child):
				root.remove_child(child)
				child.queue_free()

	if _failures > 0:
		printerr("FAILED: %d test(s) failed." % _failures)
		quit(1)
	else:
		print("PASSED: All tests passed.")
		quit(0)


## TEST_PART="2/3" runs the second third of the files, so that one process does not
## run out of memory. Without it every file runs.
func _part_of(files: PackedStringArray) -> PackedStringArray:
	var part: PackedStringArray = OS.get_environment("TEST_PART").split("/", false)
	if part.size() != 2:
		return files
	var index: int = int(part[0])
	var count: int = int(part[1])
	return files.slice(files.size() * (index - 1) / count, files.size() * index / count)


## Every tests/test_*.gd is picked up by itself, so new tests need no entry here.
func _find_test_files() -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for file_name: String in DirAccess.get_files_at("res://tests"):
		if file_name.begins_with("test_") and file_name.ends_with(".gd") and file_name != "test_runner.gd":
			out.append(file_name)
	out.sort()
	return out


func _assert_true(condition: bool, message: String) -> void:
	if not condition:
		printerr("  [FAIL] " + message)
		_failures += 1
	else:
		print("  [PASS] " + message)


func _test_project_settings() -> void:
	var app_name: String = ProjectSettings.get_setting("application/config/name", "")
	_assert_true(app_name == "Syncity Unlimited", "Project name is 'Syncity Unlimited'")
	var main_scene: String = ProjectSettings.get_setting("application/run/main_scene", "")
	_assert_true(main_scene == "res://scenes/main.tscn", "Main scene is 'res://scenes/main.tscn'")


func _test_main_scene_loads_and_instantiates() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	_assert_true(scene != null, "Main scene loads as PackedScene")
	if scene != null:
		var instance := scene.instantiate()
		_assert_true(instance != null, "Main scene instantiates")
		if instance != null:
			_assert_true(instance is Node3D, "Main scene root is Node3D")
			_assert_true(instance.has_node("CameraRig"), "Main scene contains CameraRig")
			_assert_true(instance.has_node("MapView"), "Main scene contains MapView")
			instance.free()
