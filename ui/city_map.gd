class_name CityMap
extends CanvasLayer
## Daylight bottom-left Map button and pop-up small map of the whole city.
## Click or drag inside the open map to jump the camera there.

const SIDE: float = 14.0
const FRAME: float = 8.0
const MAP_SIZE: Vector2 = Vector2(180, 160)
const HEAD: float = 0.0
const ROAD: Color = Color("1d2226")
const LAND: Color = Color("66755a")
const WATER: Color = Color("2c5873")
const PUBLIC: Color = Color("e9eef0")
const VIEW_SECONDS: float = 0.1

signal time_mode_requested(mode: String)

var _world: SimWorld
var _rig: CameraRig
var _image: Image
var _texture: ImageTexture
var _picture: MapPicture
var _map_panel: PanelContainer
var _button_panel: PanelContainer
var _round: bool = false
var _map_btn: Button
var _row: int = -1
var _again: bool = false
var _view_wait: float = 0.0
var _overlay: InfoViewOverlay
var _mode: InfoViewOverlay.ViewMode = InfoViewOverlay.ViewMode.NONE
var _views: OptionButton
var _legend: Label
var _legend_key: VBoxContainer
var _time_buttons: Dictionary = {}
var _time_mode: String = "cycle"


func setup(p_world: SimWorld, p_rig: CameraRig, p_overlay: InfoViewOverlay = null) -> void:
	_row = -1
	_again = false
	_world = p_world
	_rig = p_rig
	if _overlay != null and _overlay.mode_changed.is_connected(_set_mode):
		_overlay.mode_changed.disconnect(_set_mode)
	_overlay = p_overlay
	_build_ui()
	if _overlay != null:
		_overlay.mode_changed.connect(_set_mode)
	_set_mode(_overlay.current_mode if _overlay != null else InfoViewOverlay.ViewMode.NONE)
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


## Both the large overlay and the small map use the same simulation colours.
func _select_view(index: int) -> void:
	var mode: InfoViewOverlay.ViewMode = _views.get_item_id(index) as InfoViewOverlay.ViewMode
	if _overlay != null:
		_overlay.set_mode(mode)
	else:
		_set_mode(mode)


func _set_mode(mode: InfoViewOverlay.ViewMode) -> void:
	_mode = mode
	if _views == null:
		return
	for i: int in range(_views.item_count):
		if _views.get_item_id(i) == int(mode):
			_views.select(i)
			break
	var view: Dictionary = InfoViewBar.VIEWS[_views.selected]
	_map_btn.tooltip_text = "Map views: " + str(view["label"])
	_legend.text = str(view["text"]) if mode != InfoViewOverlay.ViewMode.NONE else "Click or drag the map to move the camera."
	for child: Node in _legend_key.get_children():
		_legend_key.remove_child(child)
		child.queue_free()
	for entry: Array in view.get("key", []):
		var row: HBoxContainer = HBoxContainer.new()
		var swatch: ColorRect = ColorRect.new()
		swatch.color = Color(entry[0] as Color, 1.0)
		swatch.custom_minimum_size = Vector2(12, 12)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(swatch)
		row.add_child(UiTheme.label(str(entry[1]), UiTheme.FONT_SMALL))
		_legend_key.add_child(row)
	# Never publish a texture with rows from two different views.
	_row = 0
	_again = false


func set_time_mode(mode: String) -> void:
	_time_mode = mode
	for key: String in _time_buttons:
		(_time_buttons[key] as Button).set_pressed_no_signal(key == mode or (key == "noon" and mode in ["morning", "sunset"]))


func _choose_time(mode: String) -> void:
	set_time_mode(mode)
	time_mode_requested.emit(mode)


func refresh() -> void:
	if _row < 0:
		_row = 0
	else:
		_again = true


func is_painting() -> bool:
	return _row >= 0


func is_map_open() -> bool:
	return _map_panel != null and _map_panel.visible


## Keep the map clear of the rail and its open drawer, without moving its bottom button.
func set_build_dock(right: bool, drawer_open: bool) -> void:
	if _map_panel == null:
		return
	var edge: float = UiTheme.SCREEN_EDGE
	var away: float = edge
	if not right:
		away += BottomToolbar.RAIL_WIDTH + BottomToolbar.DOCK_GAP
		if drawer_open:
			away += BottomToolbar.DRAWER_WIDTH + BottomToolbar.DOCK_GAP
	var width: float = maxf(_map_panel.size.x, _map_panel.get_combined_minimum_size().x)
	_map_panel.offset_left = away
	_map_panel.offset_right = away + width


func get_window_control() -> Control:
	return _map_panel


func close() -> void:
	if _map_panel != null:
		_map_panel.hide()
		_paint_button()


func toggle_map() -> void:
	if _map_panel == null:
		return
	_map_panel.visible = not _map_panel.visible
	_paint_button()


func _process(delta: float) -> void:
	if _world == null or not visible:
		return
	if _row >= 0 and FrameShare.claim():
		var stop: int = FrameShare.deadline()
		while _row < _world.height and Time.get_ticks_usec() < stop:
			_paint_row(_row)
			_row += 1
		if _row >= _world.height:
			if _mode == InfoViewOverlay.ViewMode.NONE:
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
		_image.set_pixel(x, y, view_color(_world, Vector2i(x, y), _mode))


static func view_color(world: SimWorld, tile: Vector2i, mode: InfoViewOverlay.ViewMode) -> Color:
	if mode == InfoViewOverlay.ViewMode.NONE:
		return tile_color(world, tile)
	if mode == InfoViewOverlay.ViewMode.ZONES:
		var z: int = int(world.zone_layer.get_value(tile.x, tile.y))
		if z != Zones.Type.NONE:
			if int(world.utilities.power_layer.get_value(tile.x, tile.y)) == 0:
				return Color(InfoViewOverlay.MISSING, 1.0)
			match Zones.category_of(z):
				Zones.Category.RESIDENTIAL: return UiTheme.LIGHT_HOME
				Zones.Category.COMMERCIAL: return UiTheme.LIGHT_SHOP
				Zones.Category.INDUSTRIAL: return UiTheme.LIGHT_IND
		return tile_color(world, tile)
	var data: Color = InfoViewOverlay.color_for_mode(mode, world, tile.x, tile.y)
	return Color(data, 1.0) if data.a > 0.0 else tile_color(world, tile).darkened(0.65)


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


## A small, real top-down map of the saved city, independent of the selected
## information overlay or camera. Keep the save header small on large maps.
static func save_thumbnail(world: SimWorld) -> PackedByteArray:
	var width: int = mini(world.width, 128)
	var height: int = mini(world.height, 128)
	var image: Image = Image.create(width, height, false, Image.FORMAT_RGB8)
	for y: int in range(height):
		for x: int in range(width):
			var tile: Vector2i = Vector2i(x * world.width / width, y * world.height / height)
			image.set_pixel(x, y, tile_color(world, tile))
	for group: Dictionary in [world.services.service_buildings, world.utilities.utility_buildings] as Array[Dictionary]:
		for building: Variant in group.values():
			var b: Dictionary = building
			var start: Vector2 = Vector2(b["origin"]) * Vector2(width, height) / Vector2(world.width, world.height)
			var end: Vector2 = (Vector2(b["origin"]) + Vector2(b["size"])) * Vector2(width, height) / Vector2(world.width, world.height)
			image.fill_rect(Rect2i(Vector2i(start.floor()), Vector2i(end.ceil() - start.floor())).intersection(Rect2i(0, 0, width, height)), PUBLIC)
	return image.save_png_to_buffer()


func _paint_public_buildings() -> void:
	for group: Dictionary in [_world.services.service_buildings, _world.utilities.utility_buildings] as Array[Dictionary]:
		for b_v: Variant in group.values():
			var area: Rect2i = Rect2i((b_v as Dictionary)["origin"] as Vector2i, (b_v as Dictionary)["size"] as Vector2i)
			_image.fill_rect(area.intersection(Rect2i(0, 0, _world.width, _world.height)), PUBLIC)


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
		var reach: float = (ground - from.y) / dir.y if dir.y < -0.02 else 4000.0
		var hit: Vector3 = from + dir * minf(reach, 4000.0)
		out.append(Vector2(hit.x, hit.z) / land)
	return out


func _go_to(share: Vector2) -> void:
	var tile: Vector2i = Vector2i((share.clamp(Vector2.ZERO, Vector2(0.999, 0.999)) * Vector2(_world.width, _world.height)).floor())
	_rig.look_at_point(_world.terrain.tile_to_world(tile.x, tile.y))


func _paint_button() -> void:
	if _map_btn == null:
		return
	var on: bool = is_map_open()
	_map_btn.set_pressed_no_signal(on)
	_map_btn.add_theme_stylebox_override("normal", UiTheme.hud_selection() if on else UiTheme.box(UiTheme.CLEAR, UiTheme.RADIUS_BUTTON, 0))
	_map_btn.add_theme_stylebox_override("pressed", UiTheme.hud_selection())
	_map_btn.add_theme_stylebox_override("hover_pressed", UiTheme.hud_selection(true))
	_map_btn.add_theme_stylebox_override("hover", UiTheme.hud_selection(true) if on else UiTheme.box(UiTheme.HOVER, UiTheme.RADIUS_BUTTON, 0))
	var col: VBoxContainer = _map_btn.get_child(0) as VBoxContainer
	(col.get_child(0) as ToolIcon).set_tint(UiTheme.ACCENT if on else UiTheme.TEXT)
	(col.get_child(1) as Label).add_theme_color_override("font_color", UiTheme.ACCENT if on else UiTheme.TEXT)
	if _round:
		make_round()


func _restyle() -> void:
	if _button_panel == null:
		return
	_button_panel.theme = UiTheme.get_theme()
	_map_panel.theme = UiTheme.get_theme()
	_paint_button()


## The wheel look: Map is a small round bubble.
func make_round() -> void:
	if _map_btn == null:
		return
	if not _round:
		_round = true
		_button_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		var frost: Node = _button_panel.get_node_or_null("FrostBacking")
		if frost != null:
			(frost as CanvasItem).visible = false
		for child: Node in _map_btn.get_children():
			if child is VBoxContainer:
				(child as CanvasItem).visible = false
		UiTheme.add_listener(make_round)
	WheelStyle.round_button(_map_btn, 54.0, WheelStyle.ground(0.94), WheelStyle.wash(0.2))
	WheelStyle.round_face(_map_btn, "views", "Map", WheelStyle.ink(), 22.0, 11)


func set_button_hidden(hidden: bool) -> void:
	if _button_panel != null:
		_button_panel.modulate.a = 0.0 if hidden else 1.0
		_map_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE if hidden else Control.MOUSE_FILTER_STOP


func _build_ui() -> void:
	if _picture != null:
		return
	layer = 2
	var edge: float = UiTheme.SCREEN_EDGE

	# Floating "Map" button at bottom left (matches Daylight mockup).
	var btn_pair: Array = UiTheme.make_frosted_panel(UiTheme.SPACE_8, UiTheme.SPACE_8, UiTheme.SPACE_8, UiTheme.SPACE_8, UiTheme.RADIUS_PANEL, false)
	_button_panel = btn_pair[0] as PanelContainer
	var btn_body: MarginContainer = btn_pair[1] as MarginContainer
	_button_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_button_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_button_panel.offset_left = edge
	_button_panel.offset_bottom = -edge
	add_child(_button_panel)
	_map_btn = UiTheme.icon_button("views", "Map", toggle_map, "Open the city map and map views", true, 24.0)
	_map_btn.toggle_mode = true
	_map_btn.custom_minimum_size = Vector2(62, 46)
	UiTheme.flat(_map_btn)
	UiTheme.attach_motion(_map_btn, false)
	btn_body.add_child(_map_btn)

	# Pop-up small map panel (closed by default so the bottom-left corner stays uncluttered).
	var map_pair: Array = UiTheme.make_frosted_panel(FRAME, FRAME, FRAME, FRAME, UiTheme.RADIUS_PANEL, false)
	_map_panel = map_pair[0] as PanelContainer
	var map_body: MarginContainer = map_pair[1] as MarginContainer
	_map_panel.visible = false
	_map_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_map_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_map_panel.offset_left = edge
	_map_panel.offset_bottom = -edge - UiTheme.DESK_HEIGHT
	add_child(_map_panel)

	_picture = MapPicture.new()
	_picture.custom_minimum_size = MAP_SIZE
	_picture.size_flags_vertical = Control.SIZE_SHRINK_END
	_picture.clip_contents = true
	_picture.tooltip_text = "Click to go there"
	_picture.picked.connect(_go_to)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTheme.SPACE_12)
	map_body.add_child(row)
	_picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_picture)
	var controls: VBoxContainer = VBoxContainer.new()
	controls.custom_minimum_size.x = 210
	controls.add_theme_constant_override("separation", UiTheme.SPACE_4)
	row.add_child(controls)
	var header: HBoxContainer = HBoxContainer.new()
	controls.add_child(header)
	var heading: Label = UiTheme.label("Map views", UiTheme.FONT_EMPHASIS)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	var close_button: Button = UiTheme.close_button(close)
	close_button.name = "CloseMap"
	header.add_child(close_button)
	_views = OptionButton.new()
	_views.custom_minimum_size.y = 34
	for view: Dictionary in InfoViewBar.VIEWS:
		_views.add_item(str(view["label"]), int(view["mode"]))
	_views.item_selected.connect(_select_view)
	controls.add_child(_views)
	_legend = UiTheme.label("", UiTheme.FONT_SMALL, UiTheme.MUTED)
	_legend.custom_minimum_size.x = 210
	_legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls.add_child(_legend)
	_legend_key = VBoxContainer.new()
	controls.add_child(_legend_key)
	controls.add_child(UiTheme.label("Time of day", UiTheme.FONT_SMALL))
	var time: HBoxContainer = HBoxContainer.new()
	controls.add_child(time)
	for entry: Array in [["Day", "noon"], ["Night", "night"], ["Auto", "cycle"]]:
		var btn: Button = UiTheme.button(str(entry[0]), _choose_time.bind(str(entry[1])))
		btn.toggle_mode = true
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		time.add_child(btn)
		_time_buttons[str(entry[1])] = btn
	set_time_mode(_time_mode)
	UiTheme.add_listener(_restyle)
	_restyle()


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
