extends SceneTree
## Minimal test: check save_png works.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var img := Image.new()
	img.create(100, 100, false, Image.FORMAT_RGBA8)
	# fill with red
	for x in range(100):
		for y in range(100):
			img.set_pixel(x, y, Color(1, 0, 0, 1))
	var ok := img.save_png("C:/Users/admin/AppData/Local/Temp/opencode/test_direct.png")
	print("save_png error code: " + str(ok))
	var ok2 := img.save_png("test_direct.png")
	print("save_png relative error code: " + str(ok2))
	quit()
