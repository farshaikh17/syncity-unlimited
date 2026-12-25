extends RefCounted
## Validate the imported assets rather than Blender's source objects.

const MODELS: Dictionary = {
	"park_bench": Vector2(0.8, 1.0),
	"street_lamp": Vector2(5.0, 5.5),
	"bus_stop": Vector2(2.4, 2.7),
	"trash_bin": Vector2(0.85, 1.05),
	"traffic_light": Vector2(3.4, 3.8),
	"road_sign": Vector2(2.5, 2.8),
}


static func run(check: Callable) -> void:
	for id: String in MODELS:
		var path: String = "res://assets/models/street_props/%s.glb" % id
		var source: FileAccess = FileAccess.open(path, FileAccess.READ)
		check.call(source != null and source.get_length() < 4_500_000, "%s meets the GLB size limit" % id)
		if source != null:
			source.seek(12)
			var length: int = source.get_32()
			source.get_32() # Initial JSON chunk type.
			var gltf: Variant = JSON.parse_string(source.get_buffer(length).get_string_from_utf8())
			check.call(gltf is Dictionary and gltf.get("images", []).is_empty(), "%s uses texture-free materials" % id)
		var scene: PackedScene = load(path) as PackedScene
		check.call(scene != null and scene.can_instantiate(), "%s imports as a PackedScene" % id)
		if scene == null or not scene.can_instantiate():
			continue
		var root: Node = scene.instantiate()
		var nodes: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
		if root is MeshInstance3D:
			nodes.push_front(root)
		check.call(nodes.size() == 1, "%s imports as one mesh instance" % id)
		if nodes.size() == 1:
			var instance: MeshInstance3D = nodes[0] as MeshInstance3D
			var mesh: ArrayMesh = instance.mesh as ArrayMesh
			var surface_count: int = 2 if id == "bus_stop" else 1
			check.call(mesh.get_surface_count() == surface_count,
				"%s uses one opaque surface and only adds a surface for shelter glazing" % id)
			var opaque: BaseMaterial3D = mesh.surface_get_material(0) as BaseMaterial3D
			check.call(opaque != null and opaque.vertex_color_use_as_albedo,
				"%s retains its opaque finish colors in vertex data" % id)
			var triangles: int = mesh.get_faces().size() / 3
			var bounds: AABB = instance.transform * mesh.get_aabb()
			var height: Vector2 = MODELS[id]
			check.call(triangles > 0 and triangles <= 1000, "%s stays within 1,000 triangles (%d)" % [id, triangles])
			check.call(absf(bounds.position.y) < 0.01 and bounds.size.y >= height.x and bounds.size.y <= height.y
				and bounds.size.x <= 8.0 and bounds.size.z <= 8.0, "%s has a grounded metre-scale mesh within one tile" % id)
		root.free()
