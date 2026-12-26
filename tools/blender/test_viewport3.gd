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

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.light_energy = 2.0
	view.add_child(sun)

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

	# Force multiple frames
	for i in range(30):
		await process_frame
		RenderingServer.render_frame()
	await RenderingServer.frame_post_draw

	var tex := view.get_texture()
	print("tex: " + str(tex))
	if tex != null:
		var img := tex.get_image()
		print("img: " + str(img))
		if img != null:
			var err := img.save_png("C:/Users/admin/AppData/Local/Temp/opencode/test_vp2.png")
			print("save err: " + str(err))
	else:
		print("NULL TEXTURE")

	quit()
