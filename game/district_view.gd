class_name DistrictView
extends Node3D
## Colours painted districts on the ground and writes their names on the map.

const COLOR_ALPHA: float = 0.30

var world: SimWorld
var overlay_on: bool = false
var _mmi: MultiMeshInstance3D
var _labels: Node3D
var _dirty: bool = true
var _cooldown: float = 0.0


func setup(p_world: SimWorld) -> void:
	world = p_world
	for c: Node in get_children():
		c.queue_free()
	_mmi = MultiMeshInstance3D.new()
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var quad: PlaneMesh = PlaneMesh.new()
	quad.size = Vector2(world.terrain.tile_size, world.terrain.tile_size)
	mm.mesh = quad
	_mmi.multimesh = mm
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	_mmi.material_override = mat
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mmi)
	_labels = Node3D.new()
	add_child(_labels)
	world.wide.districts.districts_changed.connect(func() -> void: _dirty = true)
	_dirty = true


func set_overlay(on: bool) -> void:
	overlay_on = on
	_dirty = true


func _process(delta: float) -> void:
	_cooldown -= delta
	if _dirty and _cooldown <= 0.0 and world != null:
		_cooldown = 0.25
		_dirty = false
		_rebuild()


func _rebuild() -> void:
	var d: DistrictsSystem = world.wide.districts
	var bytes: PackedByteArray = d.layer.raw_bytes()
	var mm: MultiMesh = _mmi.multimesh
	var tiles: PackedInt32Array = PackedInt32Array()
	if overlay_on:
		for i: int in range(bytes.size()):
			if bytes[i] != 0:
				tiles.append(i)
	mm.instance_count = tiles.size()
	var colors: Dictionary = {}
	for id_v: Variant in d.districts.keys():
		var c: Color = Color.from_string(str((d.districts[id_v] as Dictionary)["color"]), Color.WHITE)
		c.a = COLOR_ALPHA
		colors[int(id_v)] = c
	for k: int in range(tiles.size()):
		var i: int = tiles[k]
		var x: int = i % world.width
		var y: int = i / world.width
		var pos: Vector3 = world.terrain.tile_to_world(x, y)
		pos.y = maxf(pos.y, world.terrain.sea_level) + 0.3
		mm.set_instance_transform(k, Transform3D(Basis.IDENTITY, pos))
		mm.set_instance_color(k, colors.get(int(bytes[i]), Color(1, 1, 1, 0.2)) as Color)
	for c: Node in _labels.get_children():
		c.queue_free()
	for id_v: Variant in d.districts.keys():
		var t: Vector2i = d.label_tile(int(id_v))
		if t.x < 0:
			continue
		var l: Label3D = Label3D.new()
		l.text = str((d.districts[id_v] as Dictionary)["name"])
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.fixed_size = true
		l.pixel_size = 0.0011
		l.font_size = 34
		l.outline_size = 10
		l.modulate = Color.from_string(str((d.districts[id_v] as Dictionary)["color"]), Color.WHITE).lightened(0.35)
		l.outline_modulate = Color(0.04, 0.06, 0.08, 0.95)
		var p: Vector3 = world.terrain.tile_to_world(t.x, t.y)
		l.position = Vector3(p.x, maxf(p.y, world.terrain.sea_level) + 30.0, p.z)
		_labels.add_child(l)
