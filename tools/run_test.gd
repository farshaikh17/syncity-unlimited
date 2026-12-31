extends SceneTree
## Runs only the named test files: godot --headless --path . --script res://tools/run_test.gd -- test_model_import test_side_menu
## (the full suite is tests/test_runner.gd).

var _failures: int = 0


func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	# Tests place buildings finished; the construction tests turn the building sequence back on.
	MegaProjects.instant_build = true
	for name: String in OS.get_cmdline_user_args():
		var script: GDScript = load("res://tests/%s.gd" % name) as GDScript
		if script == null or not script.can_instantiate():
			printerr("%s does not load" % name)
			_failures += 1
			continue
		print("== ", name)
		script.call("run", func(ok: bool, msg: String = "") -> void:
			if not ok:
				_failures += 1
				printerr("FAIL: ", msg)
		)
	print("FAILED: %d" % _failures if _failures > 0 else "PASSED")
	quit(1 if _failures > 0 else 0)
