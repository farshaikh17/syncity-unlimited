extends SceneTree
func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(800, 600)
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.bg_color = Color(0.5, 0.6, 0.7, 1)
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)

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

	# Force update and wait
	for i in range(5):
		view.update()
		await process_frame
	RenderingServer.frame_post_draw.emit()
	await RenderingServer.frame_post_draw

	var tex := view.get_texture()
	print("tex: " + str(tex))
	if tex != null:
		print("tex size: " + str(tex.get_size()))
		var img := tex.get_image()
		print("img: " + str(img))
		if img != null:
			var err := img.save_png("C:/Users/admin/AppData/Local/Temp/opencode/test_vp3.png")
			print("save err: " + str(err))

	quit()
