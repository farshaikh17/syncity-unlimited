class_name SignalLamps
extends RefCounted
## Tells every traffic light on the map which lamp to light, so the lamps match what the cars obey (LanePlaces).

const UPDATE_S: float = 0.12

var texture: ImageTexture
var _width: int = 0
var _height: int = 0
var _bytes: PackedByteArray = PackedByteArray()
var _wait: float = 0.0


func setup(world: SimWorld) -> void:
	_width = world.width
	_height = world.height
	_bytes.resize(_width * _height * 2)
	_bytes.fill(0)
	texture = ImageTexture.create_from_image(_image())
	_wait = 0.0


## Reads the lights a few times a second, and sends them to the graphics chip only when one has changed.
func update(places: LanePlaces, delta: float) -> bool:
	_wait -= delta
	if _wait > 0.0 or texture == null:
		return false
	_wait = UPDATE_S
	var changed: bool = false
	for tile_v: Variant in places.light_tiles():
		var tile: int = int(tile_v)
		for across: int in range(2):
			var at: int = tile * 2 + across
			var shows: int = places.lamp(tile, across) * 127
			if at < _bytes.size() and _bytes[at] != shows:
				_bytes[at] = shows
				changed = true
	if changed:
		texture.update(_image())
	return changed


func _image() -> Image:
	return Image.create_from_data(_width, _height, false, Image.FORMAT_RG8, _bytes)
