extends SceneTree
func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var dir := "res://tools/blender/test_shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var ok := DirAccess.dir_exists_absolute(dir)
	print("dir exists: " + str(ok) + " path: " + dir)

	var img := Image.new()
	img.create(64, 64, false, Image.FORMAT_RGBA8)
	for x in range(64):
		for y in range(64):
			img.set_pixel(x, y, Color(0, 1, 0, 1))

	var path := dir + "/test.png"
	var err := img.save_png(path)
	print("save_png err: " + str(err) + " path: " + path)

	var f := FileAccess.open(path, FileAccess.READ)
	if f != null:
		print("file size: " + str(f.get_length()))
		f.close()
	else:
		print("file not found after save")

	quit()
