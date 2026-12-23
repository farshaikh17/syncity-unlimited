class_name Photo
extends RefCounted
## Where photos of the city go and what they are called.


static func folder() -> String:
	var pictures: String = OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	return pictures.path_join("Syncity") if not pictures.is_empty() else ProjectSettings.globalize_path("user://photos")


## Saves the picture under the city's name and the time, never over an older one. Returns the file, or "" when it could not be written.
static func save(image: Image, city_name: String, dir: String = folder()) -> String:
	if image == null or image.is_empty() or DirAccess.make_dir_recursive_absolute(dir) != OK:
		return ""
	var stem: String = city_name.validate_filename().strip_edges()
	stem = "%s %s" % [stem if not stem.is_empty() else "City", Time.get_datetime_string_from_system(false, true).replace(":", "-")]
	var path: String = dir.path_join(stem + ".png")
	var n: int = 2
	while FileAccess.file_exists(path):
		path = dir.path_join("%s %d.png" % [stem, n])
		n += 1
	return path if image.save_png(path) == OK else ""
