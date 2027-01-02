class_name DisasterView
extends Node3D
## Shows P6-4: the tornado funnel, the meteor streak and crater flash, earthquake shaking, flood water, rubble, and holes in broken roads.
## Reads DisasterSystem only.

const TORNADO_SHADER: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix;
void fragment() {
	float swirl = sin(UV.y * 40.0 - TIME * 9.0 + UV.x * 12.566) * 0.5 + 0.5;
	float band = smoothstep(0.1, 0.9, swirl);
	float fade = smoothstep(0.0, 0.12, UV.y) * (1.0 - smoothstep(0.82, 1.0, UV.y));
	ALBEDO = mix(vec3(0.28, 0.26, 0.25), vec3(0.55, 0.52, 0.48), band);
	ALPHA = (0.35 + 0.35 * band) * (1.0 - UV.y * 0.3) * (0.4 + fade * 0.6);
}
"""
const SHAKE_SECONDS: float = 3.2

const MAX_FENCES: int = 1500

var world: SimWorld
var camera_rig: CameraRig
var _funnel: MeshInstance3D
var _meteor: MeshInstance3D
var _flash_light: OmniLight3D
var _flood: MultiMeshInstance3D
var _rubble: MultiMeshInstance3D
var _holes: MultiMeshInstance3D
var _barriers: MultiMeshInstance3D
var _fences: MultiMeshInstance3D
var _flood_mat: StandardMaterial3D
var _shake: float = 0.0
var _funnel_pos: Vector3 = Vector3.ZERO
var _last_kind: String = ""
var _last_phase: String = ""
var _meteor_t: float = -1.0
var _meteor_target: Vector3 = Vector3.ZERO
var _rubble_signature: int = -1
var _flood_signature: int = -1


func setup(p_world: SimWorld, p_camera_rig: CameraRig) -> void:
	world = p_world
	camera_rig = p_camera_rig
	for c: Node in get_children():
		c.queue_free()
	_funnel = MeshInstance3D.new()
	var cone: CylinderMesh = CylinderMesh.new()
	cone.top_radius = 26.0
	cone.bottom_radius = 3.0
	cone.height = 120.0
	cone.radial_segments = 24
	cone.rings = 12
	cone.cap_top = false
	cone.cap_bottom = false
	var sh: Shader = Shader.new()
	sh.code = TORNADO_SHADER
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = sh
	cone.material = sm
	_funnel.mesh = cone
	_funnel.visible = false
	_funnel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_funnel)
	_meteor = MeshInstance3D.new()
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 4.0
	ball.height = 8.0
	var bm: StandardMaterial3D = StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(1.0, 0.7, 0.25)
	bm.emission_enabled = true
	bm.emission = Color(1.0, 0.45, 0.1)
	bm.emission_energy_multiplier = 4.0
	ball.material = bm
	_meteor.mesh = ball
	_meteor.visible = false
	add_child(_meteor)
	_flash_light = OmniLight3D.new()
	_flash_light.light_color = Color(1.0, 0.6, 0.3)
	_flash_light.omni_range = 260.0
	_flash_light.light_energy = 0.0
	add_child(_flash_light)
	_flood_mat = StandardMaterial3D.new()
	_flood_mat.albedo_color = Color(0.46, 0.34, 0.20, 0.86)
	_flood_mat.emission_enabled = true
	_flood_mat.emission = Color(0.20, 0.12, 0.05)
	_flood_mat.emission_energy_multiplier = 0.9
	_flood_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flood_mat.roughness = 0.15
	_flood_mat.metallic = 0.2
	_flood = _make_tiles(_flood_mat, 0.0)
	add_child(_flood)
	var rub: StandardMaterial3D = StandardMaterial3D.new()
	rub.albedo_color = Color(0.17, 0.14, 0.12)
	rub.roughness = 1.0
	_rubble = _make_tiles(rub, 0.5)
	add_child(_rubble)
	var hole: ShaderMaterial = ShaderMaterial.new()
	hole.shader = load("res://game/shaders/road_hole.gdshader") as Shader
	hole.set_shader_parameter("tile_m", world.terrain.tile_size)
	_holes = _make_tiles(hole, 0.0)
	_holes.name = "RoadHoles"
	add_child(_holes)
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	_barriers = _make_tiles(paint, 0.0)
	_barriers.name = "RoadBarriers"
	_barriers.multimesh.mesh = _barrier_mesh(world.terrain.tile_size)
	_barriers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_barriers)
	_fences = _make_tiles(paint, 0.0)
	_fences.name = "WreckFences"
	_fences.multimesh.mesh = _barrier_mesh(world.terrain.tile_size, [1.0] as Array[float])
	_fences.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_fences)
	_rubble_signature = -1
	_flood_signature = -1
	_last_kind = ""
	_last_phase = ""


func _make_tiles(mat: Material, thickness: float) -> MultiMeshInstance3D:
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	if thickness > 0.0:
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(world.terrain.tile_size * 0.92, thickness, world.terrain.tile_size * 0.92)
		mm.mesh = box
	else:
		var quad: PlaneMesh = PlaneMesh.new()
		quad.size = Vector2(world.terrain.tile_size, world.terrain.tile_size)
		mm.mesh = quad
	mm.instance_count = 0
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mmi


func _process(delta: float) -> void:
	if world == null:
		return
	var d: DisasterSystem = world.wide.disasters
	var ev: Dictionary = d.active_event()
	var kind: String = str(ev.get("kind", ""))
	var phase: String = str(ev.get("phase", ""))
	if kind != _last_kind or phase != _last_phase:
		_on_change(ev, kind, phase)
		_last_kind = kind
		_last_phase = phase
	_update_funnel(ev, kind, phase, delta)
	_update_meteor(delta)
	_update_shake(delta)
	_update_flood(d)
	_update_rubble(d)
	if _flash_light.light_energy > 0.0:
		_flash_light.light_energy = maxf(0.0, _flash_light.light_energy - delta * 6.0)


func _on_change(ev: Dictionary, kind: String, phase: String) -> void:
	if phase != "active":
		return
	var tile: Vector2i = ev.get("target", Vector2i.ZERO) as Vector2i
	var ground: Vector3 = world.terrain.tile_to_world(clampi(tile.x, 0, world.width - 1), clampi(tile.y, 0, world.height - 1))
	match kind:
		"earthquake":
			_shake = SHAKE_SECONDS * clampf((float(ev.get("magnitude", 5.0)) - 3.0) / 4.0, 0.4, 1.2)
		"meteor":
			_meteor.scale = Vector3.ONE * float(ev.get("radius", DisasterSystem.METEOR_RADIUS)) / DisasterSystem.METEOR_RADIUS
			_meteor_target = ground
			_meteor_t = 0.0
			_meteor.visible = true
		"tornado":
			_funnel_pos = Vector3((ev["pos"] as Vector2).x * world.terrain.tile_size, ground.y, (ev["pos"] as Vector2).y * world.terrain.tile_size)


func _update_funnel(ev: Dictionary, kind: String, phase: String, delta: float) -> void:
	var on: bool = kind == "tornado" and phase == "active"
	_funnel.visible = on
	if not on:
		return
	var p: Vector2 = ev["pos"] as Vector2
	var ts: float = world.terrain.tile_size
	var goal: Vector3 = Vector3(p.x * ts, 0.0, p.y * ts)
	var tx: int = clampi(roundi(p.x), 0, world.width - 1)
	var ty: int = clampi(roundi(p.y), 0, world.height - 1)
	goal.y = maxf(world.terrain.get_tile_height(tx, ty), world.terrain.sea_level)
	_funnel_pos = _funnel_pos.lerp(goal, clampf(delta * 3.0, 0.0, 1.0))
	_funnel.position = _funnel_pos + Vector3(0.0, 60.0, 0.0)
	_funnel.rotation.y += delta * 3.0


func _update_meteor(delta: float) -> void:
	if _meteor_t < 0.0:
		return
	_meteor_t += delta
	var k: float = clampf(_meteor_t / 1.6, 0.0, 1.0)
	var start: Vector3 = _meteor_target + Vector3(-420.0, 520.0, -160.0)
	_meteor.position = start.lerp(_meteor_target, k * k)
	if k >= 1.0:
		_meteor.visible = false
		_meteor_t = -1.0
		_flash_light.position = _meteor_target + Vector3(0.0, 30.0, 0.0)
		_flash_light.light_energy = 14.0
		_shake = 1.6


func _update_shake(delta: float) -> void:
	if camera_rig == null or camera_rig.camera == null:
		return
	if _shake > 0.0:
		_shake -= delta
		# The shake is the same few pixels at every zoom: metres per pixel on the ground, times about 6 pixels.
		var cam: Camera3D = camera_rig.camera
		var mpp: float = camera_rig.camera_distance() * 2.0 * tan(deg_to_rad(cam.fov * 0.5)) / maxf(1.0, get_viewport().get_visible_rect().size.y)
		var amp: float = clampf(_shake, 0.0, 1.5) * 4.0 * mpp
		camera_rig.camera.h_offset = randf_range(-amp, amp)
		camera_rig.camera.v_offset = randf_range(-amp, amp)
	elif camera_rig.camera.h_offset != 0.0 or camera_rig.camera.v_offset != 0.0:
		camera_rig.camera.h_offset = 0.0
		camera_rig.camera.v_offset = 0.0


func _update_flood(d: DisasterSystem) -> void:
	var sig: int = hash([d.flood_level, d.flood_tiles.size()])
	if sig == _flood_signature:
		return
	_flood_signature = sig
	var mm: MultiMesh = _flood.multimesh
	if d.flood_tiles.size() != world.width * world.height or d.flood_level <= 0.0:
		mm.instance_count = 0
		return
	var tiles: Array[Vector2i] = []
	for i: int in range(d.flood_tiles.size()):
		if d.flood_tiles[i] != 0:
			tiles.append(Vector2i(i % world.width, i / world.width))
	mm.instance_count = tiles.size()
	var y: float = world.terrain.sea_level + d.flood_level + 0.35
	var ts: float = world.terrain.tile_size
	for i: int in range(tiles.size()):
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3((float(tiles[i].x) + 0.5) * ts, y, (float(tiles[i].y) + 0.5) * ts)))


func _update_rubble(d: DisasterSystem) -> void:
	var sig: int = d.rubble.size() * 7919 + d.repairs.jobs.size() * 104729 + (world.tick_count / 4)
	if sig == _rubble_signature:
		return
	_rubble_signature = sig
	var mm: MultiMesh = _rubble.multimesh
	var broken: Dictionary = _update_holes(d)
	_update_fences()
	# A mended road is clean, and a broken one shows its hole.
	var tiles: Array = d.rubble.keys().filter(func(t: Vector2i) -> bool: return not broken.has(t) and not world.road_graph.has_road(t))
	var n: int = mini(tiles.size(), 2500)
	mm.instance_count = n
	for i: int in range(n):
		var t: Vector2i = tiles[i] as Vector2i
		var c: Vector3 = world.terrain.tile_to_world(t.x, t.y)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float((t.x * 31 + t.y * 17) % 7)), Vector3(c.x, c.y + 0.25, c.z)))


## The same barriers all round every building that a disaster has wrecked, public or private, until it is mended.
func _update_fences() -> void:
	var lots: Array[Dictionary] = []
	for b: Dictionary in world.buildings.values():
		if b.get("damaged", false):
			lots.append(b)
	for list: Dictionary in [world.services.service_buildings, world.utilities.utility_buildings]:
		for b: Dictionary in list.values():
			if b.get("broken", false):
				lots.append(b)
	var places: Array[Transform3D] = []
	var ts: float = world.terrain.tile_size
	for b: Dictionary in lots:
		var o: Vector2i = b["origin"] as Vector2i
		var sz: Vector2i = b.get("size", Vector2i.ONE) as Vector2i
		for y: int in range(o.y, o.y + sz.y):
			for x: int in range(o.x, o.x + sz.x):
				# Which way round the barrier stands for each side of the plot: east, north, west, south.
				var sides: Array[bool] = [x == o.x + sz.x - 1, y == o.y, x == o.x, y == o.y + sz.y - 1]
				for side: int in range(4):
					if sides[side] and places.size() < MAX_FENCES:
						var c: Vector3 = world.terrain.tile_to_world(x, y)
						places.append(Transform3D(Basis(Vector3.UP, PI * 0.5 * float(side)), Vector3(c.x, maxf(c.y, world.terrain.sea_level) + 0.1, c.z)))
	_fences.multimesh.instance_count = places.size()
	for i: int in range(places.size()):
		_fences.multimesh.set_instance_transform(i, places[i])


## A hole with barriers at both ends for every road that waits for the crews. Returns their tiles.
func _update_holes(d: DisasterSystem) -> Dictionary:
	var broken: Dictionary = {}
	for job: Dictionary in d.repairs.jobs:
		if str(job["what"]) == "road" and not world.road_graph.has_road(job["tile"] as Vector2i):
			broken[job["tile"] as Vector2i] = true
	_holes.multimesh.instance_count = broken.size()
	_barriers.multimesh.instance_count = broken.size()
	var i: int = 0
	for t: Vector2i in broken.keys():
		var c: Vector3 = world.terrain.tile_to_world(t.x, t.y)
		var ts: float = world.terrain.tile_size
		var east: float = world.terrain.get_tile_height(mini(t.x + 1, world.width - 1), t.y) - world.terrain.get_tile_height(maxi(t.x - 1, 0), t.y)
		var south: float = world.terrain.get_tile_height(t.x, mini(t.y + 1, world.height - 1)) - world.terrain.get_tile_height(t.x, maxi(t.y - 1, 0))
		var up: Vector3 = Vector3(-east, 2.0 * ts, -south).normalized()
		# Along the road: towards the neighbours that still have one, or are broken too.
		var along: Vector3 = Vector3.BACK
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT] as Array[Vector2i]:
			if broken.has(t + side) or world.road_graph.has_road(t + side):
				along = Vector3.RIGHT
		along = (along - up * along.dot(up)).normalized()
		var at: Transform3D = Transform3D(Basis(along, up, along.cross(up)), Vector3(c.x, maxf(c.y, world.terrain.sea_level) + 0.2, c.z))
		_holes.multimesh.set_instance_transform(i, at)
		_barriers.multimesh.set_instance_transform(i, at)
		i += 1
	return broken


## Two red and white barriers across the road, one at each end of a tile, with an amber lamp on each post.
static func _barrier_mesh(ts: float, ends: Array[float] = [-1.0, 1.0]) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var part: Callable = func(at: Vector3, size: Vector3, colour: Color) -> void:
		var box: BoxMesh = BoxMesh.new()
		box.size = size
		var arrays: Array = box.get_mesh_arrays()
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
		for k: int in (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array):
			st.set_color(colour)
			st.set_normal(normals[k])
			st.add_vertex(points[k] + at)
	for end: float in ends:
		var x: float = end * ts * 0.45
		for piece: int in range(6):
			part.call(Vector3(x, 1.0, (float(piece) - 2.5) * ts * 0.11), Vector3(0.10, 0.34, ts * 0.11), Color(0.85, 0.16, 0.12) if piece % 2 == 0 else Color(0.94, 0.94, 0.92))
		for z: float in [-1.0, 1.0] as Array[float]:
			part.call(Vector3(x, 0.6, z * ts * 0.28), Vector3(0.12, 1.2, 0.12), Color(0.30, 0.31, 0.33))
			part.call(Vector3(x, 1.32, z * ts * 0.28), Vector3(0.24, 0.24, 0.24), Color(1.0, 0.62, 0.10))
	return st.commit()
