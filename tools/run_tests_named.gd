extends SceneTree
func _init() -> void:
	call_deferred("_go")
func _go() -> void:
	var fails: Array = []
	var f: Callable = func(ok: bool, msg: String) -> void:
		print(("PASS " if ok else "FAIL ") + msg)
	for t: String in OS.get_cmdline_user_args():
		(load("res://tests/" + t) as GDScript).call("run", f)
	quit()
