class_name CityMap
extends CanvasLayer
## The small map of the whole city at the bottom left. The white frame is what the camera sees. Click or drag to go there.

const SIDE: float = 8.0
const FRAME: float = 3.0
const MAP_SIZE: Vector2 = Vector2(144, 130)
## The "Map views" button sits between the frame and the map.
const HEAD: float = 30.0
const ROAD: Color = Color("1d2226")
const LAND: Color = Color("66755a")
const WATER: Color = Color("2c5873")
const PUBLIC: Color = Color("e9eef0")
## At most this many times a second the white frame is worked out again.
const VIEW_SECONDS: float = 0.1

var _world: SimWorld
var _rig: CameraRig
var _image: Image
var _texture: ImageTexture
var _picture: MapPicture
## Rows still to be painted. The picture is made a few rows at a time, so it never stops the game.
var _row: int = -1
var _again: bool = false
var _view_wait: float = 0.0


func setup(p_world: SimWorld, p_rig: CameraRig) -> void:
	# A map still being painted for the last city starts again from the top.
	_row = -1
	_again = false
	_world = p_world
	_rig = p_rig
	_build_ui()
	_image = Image.create(_world.width, _world.height, false, Image.FORMAT_RGB8)
	_image.fill(LAND)
	_texture = ImageTexture.create_from_image(_image)
	_picture.texture = _texture
	_world.road_tiles_changed.connect(func(_tiles: Array[Vector2i]) -> void: refresh())
	_world.zones_changed.connect(func(_rect: Rect2i) -> void: refresh())
	_world.services_changed.connect(refresh)
	_world.utilities_changed.connect(refresh)
	_world.month_passed.connect(func(_month: int, _tick: int) -> void: refresh())
	_world.wide.terrain_changed.connect(func(_rect: Rect2i) -> void: refresh())
	refresh()


## Paints the map again, a few rows in each frame.
func refresh() -> void:
	if _row < 0:
		_row = 0
	else:
		_again = true


func is_painting() -> bool:
	return _row >= 0


func _process(delta: float) -> void:
	if _world == null or not visible:
		return
	if _row >= 0 and FrameShare.claim():
		var stop: int = FrameShare.deadline()
		while _row < _world.height and Time.get_ticks_usec() < stop:
			_paint_row(_row)
			_row += 1
		if _row >= _world.height:
			_paint_public_buildings()
			_texture.update(_image)
			_picture.queue_redraw()
			_row = 0 if _again else -1
			_again = false
	_view_wait -= delta
	if _view_wait <= 0.0:
		_view_wait = VIEW_SECONDS
		_picture.set_view(seen_corners())


func _paint_row(y: int) -> void:
	for x: int in range(_world.width):
		_image.set_pixel(x, y, tile_color(_world, Vector2i(x, y)))


static func tile_color(world: SimWorld, tile: Vector2i) -> Color:
	if world.road_graph.has_road(tile):
		return ROAD
	var color: Color = Color.TRANSPARENT
	match Zones.category_of(int(world.zone_layer.get_value(tile.x, tile.y))):
		Zones.Category.RESIDENTIAL:
			color = UiTheme.RESIDENTIAL
		Zones.Category.COMMERCIAL:
			color = UiTheme.COMMERCIAL
		Zones.Category.INDUSTRIAL:
			color = UiTheme.INDUSTRIAL
	if color.a > 0.0:
		return color
	if world.terrain.is_water_tile(tile.x, tile.y):
		return WATER
	return LAND.lightened(clampf(world.terrain.get_tile_height(tile.x, tile.y) / 160.0, 0.0, 0.35))


func _paint_public_buildings() -> void:
	for group: Dictionary in [_world.services.service_buildings, _world.utilities.utility_buildings] as Array[Dictionary]:
		for b_v: Variant in group.values():
			var area: Rect2i = Rect2i((b_v as Dictionary)["origin"] as Vector2i, (b_v as Dictionary)["size"] as Vector2i)
			_image.fill_rect(area.intersection(Rect2i(0, 0, _world.width, _world.height)), PUBLIC)


## The four corners of the screen on the ground, as shares of the map (0 to 1).
func seen_corners() -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	if _rig == null or _rig.camera == null or not _rig.camera.is_inside_tree():
		return out
	var cam: Camera3D = _rig.camera
	var screen: Vector2 = cam.get_viewport().get_visible_rect().size
	var ground: float = _rig.position.y
	var land: Vector2 = Vector2(_world.width, _world.height) * _world.terrain.tile_size
	for corner: Vector2 in [Vector2.ZERO, Vector2(screen.x, 0), screen, Vector2(0, screen.y)] as Array[Vector2]:
		var from: Vector3 = cam.project_ray_origin(corner)
		var dir: Vector3 = cam.project_ray_normal(corner)
		# Near the horizon a corner never meets the ground, so it is taken from far away instead.
		var reach: float = (ground - from.y) / dir.y if dir.y < -0.02 else 4000.0
		var hit: Vector3 = from + dir * minf(reach, 4000.0)
		out.append(Vector2(hit.x, hit.z) / land)
	return out


func _go_to(share: Vector2) -> void:
	var tile: Vector2i = Vector2i((share.clamp(Vector2.ZERO, Vector2(0.999, 0.999)) * Vector2(_world.width, _world.height)).floor())
	_rig.look_at_point(_world.terrain.tile_to_world(tile.x, tile.y))


func _build_ui() -> void:
	if _picture != null:
		return
	layer = 2
	var panel: PanelContainer = PanelContainer.new()
	var back: StyleBoxFlat = UiTheme.window_box(0)
	back.set_content_margin_all(FRAME)
	panel.add_theme_stylebox_override("panel", back)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	panel.offset_left = SIDE
	panel.offset_right = SIDE + MAP_SIZE.x + FRAME * 2.0
	panel.offset_bottom = -SIDE
	panel.offset_top = -SIDE - MAP_SIZE.y - FRAME * 2.0 - HEAD
	add_child(panel)
	_picture = MapPicture.new()
	_picture.custom_minimum_size = MAP_SIZE
	_picture.size_flags_vertical = Control.SIZE_SHRINK_END
	_picture.clip_contents = true
	_picture.tooltip_text = "Click to go there"
	_picture.picked.connect(_go_to)
	panel.add_child(_picture)


class MapPicture extends Control:
	signal picked(share: Vector2)

	var texture: Texture2D
	var _view: PackedVector2Array = PackedVector2Array()

	func set_view(corners: PackedVector2Array) -> void:
		if corners != _view:
			_view = corners
			queue_redraw()

	func _draw() -> void:
		if texture != null:
			draw_texture_rect(texture, Rect2(Vector2.ZERO, size), false)
		if _view.size() == 4:
			var line: PackedVector2Array = PackedVector2Array()
			for p: Vector2 in _view:
				line.append(p * size)
			line.append(line[0])
			draw_polyline(line, Color.WHITE, 1.6, true)

	func _gui_input(event: InputEvent) -> void:
		var button: InputEventMouseButton = event as InputEventMouseButton
		var move: InputEventMouseMotion = event as InputEventMouseMotion
		if (button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT) or (move != null and move.button_mask & MOUSE_BUTTON_MASK_LEFT):
			picked.emit((event as InputEventMouse).position / size)
			accept_event()
