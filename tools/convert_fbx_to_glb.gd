## Converts a 3D model (OBJ, glTF) to GLB using Godot's importer.
## Usage: godot --headless --path <repo> --script res://tools/convert_fbx_to_glb.gd --quit
##   --category <category> --name <name>
## The script expects the source file at res://assets/models/cc0_trial/<category>/<name>.<ext>
## and writes the GLB to res://assets/models/cc0_trial/<category>/<name>.glb

class_name ConvertFbxToGlb
extends MainLoop

func _initialize() -> void:
	var args = OS.get_cmdline_args()
	var category = ""
	var name = ""
	for i in range(args.size()):
		if args[i] == "--category" and i + 1 < args.size():
			category = args[i + 1]
		if args[i] == "--name" and i + 1 < args.size():
			name = args[i + 1]

	if category == "" or name == "":
		print("Usage: godot --headless --path <repo> --script res://tools/convert_fbx_to_glb.gd --quit --category <category> --name <name>")
		print("Categories: building, car, train, citizen, animal")
		return

	# Try common extensions in order
	var source_path = ""
	for e in ["gltf", "fbx", "obj"]:
		var p = "res://assets/models/cc0_trial/%s/%s.%s" % [category, name, e]
		if FileAccess.file_exists(p):
			source_path = p
			break

	if source_path == "":
		push_error("No source file found for %s/%s" % [category, name])
		return

	var glb_path = "res://assets/models/cc0_trial/%s/%s.glb" % [category, name]

	print("Converting %s -> %s" % [source_path, glb_path])

	var res = load(source_path)
	if res == null:
		push_error("Failed to load model: %s" % source_path)
		return
	print("Loaded: %s (type: %s)" % [source_path, res.get_class()])

	# Save mesh resource directly as GLB
	var error = ResourceSaver.save(res, glb_path, 0)
	if error != OK:
		push_error("Failed to save GLB: %s (error: %d)" % [glb_path, error])
		return

	print("Successfully converted %s to %s" % [source_path, glb_path])

func _iteration(delta: float) -> bool:
	return false

func _finalize() -> void:
	pass
