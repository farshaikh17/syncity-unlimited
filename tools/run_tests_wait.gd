extends SceneTree
## Like run_tests_named.gd, but waits for tests that wait for frames, and exits 1 if any check failed.
## godot --headless --path . --script res://tools/run_tests_wait.gd -- test_a.gd test_b.gd
var _failures: int = 0


func _init() -> void:
	call_deferred("_go")


func _go() -> void:
	MegaProjects.instant_build = true
	var check: Callable = func(ok: bool, msg: String) -> void:
		print(("PASS " if ok else "FAIL ") + msg)
		if not ok:
			_failures += 1
	var kept: Array[Node] = root.get_children()
	for t: String in OS.get_cmdline_user_args():
		var script: GDScript = load("res://tests/" + t) as GDScript
		if script == null or not script.can_instantiate():
			check.call(false, t + " does not load")
			continue
		print("== ", t)
		await script.call("run", check)
		for child: Node in root.get_children():
			if not kept.has(child):
				root.remove_child(child)
				child.queue_free()
	print("FAILURES: ", _failures)
	quit(1 if _failures > 0 else 0)
