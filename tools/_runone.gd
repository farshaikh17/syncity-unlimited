extends SceneTree
func _init():
	call_deferred("_go")
func _go():
	var fails := 0
	var af := func(c: bool, m: String):
		if not c:
			fails += 1
			printerr("FAIL: ", m)
		else:
			print("ok: ", m)
	for f in OS.get_cmdline_user_args():
		(load("res://tests/" + f) as GDScript).call("run", af)
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)
