## Converts an FBX model to GLB using Godot's importer.
## Usage: godot --headless --path <repo> --script res://tools/convert_fbx_to_glb.gd --quit
## The script expects the FBX file at res://assets/models/cc0_trial/<category>/<name>.fbx
## and writes the GLB to res://assets/models/cc0_trial/<category>/<name>.glb

class_name ConvertFbxToGlb
extends RefCounted

static func _main() -> void:
	var args: Array[String] = OS.get_cmdline_args()
	var category: String = ""
	var name: String = ""
	for i in range(args.size()):
		if args[i] == "--category" and i + 1 < args.size():
			category = args[i + 1]
		if args[i] == "--name" and i + 1 < args.size():
			name = args[i + 1]

	if category == "" or name == "":
		print("Usage: godot --headless --path <repo> --script res://tools/convert_fbx_to_glb.gd --quit --category <category> --name <name>")
		print("Categories: car, train, citizen, animal")
		return

	var fbx_path: String = "res://assets/models/cc0_trial/%s/%s.fbx" % [category, name]
	var glb_path: String = "res://assets/models/cc0_trial/%s/%s.glb" % [category, name]

	print("Converting %s -> %s" % [fbx_path, glb_path])

	var scene: PackedScene = load(fbx_path)
	if scene == null:
		push_error("Failed to load FBX: %s" % fbx_path)
		return

	# Instance the scene to verify it loads cleanly
	var instance: Node = scene.instantiate()
	if instance == null:
		push_error("Failed to instantiate FBX scene: %s" % fbx_path)
		return
	instance.queue_free()

	# Save as GLB
	var error: Error = ResourceSaver.save(scene, glb_path, ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_error("Failed to save GLB: %s (error: %d)" % [glb_path, error])
		return

	print("Successfully converted %s to %s" % [fbx_path, glb_path])

# Allow running as a standalone script
if Engine.editor_hint:
	_main()
