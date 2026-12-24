class_name BlenderBuilding
extends RefCounted
## Review adapter for placing a Blender apartment on the fixed comparison plot.


static func load_mesh(path: String) -> ArrayMesh:
	return BlenderApartment.load_mesh(path)


static func material() -> ShaderMaterial:
	return BlenderApartment.material()


static func apply(view: BuildingView, tile_size: float, name: String) -> int:
	var mesh: ArrayMesh = load_mesh("res://assets/models/blender/apartment_%s.glb" % name)
	if mesh == null:
		return 0
	var look: ShaderMaterial = material()
	var center: Vector2 = (Vector2(ShowcaseBlock.ORIGIN + ShowcaseBuilding.PLOT) + Vector2(1.5, 1.5)) * tile_size
	var changed: int = 0
	for child: Node in view.get_children():
		var batch: MultiMeshInstance3D = child as MultiMeshInstance3D
		if batch == null or batch.multimesh.instance_count != 1:
			continue
		var position: Vector3 = batch.multimesh.get_instance_transform(0).origin
		if not Vector2(position.x, position.z).is_equal_approx(center):
			continue
		batch.multimesh.mesh = mesh
		if batch.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			batch.material_override = look
		changed += 1
	return changed
