extends RefCounted
## Real disk files and the public Load listing, isolated with unique test names.

static func run(check: Callable) -> void:
	var city: String = "Auto rotation test " + str(Time.get_ticks_usec())
	var world: SimWorld = SimWorld.new(42, 48, 48)
	world.city_name = city
	var named: String = SaveFiles.path_for(city)
	var latest: String = SaveFiles.auto_path(city)
	SaveFiles.ensure_dir()
	world.funds = 100
	check.call(SaveLoad.save_to_file(world, named), "Named save starts unchanged")
	for i: int in range(1, 6):
		world.funds = i * 1000
		world.month_count = i * 3
		var png: PackedByteArray = CityMap.save_thumbnail(world)
		OS.delay_msec(3)
		check.call(SaveLoad.save_rotating_auto(world, latest, png, i % 2 == 0), "Automatic save %d starts" % i)
		SaveLoad.wait_for_write()
		check.call(SaveLoad.last_write_ok, "Automatic save %d written" % i)
	var copies: Array[Dictionary] = SaveFiles.auto_history(latest)
	check.call(copies.size() == 2 and copies[0]["funds"] == 4000 and copies[1]["funds"] == 3000, "Only the previous two copies join the current autosave")
	check.call(int(SaveLoad.read_header(latest)["funds"]) == 5000 and int(SaveLoad.read_header(named)["funds"]) == 100, "Rotating does not overwrite named city")
	var listed: Array[Dictionary] = SaveFiles.list().filter(func(e: Dictionary) -> bool:
		return bool(e["is_auto"]) and str(e["name"]) == city)
	check.call(listed.size() == 3 and listed[0].get("thumbnail", PackedByteArray()).size() > 0, "Load list shows all three actual automatic saves and their maps")
	# A damaged size field should not allocate an enormous buffer; the region
	# opener transparently falls back to the newest remaining valid copy.
	var file: FileAccess = FileAccess.open(latest, FileAccess.WRITE)
	file.store_buffer(SaveLoad.FILE_MAGIC.to_ascii_buffer())
	file.store_var({"name": city, "saved_at": Time.get_unix_time_from_system() + 10.0})
	file.store_64(1 << 62)
	file.store_8(0)
	file.close()
	check.call(SaveLoad.load_from_file(latest) == null, "Damaged compressed size is rejected without a crash")
	var recovered: SimWorld = SaveFiles.load_newest(named)
	check.call(recovered != null and recovered.funds == 4000, "Newest valid automatic copy is used after damage")
	for entry: Dictionary in copies:
		DirAccess.remove_absolute(str(entry["path"]))
	for path: String in [latest, named]:
		DirAccess.remove_absolute(path)
