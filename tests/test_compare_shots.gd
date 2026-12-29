class_name TestCompareShots
extends RefCounted
## The before and after picture tool: same cities and spots every time, and two runs side by side.

const Shots = preload("res://tools/compare_shots.gd")


static func run(assert_fn: Callable) -> void:
	var a: SimWorld = Shots.build("small")
	var b: SimWorld = Shots.build("small")
	assert_fn.call(a.buildings.size() > 20 and a.buildings.size() == b.buildings.size() and Shots.middle_of(a) == Shots.middle_of(b),
		"The same city comes out every time, seen from the same spot (%d buildings)" % a.buildings.size())
	var root: String = "user://compare-%d" % OS.get_process_id()
	for side: String in ["before", "after"]:
		DirAccess.make_dir_recursive_absolute(root.path_join(side))
		var picture: Image = Image.create(40, 20, false, Image.FORMAT_RGB8)
		picture.fill(Color.BLACK if side == "before" else Color.RED)
		picture.save_png(root.path_join(side).path_join(Shots.file_name("small", "far")))
	var made: int = Shots.compare(root.path_join("before"), root.path_join("after"), root.path_join("both"))
	var both: Image = Image.load_from_file(root.path_join("both").path_join(Shots.file_name("small", "far")))
	assert_fn.call(made == 1 and both.get_size() == Vector2i(88, 20), "Only pictures taken both times are paired")
	assert_fn.call(both.get_pixel(10, 10) == Color.BLACK and both.get_pixel(60, 10) == Color.RED, "Before is on the left and after on the right")
	for side: String in ["before", "after", "both"]:
		for file: String in DirAccess.get_files_at(root.path_join(side)):
			DirAccess.remove_absolute(root.path_join(side).path_join(file))
		DirAccess.remove_absolute(root.path_join(side))
	DirAccess.remove_absolute(root)
