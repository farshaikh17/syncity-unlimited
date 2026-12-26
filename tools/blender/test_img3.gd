extends SceneTree
func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	# Try creating an image from raw data
	var data := PackedByteArray()
	data.resize(64 * 64 * 4)
	for i in range(64 * 64):
		data[i * 4 + 0] = 0  # R
		data[i * 4 + 1] = 255  # G
		data[i * 4 + 2] = 0  # B
		data[i * 4 + 3] = 255  # A
	var img := Image.create_from_data(64, 64, false, Image.FORMAT_RGBA8, data)
	print("image size: " + str(img.get_size()) + " format: " + str(img.get_format()))
	var err := img.save_png("C:/Users/admin/AppData/Local/Temp/opencode/test_from_data.png")
	print("save_png err: " + str(err))

	var f := FileAccess.open("C:/Users/admin/AppData/Local/Temp/opencode/test_from_data.png", FileAccess.READ)
	if f != null:
		print("file size: " + str(f.get_length()))
		f.close()
	else:
		print("file not found")

	quit()
