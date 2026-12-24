class_name TestModels
extends RefCounted
## Runs the automatic model check of docs/briefs/42-model-check.md on every
## .glb under assets/models/blender/. A pass does not mean a model looks good;
## a person that can see still decides.


static func run(assert_fn: Callable) -> void:
	print("--- TestModels ---")
	var model_dir: String = "res://assets/models/blender/"
	var files: PackedStringArray = _find_glb_files(model_dir)
	print("Found %d glb files to check." % files.size())
	var failed: Array[String] = []
	for path in files:
		var result: Dictionary = ModelCheck.check_file(path)
		if not result.passed:
			failed.append(path)
			for msg in result.messages:
				print("  %s: %s" % [path.get_file(), msg])
	if failed.is_empty():
		assert_fn.call(true, "All %d models pass the model check." % files.size())
	else:
		assert_fn.call(false, "%d model(s) fail the model check: %s" % [failed.size(), str(failed)])


## Recursively collect every close .glb under dir (skip _mid files).
static func _find_glb_files(dir: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var da: DirAccess = DirAccess.open(dir)
	if da == null:
		return out
	for f in da.get_files():
		if f.ends_with(".glb") and not f.ends_with("_mid.glb"):
			out.append(dir.path_join(f))
	for f in da.get_directories():
		if f != "." and f != "..":
			out.append_array(_find_glb_files(dir.path_join(f)))
	return out
