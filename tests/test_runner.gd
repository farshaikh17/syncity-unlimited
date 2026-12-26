extends SceneTree
## Minimal headless test runner for Syncity Unlimited.
## Run with: godot --headless --path . --script res://tests/test_runner.gd

var _failures: int = 0


func _init() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	print("Running Syncity Unlimited tests...")
	_test_project_settings()
	_test_main_scene_loads_and_instantiates()
	for file_name: String in _find_test_files():
		# A file that does not load must fail the run. Calling into it would stop
		# this function before quit(), and Godot would then run for ever.
		var script: GDScript = load("res://tests/" + file_name) as GDScript
		if script == null or not script.can_instantiate():
			_assert_true(false, file_name + " does not load (see the error above)")
			continue
		if script.has_method("run"):
			script.call("run", _assert_true)
		else:
			var inst: Variant = script.new()
			if inst != null and inst.has_method("run"):
				inst.call("run", _assert_true)
			else:
				_assert_true(false, file_name + " has no run method")

	if _failures > 0:
		printerr("FAILED: %d test(s) failed." % _failures)
		quit(1)
	else:
		print("PASSED: All tests passed.")
		quit(0)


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
