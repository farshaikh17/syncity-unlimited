extends SceneTree
## Renders actual stop, railway and previously illustrated landmark geometry.
## godot --headless --path . --script res://tools/make_transit_card_pictures.gd
## An optional output directory after -- keeps regeneration out of the repo.
const Portrait = preload("res://tools/card_mesh_portrait.gd")
const LANDMARKS: Array[String] = ["casino", "casino_resort", "geothermal_plant", "footpath", "cycle_path", "sewage_plant", "sewage_outlet", "power_line", "day_centre", "care_home", "cemetery", "crematorium", "trees"]
const IDS: Array[String] = ["bus", "tram", "metro", "train", "highspeed", "ferry", "skytrain"]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out: String = args[0] if not args.is_empty() else "res://assets/cards"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var defs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/transit.json")) as Dictionary
	for id: String in IDS:
		var color: Color = Color(str(defs["modes"][id]["color"]))
		var mesh: Mesh = stop_mesh(id, color)
		var image: Image = Portrait.portrait(mesh)
		if image == null or image.save_png(out.path_join(id + ".png")) != OK:
			printerr("Could not render transit card: ", id)
			quit(1)
			return
		print("Rendered actual transit model: ", id)
	for id: String in LANDMARKS:
		var image: Image = Portrait.portrait(landmark_mesh(id))
		if image == null or image.save_png(out.path_join(id + ".png")) != OK:
			printerr("Could not render landmark card: ", id)
			quit(1)
			return
		print("Rendered actual landmark model: ", id)
	quit()


static func landmark_mesh(id: String) -> Mesh:
	# The tree brush uses a representative existing broadleaf model, not a park.
	if id == "trees":
		return TreeModels.species(0)
	# A power line on empty land uses this existing steel pylon in UtilityView.
	if id == "power_line":
		return LandmarkBuilder.get_mesh("steel_pylon", Vector2i.ONE, 8.0)
	var file: String = "utilities" if id in ["geothermal_plant", "sewage_plant", "sewage_outlet"] else "services"
	var defs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % file)) as Dictionary
	var dimensions: Array = defs[id]["size"]
	return LandmarkBuilder.get_mesh(id, Vector2i(int(dimensions[0]), int(dimensions[1])), 8.0)


## The same model functions used by TransitView. Rail cards include their
## real track; metro shows the surface entrance, not an invented underground car.
static func stop_mesh(id: String, color: Color) -> Mesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if id == "skytrain":
		SkyTrain.station(st, Vector3(0, 10, 0), 0.0, Vector3.RIGHT, 5.0, color)
	else:
		TransitModels.stop(st, id, Vector3.ZERO, Vector3.RIGHT, Vector3.BACK, color)
		if id in ["train", "highspeed"]:
			TransitModels.railway(st, PackedVector3Array([Vector3(-9, 0.15, 0), Vector3(9, 0.15, 0)]))
	return st.commit()
