extends SceneTree
func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(800, 600)
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)

	var cam := Camera3D.new()
	cam.fov = 45.0
	cam.position = Vector3(0, 5, 10)
	cam.look_at(Vector3.ZERO)
	cam.current = true
	view.add_child(cam)

	var box := MeshInstance3D.new()
	box.mesh = BoxMesh.new()
	box.mesh.size = Vector3(2, 2, 2)
	view.add_child(box)

	# Try forcing an update
	for i in range(10):
		view.update()
		await process_frame
	RenderingServer.render_frame()
	await RenderingServer.frame_post_draw

	var tex := view.get_texture()
	print("tex: " + str(tex))
	if tex != null:
		var img := tex.get_image()
		print("img: " + str(img))
		if img != null:
			var err := img.save_png("C:/Users/admin/AppData/Local/Temp/opencode/test_vp.png")
			print("save err: " + str(err))

	quit()
