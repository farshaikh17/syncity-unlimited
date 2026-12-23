extends RefCounted
## Photos are named after the city and never replace one another.


static func run(assert_fn: Callable) -> void:
	var dir: String = ProjectSettings.globalize_path("user://test_photos")
	var image: Image = Image.create_empty(4, 4, false, Image.FORMAT_RGB8)
	var first: String = Photo.save(image, "Oak: haven?", dir)
	var second: String = Photo.save(image, "Oak: haven?", dir)
	assert_fn.call(FileAccess.file_exists(first) and FileAccess.file_exists(second) and first != second, "Two photos give two files (%s, %s)" % [first.get_file(), second.get_file()])
	assert_fn.call(first.get_file().begins_with("Oak") and first.ends_with(".png"), "A photo is named after the city")
	DirAccess.remove_absolute(first)
	DirAccess.remove_absolute(second)
	DirAccess.remove_absolute(dir)
