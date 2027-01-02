class_name GoodsView
extends Node3D
## Goods on the move: cargo ships sail between each seaport and the sea beyond the map, and freight trains run on railways
## that reach a neighbour. Trucks are the traffic's own. Stand-in shapes; the looks belong to the art pass.

const SHIP_SPEED: float = 9.0 # metres a second
const TRAIN_SPEED: float = 22.0
const WAGONS: int = 6
const WAGON_GAP: float = 9.0

var sim_world: SimWorld
var transit_view: TransitView
var _ships: MultiMeshInstance3D
var _wagons: MultiMeshInstance3D
var _ship_paths: Array[PackedVector3Array] = []
var _train_paths: Array[PackedVector3Array] = []
var _time: float = 0.0
var _look: float = 0.0


func setup(p_world: SimWorld, p_transit: TransitView) -> void:
	sim_world = p_world
	transit_view = p_transit
	if _ships == null:
		_ships = _make("CargoShips", _box(Vector3(7.0, 4.0, 26.0), Color(0.55, 0.22, 0.18)))
		_wagons = _make("FreightTrains", _box(Vector3(2.8, 2.6, 8.0), Color(0.45, 0.32, 0.22)))
	_ship_paths.clear()
	_train_paths.clear()
	_look = 0.0


## Game speed for everything that moves: 0 while paused. Set by main.gd.
static var speed: float = 1.0

func _process(delta_real: float) -> void:
	if sim_world == null:
		return
	var delta: float = delta_real * speed
	_look -= delta
	if _look <= 0.0:
		_look = 3.0
		refresh()
	_time += delta
	_place(_ships, _ship_paths, 1, SHIP_SPEED)
	_place(_wagons, _train_paths, WAGONS, TRAIN_SPEED)


## Works out where ships can sail and which railways carry freight.
func refresh() -> void:
	if _ship_paths.size() != sim_world.services.count_built("seaport"):
		_ship_paths = _sea_routes()
	_train_paths.clear()
	for id_v: Variant in sim_world.transit.lines_next_door(sim_world):
		if str((sim_world.transit.lines[id_v] as Dictionary)["mode"]) == "train" and transit_view != null:
			var pts: PackedVector3Array = transit_view.route_points(int(id_v))
			if pts.size() >= 2:
				_train_paths.append(pts)


func ship_count() -> int:
	return _ship_paths.size()


## From the water at each seaport to the nearest water on the edge of the map. A port with no way to sea gets no ship.
func _sea_routes() -> Array[PackedVector3Array]:
	var out: Array[PackedVector3Array] = []
	var t: TerrainMap = sim_world.terrain
	var w: int = sim_world.width
	var h: int = sim_world.height
	for s_v: Variant in sim_world.services.service_buildings.values():
		var s: Dictionary = s_v as Dictionary
		if str(s["def_id"]) != "seaport":
			continue
		var from: Dictionary = {} # tile -> the tile before it
		var queue: Array[Vector2i] = []
		var around: Rect2i = Rect2i(s["origin"] as Vector2i, s["size"] as Vector2i).grow(3)
		for y: int in range(around.position.y, around.end.y):
			for x: int in range(around.position.x, around.end.x):
				if t.is_water_tile(x, y):
					from[Vector2i(x, y)] = Vector2i(x, y)
					queue.append(Vector2i(x, y))
		var head: int = 0
		var path: PackedVector3Array = PackedVector3Array()
		while head < queue.size():
			var at: Vector2i = queue[head]
			head += 1
			if at.x == 0 or at.y == 0 or at.x == w - 1 or at.y == h - 1:
				while true:
					var p: Vector3 = t.tile_to_world(at.x, at.y)
					path.append(Vector3(p.x, t.sea_level, p.z))
					if from[at] == at:
						break
					at = from[at]
				break
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var n: Vector2i = at + d
				if not from.has(n) and t.is_water_tile(n.x, n.y):
					from[n] = at
					queue.append(n)
		if path.size() >= 2:
			out.append(path)
	return out


## Each vehicle goes to the end of its path and back again, the cars of a train one behind another.
func _place(mmi: MultiMeshInstance3D, paths: Array[PackedVector3Array], cars: int, speed: float) -> void:
	var mm: MultiMesh = mmi.multimesh
	if mm.instance_count != paths.size() * cars:
		mm.instance_count = paths.size() * cars
	var i: int = 0
	for path: PackedVector3Array in paths:
		var total: float = 0.0
		for k: int in range(1, path.size()):
			total += path[k].distance_to(path[k - 1])
		var run: float = maxf(1.0, total - float(cars - 1) * WAGON_GAP)
		var along: float = fposmod(_time * speed, run * 2.0)
		var out_bound: bool = along < run
		if not out_bound:
			along = run * 2.0 - along
		for c: int in range(cars):
			mm.set_instance_transform(i, _at(path, along + float(c) * WAGON_GAP, 1.0 if out_bound else -1.0))
			i += 1


static func _at(path: PackedVector3Array, distance: float, way: float) -> Transform3D:
	var left: float = distance
	for k: int in range(1, path.size()):
		var leg: Vector3 = path[k] - path[k - 1]
		var length: float = leg.length()
		if length > 0.01 and (left <= length or k == path.size() - 1):
			var dir: Vector3 = leg / length
			var face: Vector3 = Vector3(dir.x, 0.0, dir.z)
			var basis: Basis = Basis.looking_at(face * way, Vector3.UP) if face.length() > 0.01 else Basis.IDENTITY
			return Transform3D(basis, path[k - 1] + dir * minf(left, length) + Vector3.UP * 1.6)
		left -= length
	return Transform3D(Basis.IDENTITY, path[0])


func _make(n: String, mesh: Mesh) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = n
	mmi.multimesh = mm
	ViewScale.set_range(mmi, 0.0, 2500.0)
	add_child(mmi)
	return mmi


func _box(size: Vector3, color: Color) -> Mesh:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	box.material = mat
	return box
