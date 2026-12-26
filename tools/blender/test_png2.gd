extends SceneTree
## Debug test: save a simple PNG to check save_png works in headless mode.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var view: SubViewport = SubViewport.new()
	view.size = Vector2i(800, 600)
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)

	var cam: Camera3D = Camera3D.new()
	cam.fov = 45.0
	view.add_child(cam)
	cam.position = Vector3(0, 5, 10)
	cam.look_at(Vector3.ZERO)
	cam.current = true

	var box: MeshInstance3D = MeshInstance3D.new()
	box.mesh = BoxMesh.new()
	box.mesh.size = Vector3(2, 2, 2)
	view.add_child(box)

	for i in range(60):
		await process_frame
	await RenderingServer.frame_post_draw

	var tex := view.get_texture()
	var path: String = "C:\\Users\\admin\\AppData\\Local\\Temp\\opencode\\test_save.png"
	if tex != null:
		print("texture ok")
		var img := tex.get_image()
		if img != null:
			print("image ok, size: " + str(img.get_size()))
			img.save_png(path)
			print("saved to " + path)
		else:
			print("ERROR: image null")
	else:
		print("ERROR: texture null")

	quit()
