extends SceneTree
func _init() -> void:
	call_deferred("_go")
var fails: int = 0
func _a(c: bool, m: String) -> void:
	if c: print("  [PASS] ", m)
	else:
		printerr("  [FAIL] ", m); fails += 1
func _go() -> void:
	for f: String in OS.get_cmdline_user_args():
		var sc: GDScript = load("res://tests/" + f) as GDScript
		sc.call("run", _a)
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)
