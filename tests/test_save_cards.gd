extends RefCounted

static func run(check: Callable) -> void:
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.city_name = "Save card test " + str(Time.get_ticks_usec())
	world.funds = 12345
	SaveFiles.ensure_dir()
	var path: String = SaveFiles.path_for(world.city_name)
	var png: PackedByteArray = CityMap.save_thumbnail(world)
	var image: Image = Image.new()
	check.call(image.load_png_from_buffer(png) == OK and image.get_size() == Vector2i(48, 48), "Saved map is a real image of the world")
	var actual: Color = image.get_pixel(2, 3)
	var expected: Color = CityMap.tile_color(world, Vector2i(2, 3))
	check.call(absf(actual.r - expected.r) < 0.01 and absf(actual.g - expected.g) < 0.01 and absf(actual.b - expected.b) < 0.01, "Map uses the actual tile colour")
	check.call(SaveLoad.save_to_file(world, path, "", png), "City with thumbnail saves")
	var header: Dictionary = SaveLoad.read_header(path)
	check.call(header.get("thumbnail") == png and int(header["funds"]) == 12345, "Thumbnail and real funds are in the lightweight save header")
	var restored: SimWorld = SaveLoad.load_from_file(path)
	check.call(restored != null and restored.funds == world.funds, "New header still loads the city normally")
	var menu: MainMenu = MainMenu.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(menu)
	menu.setup(GameSettings.new())
	menu.current_save_info = func() -> Dictionary: return header
	menu._open("load")
	var card: Node = menu._body
	check.call(_find(card, world.city_name) != null, "Saved city name is visible")
	check.call(_has_picture(card), "Save page displays the actual stored map")
	menu._confirm_delete_save(path, world.city_name, "load")
	var dialog: ConfirmationDialog = _dialog(menu)
	check.call(dialog != null and FileAccess.file_exists(path), "Delete waits for confirmation")
	dialog.canceled.emit()
	check.call(FileAccess.file_exists(path), "Cancel leaves the save intact")
	# A fresh dialog is required; cancellation queues the first for deletion.
	menu._confirm_delete_save(path, world.city_name, "load")
	dialog = _dialog(menu)
	dialog.confirmed.emit()
	check.call(not FileAccess.file_exists(path), "Confirmed deletion removes the selected save")
	menu.free()


static func _find(node: Node, value: String) -> Label:
	if node is Label and (node as Label).text == value:
		return node as Label
	for child: Node in node.get_children():
		var found: Label = _find(child, value)
		if found != null:
			return found
	return null


static func _has_picture(node: Node) -> bool:
	if node is TextureRect and (node as TextureRect).texture != null:
		return true
	for child: Node in node.get_children():
		if _has_picture(child):
			return true
	return false


static func _dialog(node: Node) -> ConfirmationDialog:
	for child: Node in node.get_children():
		if child is ConfirmationDialog and not child.is_queued_for_deletion():
			return child as ConfirmationDialog
	return null
