extends SceneTree
## Minimal test: does SubViewport render headlessly on Windows?
var _vp: SubViewport
var _main: Node3D

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("[MINI] start")
	_vp = SubViewport.new()
	_vp.size = Vector2i(320, 180)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.own_world_3d = true
	root.add_child(_vp)

	var scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if scene == null:
		printerr("[MINI] no main.tscn")
		quit(1)
		return
	_main = scene.instantiate() as Node3D
	_vp.add_child(_main)
	await process_frame
	print("[MINI] process_frame 1 ok")
	await RenderingServer.frame_post_draw
	print("[MINI] frame_post_draw ok")
	var img: Image = _vp.get_texture().get_image()
	print("[MINI] texture=%s empty=%s" % [str(img != null), str(img == null or img.is_empty())])
	if img != null and not img.is_empty():
		img.save_png("res://docs/captures/V3-931/mini_test.png")
		print("[MINI] saved mini_test.png")
	quit(0)
