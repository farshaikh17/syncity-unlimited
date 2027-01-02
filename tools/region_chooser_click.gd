extends SceneTree
## Opens the real game, shows the region chooser, picks Mumbai with the button and takes pictures.
## VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --resolution 1600x900 --script res://tools/region_chooser_click.gd -- /tmp/rp
var _out: String = "/tmp/rp"

func _init() -> void:
	call_deferred("_run")

func _wait(n: int) -> void:
	for i: int in range(n):
		await process_frame

func _shot(name: String) -> void:
	await _wait(20)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(name + ".png"))
	print("[RC] shot ", name)

func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await _wait(60)
	var menu: MainMenu = main.get("main_menu") as MainMenu
	menu.show_start(false)
	await _wait(10)
	menu._open("regions")
	await _shot("rc-1-chooser")
	var pick: Button = menu._body.find_child("RegionCard_mumbai", true, false).find_children("*", "Button", true, false)[0] as Button
	print("[RC] clicking ", pick.text)
	pick.pressed.emit()
	for i: int in range(40):
		await _wait(30)
		var host: Node = main.get("world_host")
		if host != null and host.get("region") != null and not bool(main.get("_loading_in_progress")):
			break
	await _shot("rc-2-mumbai-opened")
	var host2: Node = main.get("world_host")
	print("[RC] region seed ", (host2.get("region") as RegionMap).seed_value if host2.get("region") != null else -1)
	quit()
