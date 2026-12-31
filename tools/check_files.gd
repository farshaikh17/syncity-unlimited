@tool
extends SceneTree

func _init():
	call_deferred("_run")

func _run():
	var dir = DirAccess.open("res://assets/models/owner/homes")
	if dir:
		dir.list_dir_begin()
		var f = dir.get_next()
		while f != "":
			if f.ends_with(".glb") and f.contains("w14"):
				print("Found: ", f)
			f = dir.get_next()
		dir.list_dir_end()
	
	var dir2 = DirAccess.open("res://assets/models/owner/shops")
	if dir2:
		dir2.list_dir_begin()
		var f = dir2.get_next()
		while f != "":
			if f.ends_with(".glb") and f.contains("r14"):
				print("Found: ", f)
			f = dir2.get_next()
		dir2.list_dir_end()
	
	quit()