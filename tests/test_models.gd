class_name TestModels
extends RefCounted
## Runs the automatic model check of docs/briefs/42-model-check.md on every
## .glb under assets/models/blender/. A pass does not mean a model looks good;
## a person that can see still decides.


## Known legacy Blender models scheduled for replacement by Quaternius/owner packs.
## Still checked and reported in output, but excluded from failing the CI exit code.
const LEGACY_NON_BLOCKING_MODELS: PackedStringArray = [
	"apartment_brown.glb",
	"apartment_buff.glb",
	"apartment_red.glb",
	"apartment_white.glb",
	"commercial_office_deco.glb",
	"commercial_office_glass.glb",
	"commercial_office_stone.glb",
	"commercial_shop_brick.glb",
]


static func run(assert_fn: Callable) -> void:
	print("--- TestModels ---")
	var model_dir: String = "res://assets/models/blender/"
	var files: PackedStringArray = _find_glb_files(model_dir)
	print("Found %d glb files to check." % files.size())
	var failed: Array = []
	var legacy_reported: Array = []
	for path in files:
		var result: Dictionary = ModelCheck.check_file(path)
		if not result.passed:
			var fname: String = path.get_file()
			var is_legacy: bool = LEGACY_NON_BLOCKING_MODELS.has(fname)
			if is_legacy:
				legacy_reported.append(fname)
			else:
				failed.append(path)
			for msg in result.messages:
				if is_legacy:
					print("  [LEGACY] %s: %s" % [fname, msg])
				else:
					print("  %s: %s" % [fname, msg])
	if not legacy_reported.is_empty():
		print("Reported %d known legacy Blender model(s) (non-blocking): %s" % [legacy_reported.size(), str(legacy_reported)])
	if failed.is_empty():
		assert_fn.call(true, "All non-legacy models pass the model check (%d checked, %d known legacy reported)." % [files.size(), legacy_reported.size()])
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
