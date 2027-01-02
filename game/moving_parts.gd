class_name MovingParts
extends Node3D
## The moving pieces of animated models (turbine blades, doors, hoists), drawn beside the still body of the building.
## One MultiMesh per piece for all buildings of a model. Only buildings near the camera are moved, a few times a second;
## the further ones of those at half that rate. The frames are worked out once, when the model loads (OwnerModels).

const STEP: float = 1.0 / 15.0
## Never more than this many buildings of one model are moved in a step: the rest hold their pose.
const MAX_MOVING: int = 60

## Follows the game's speed: 0 stops everything when paused. Set by the main scene.
static var speed: float = 1.0
## Off on the Low graphics setting (set by GraphicsApplier): everything holds still.
static var allowed: bool = true

## Buildings further than this from the camera (as for a normal lens, see ViewScale) hold still.
var reach_m: float = 48.0
## Plays through once and stays in the last pose (a wall falling) instead of going round and round.
var once: bool = false

var _parts: Array = [] # [{"frames": Array[Transform3D], "mm": MultiMesh}]
var _mmis: Array[MultiMeshInstance3D] = []
var _bases: Array[Transform3D] = []
var _length: float = 1.0
var _time: float = 0.0
var _wait: float = 0.0
var _odd: bool = false


func setup(motion: Dictionary, node_name: String, use_colors: bool) -> void:
	name = node_name
	_length = maxf(0.1, float(motion["length"]))
	for part_v: Variant in motion["parts"] as Array:
		var part: Dictionary = part_v as Dictionary
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = use_colors
		mm.mesh = part["mesh"] as Mesh
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		_mmis.append(mmi)
		_parts.append({"frames": part["frames"], "mm": mm})


func meshes() -> Array[MultiMeshInstance3D]:
	return _mmis


## Where the buildings stand now (the same transforms as their still bodies).
func set_buildings(xforms: Array[Transform3D], colors: PackedColorArray = PackedColorArray()) -> void:
	_bases = xforms.duplicate()
	for part_v: Variant in _parts:
		var mm: MultiMesh = (part_v as Dictionary)["mm"] as MultiMesh
		if mm.instance_count < xforms.size():
			mm.instance_count = xforms.size()
		mm.visible_instance_count = xforms.size()
	for i: int in range(xforms.size()):
		_pose(i)
		if not colors.is_empty():
			for part_v: Variant in _parts:
				((part_v as Dictionary)["mm"] as MultiMesh).set_instance_color(i, colors[i])
	visible = not xforms.is_empty()


func _pose(i: int) -> void:
	var base: Transform3D = _bases[i]
	# Neighbours do not move in step with each other.
	var phase: float = fposmod(base.origin.x * 0.37 + base.origin.z * 0.61, _length)
	var at: float = clampf(_time / _length, 0.0, 0.999) if once else fposmod(_time + phase, _length) / _length
	for part_v: Variant in _parts:
		var part: Dictionary = part_v as Dictionary
		var frames: Array = part["frames"] as Array
		var f: int = mini(int(at * frames.size()), frames.size() - 1)
		(part["mm"] as MultiMesh).set_instance_transform(i, base * (frames[f] as Transform3D))


func _process(delta: float) -> void:
	_time += delta * minf(speed, 2.0)
	_wait += delta
	if _wait < STEP or not allowed or speed <= 0.0 or _bases.is_empty() or not is_visible_in_tree():
		return
	_wait = 0.0
	_odd = not _odd
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var reach: float = reach_m * maxf(ViewScale.factor, 0.05)
	var moved: int = 0
	for i: int in range(_bases.size()):
		var d: float = cam.global_position.distance_to(_bases[i].origin)
		if d > reach or (d > reach * 0.5 and _odd):
			continue
		_pose(i)
		moved += 1
		if moved >= MAX_MOVING:
			return
