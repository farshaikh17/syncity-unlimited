class_name MapGrowth
extends RefCounted
## A city buys a strip of land along one side of its map (V3-218). The grown city is made from the city's own save data: every grid
## is laid out again, every position moves along, and the new strip gets land, trees and deposits. Nothing in the city changes.

const SIDES: Array[String] = ["north", "east", "south", "west"]
const STRIP: int = RegionLand.CELL_TILES
const MAX_TILES: int = 512
const MAX_TILES_NATURAL: int = 768 # on the random region a land may have further to go to reach its highway and railway
const PRICE_PER_TILE: int = 3
## A shaped city land is only sold a side that adds at least this many tiles inside its limits.
const MIN_FREE: int = 600
## The new land meets the old edge exactly and reaches its own height this many tiles further on.
const BLEND: int = 14
## Half the width of the level ground laid for a road that carries on, and how far it eases back into the landscape.
const BED: int = 1
const BED_SIDE: int = 8
## Vector2i values that are a size or a direction, not a place on the map.
const NOT_PLACES: Array[String] = ["size", "facing", "dir"]
const ID_GRIDS: Array[String] = ["lots_grid", "buildings_grid", "utilities_grid", "services_grid"]


static func new_size(world: SimWorld, side: String) -> Vector2i:
	return Vector2i(world.width, world.height) + (Vector2i(0, STRIP) if side == "north" or side == "south" else Vector2i(STRIP, 0))


static func price(world: SimWorld, side: String) -> int:
	if _natural(world) != null:
		return free_tiles(world, side) * PRICE_PER_TILE
	return STRIP * (world.width if side == "north" or side == "south" else world.height) * PRICE_PER_TILE


## A city on a shaped land of the random region, or null for any other city.
static func _natural(world: SimWorld) -> RegionNatural:
	if not world.wide.land_from_region or world.wide.region_land_version != RegionLand.NATURAL_VERSION or world.wide.plot_id < 0:
		return null
	return RegionNatural.of(world.wide.region_seed)


## Region tiles the city map covers now.
static func _covered(world: SimWorld) -> Rect2i:
	var rect: Rect2i = world.wide.land_rect
	if rect.size == Vector2i.ZERO:
		rect = _natural(world).plots[world.wide.plot_id]["rect"] as Rect2i
	return Rect2i(rect.position * RegionLand.CELL_TILES, rect.size * RegionLand.CELL_TILES)


## How many more tiles a shaped city land would get inside its limits by buying on this side.
static func free_tiles(world: SimWorld, side: String) -> int:
	var key: String = "%d:%d:%s:%s" % [world.wide.region_seed, world.wide.plot_id, _covered(world), side]
	if not _free.has(key):
		var area: Rect2i = _covered(world)
		var bigger: Rect2i = area
		if side == "north" or side == "west":
			bigger.position -= Vector2i(0, STRIP) if side == "north" else Vector2i(STRIP, 0)
		bigger.size += Vector2i(0, STRIP) if side == "north" or side == "south" else Vector2i(STRIP, 0)
		var mask: PackedByteArray = _natural(world).outside_mask(world.wide.plot_id, bigger.size.x, bigger.size.y, bigger)
		_free[key] = maxi(0, mask.count(0) - world.terrain.outside.count(0))
	return int(_free[key])


static var _free: Dictionary = {}


## Why the city can't buy this land, or "" when it can. `region` is null for a city on land of its own.
static func why_not(world: SimWorld, side: String, region: RegionMap) -> String:
	if not SIDES.has(side):
		return "There is no such side"
	var size: Vector2i = new_size(world, side)
	var widest: int = MAX_TILES_NATURAL if _natural(world) != null else MAX_TILES
	if maxi(size.x, size.y) > widest:
		return "A city can be %d km wide at most" % (widest / 128)
	if region != null and world.wide.land_from_region:
		var taken: String = region.why_not_grow(world.wide.plot_id, side)
		if taken != "":
			return taken
	if _natural(world) != null and free_tiles(world, side) < MIN_FREE:
		return "The highway or the railway runs along that side. There is no free land to buy there"
	if world.funds < price(world, side) and not world.cheats.unlimited_money:
		return "You do not have enough money"
	return ""


## Full status for one map side: whether it can be bought, its price, the plain reason when it can't,
## and whether growth stopped at a neighbouring city (where another connection can be bought instead).
static func side_info(world: SimWorld, side: String, region: RegionMap) -> Dictionary:
	var cost: int = price(world, side) if SIDES.has(side) else 0
	var why: String = why_not(world, side, region)
	var blocked_by_city: bool = false
	if region != null and world.wide.land_from_region and SIDES.has(side):
		var taken: String = region.why_not_grow(world.wide.plot_id, side)
		blocked_by_city = not taken.is_empty() and taken != "This is the edge of the region"
	return {
		"side": side,
		"can_buy": why.is_empty(),
		"price": cost,
		"reason": why,
		"blocked_by_city": blocked_by_city,
		"can_buy_connection": blocked_by_city,
	}


## Status for all four map edges in order: north, east, south, west.
static func sides_summary(world: SimWorld, region: RegionMap) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for side: String in SIDES:
		out.append(side_info(world, side, region))
	return out


## The same city on a larger map. The old world must not be used any more. Money and the region are up to the caller.
## `region_origin` is where the old map started on the region's landscape; it only counts for a city built on region land.
static func grow(world: SimWorld, side: String, region_origin: Vector2i = Vector2i.ZERO) -> SimWorld:
	var old: Vector2i = Vector2i(world.width, world.height)
	var size: Vector2i = new_size(world, side)
	var by: Vector2i = Vector2i(STRIP if side == "west" else 0, STRIP if side == "north" else 0)
	var data: Dictionary = SaveLoad.save_to_dict(world)
	var natural: RegionNatural = _natural(world)
	var covered: Rect2i = _covered(world) if natural != null else Rect2i()
	var roads: Array[Vector2i] = _crossings(world.road_graph.tile_layer, world, side)
	var power: Array[Vector2i] = _crossings(world.utilities.power_lines, world, side)
	var water: Array[Vector2i] = _crossings(world.utilities.water_pipes, world, side)
	var land: TerrainMap = _new_land(world, size, by, region_origin)
	for t: Vector2i in roads:
		_level_bed(land, t + by, side)
	var fresh: SimWorld = SimWorld.new(world.seed_value, size.x, size.y)
	fresh.terrain.heights = land.heights
	fresh.wide.resources.richness = world.wide.resources.richness.duplicate()
	fresh.wide.resources.ensure()

	var out: Dictionary = _move(data, by) as Dictionary
	out["width"] = size.x
	out["height"] = size.y
	var layers: Dictionary = out["layers"] as Dictionary
	for key: String in layers.keys():
		if key != "terrain":
			layers[key] = _relay(layers[key] as PackedByteArray, old, size, by, -1 if ID_GRIDS.has(key) else 0)
	layers["terrain"] = land.to_bytes()
	var runtime: Dictionary = out["runtime"] as Dictionary
	_relay_grids(runtime, old, size, by)
	(runtime["grids"] as Dictionary)["water_bonus_layer"] = SaveLoad._pack_value(_water_bonus(world, land))
	var wide: Dictionary = runtime["wide"] as Dictionary
	wide["forest"] = _relay(wide["forest"] as PackedByteArray, old, size, by, 0)
	var districts: Dictionary = wide["districts"] as Dictionary
	districts["layer"] = _relay(districts["layer"] as PackedByteArray, old, size, by, 0)
	var disasters: Dictionary = wide["disasters"] as Dictionary
	disasters["flood"] = _relay(disasters["flood"] as PackedByteArray, old, size, by, 0)
	if not world.wide.land_gen.is_empty():
		var spec: Dictionary = world.wide.land_gen.duplicate()
		spec["origin"] = (spec["origin"] as Vector2i) - by
		wide["land_gen"] = spec
	wide["border_stubs"] = _moved_stubs(wide["border_stubs"] as Dictionary, by)
	var ground: Dictionary = wide["resources"] as Dictionary
	if bool(ground.get("generated", false)):
		var kinds: Dictionary = ground["layers"] as Dictionary
		for kind: String in kinds.keys():
			kinds[kind] = _over(fresh.wide.resources.layers[kind] as PackedByteArray, kinds[kind] as PackedByteArray, old, size, by)
	var grown: SimWorld = SaveLoad.load_from_dict(out)
	# Streets have new numbers: a half-done or old count of the traffic is worthless, so it is counted afresh.
	grown.traffic.step(grown)
	grown.services.dirty = true
	grown.utilities.dirty = true
	_run_on(grown, side, by, roads, power, water, natural != null)
	if natural != null:
		_grow_natural(grown, natural, Rect2i(covered.position - by, size), Rect2i(by, old))
	grown.neighbours.refresh_connections(grown)
	return grown


## Old-map tiles where a road, line or pipe runs into the edge on this side (not along it).
static func _crossings(layer: GridLayer, world: SimWorld, side: String) -> Array[Vector2i]:
	var out: Vector2i = _outward(side)
	var along: Vector2i = Vector2i(absi(out.y), absi(out.x))
	var first: Vector2i = Vector2i(world.width - 1 if side == "east" else 0, world.height - 1 if side == "south" else 0)
	var found: Array[Vector2i] = []
	for i: int in range(world.width if along.x == 1 else world.height):
		var t: Vector2i = first + along * i
		if _on(layer, t) and _on(layer, t - out) and not _on(layer, t - along) and not _on(layer, t + along):
			found.append(t)
	return found


static func _outward(side: String) -> Vector2i:
	return {"north": Vector2i.UP, "east": Vector2i.RIGHT, "south": Vector2i.DOWN, "west": Vector2i.LEFT}[side]


## Roads, power lines and pipes that ran out over the old edge carry on to the new one, so the city stays connected. Free.
static func _run_on(world: SimWorld, side: String, by: Vector2i, roads: Array[Vector2i], power: Array[Vector2i], water: Array[Vector2i], shaped: bool = false) -> void:
	var out: Vector2i = _outward(side)
	var funds: int = world.funds
	for t: Vector2i in roads:
		var moved: Vector2i = t + by
		if CityStart.is_historic_highway(world, moved):
			if shaped:
				continue # laid along the region's own curve below
			var ext: Array[Vector2i] = []
			for step: int in range(1, STRIP + 1):
				ext.append(moved + out * step)
			CityStart.place_highway_corridor(world, ext, true)
		else:
			world.funds = 1000000000
			world.command_bus.place_road(moved, moved + out * STRIP, world.road_graph.get_road_type(moved))
	for line: Array in [[power, "power_line"], [water, "water_pipe"]]:
		for t: Vector2i in (line[0] as Array[Vector2i]):
			for step: int in range(1, STRIP + 1):
				world.funds = 1000000000
				world.utilities.place_utility(t + by + out * step, str(line[1]), world)
	if not shaped:
		_extend_external_rails(world, side, out)
	world.funds = funds


## A shaped city land on the random region: the new ground gets the map's own forest, highways and railways, and the city
## limits open out. `area` is in region tiles, `old` is where the old map now sits.
static func _grow_natural(world: SimWorld, natural: RegionNatural, area: Rect2i, old: Rect2i) -> void:
	var funds: int = world.funds
	var founded: bool = world.wide.founded
	world.wide.land_rect = Rect2i(area.position / RegionLand.CELL_TILES, area.size / RegionLand.CELL_TILES)
	for y: int in range(area.size.y):
		for x: int in range(area.size.x):
			var t: Vector2i = Vector2i(x, y)
			if not old.has_point(t) and not world.terrain.is_water_tile(x, y) and natural.forest_at(area.position.x + x + 0.5, area.position.y + y + 0.5):
				world.wide.set_forest(t, true)
	# The old railway ends are replaced by the longer pieces of the same route.
	var train: Dictionary = world.transit.tracks.get("train", {}) as Dictionary
	for i: int in range(world.transit.external_rails.size() - 1, -1, -1):
		var entry: Dictionary = world.transit.external_rails[i]
		if not bool(entry.get("historic", false)):
			continue
		for t: Vector2i in entry["path"]:
			var left: int = int(train.get(t, 0)) - 1
			if left > 0:
				train[t] = left
			else:
				train.erase(t)
			world.transit.historic_rail.erase(t)
		world.transit.external_rails.remove_at(i)
	world.transit.tracks["train"] = train
	CityStart.lay_natural_routes(world, natural, area.position)
	world.transit._revision += 1
	world.funds = funds
	world.wide.founded = founded
	world.apply_land_rules()


static func _extend_external_rails(world: SimWorld, side: String, out: Vector2i) -> void:
	var mode_tracks: Dictionary = world.transit.tracks.get("train", {}) as Dictionary
	var changed: bool = false
	for r: Dictionary in world.transit.external_rails:
		if str(r.get("side", "")) != side:
			continue
		var path: Array = r.get("path", []) as Array
		if path.is_empty():
			continue
		var anchor: Vector2i = path[0] as Vector2i
		var is_hist: bool = bool(r.get("historic", false))
		var prefix: Array[Vector2i] = []
		for step: int in range(STRIP, 0, -1):
			var pt: Vector2i = anchor + out * step
			prefix.append(pt)
			world.wide.set_forest(pt, false)
			mode_tracks[pt] = int(mode_tracks.get(pt, 0)) + 1
			if is_hist:
				world.transit.historic_rail[pt] = true
		var merged: Array[Vector2i] = []
		merged.append_array(prefix)
		for pt_v: Variant in path:
			merged.append(pt_v as Vector2i)
		r["path"] = merged
		changed = true
	if changed:
		world.transit.tracks["train"] = mode_tracks
		world.transit._revision += 1


## Level ground from the old edge tile `from` (on the new map) outwards, at the height the road has there.
static func _level_bed(land: TerrainMap, from: Vector2i, side: String) -> void:
	var out: Vector2i = _outward(side)
	var along: Vector2i = Vector2i(absi(out.y), absi(out.x))
	var stride: int = land.width + 1
	var start: Vector2i = from + out.max(Vector2i.ZERO)
	var level: float = land.heights[start.y * stride + start.x]
	for step: int in range(0, STRIP + 1):
		for off: int in range(-BED - BED_SIDE, BED + BED_SIDE + 2):
			var c: Vector2i = start + out * step + along * off
			if c.x < 0 or c.y < 0 or c.x > land.width or c.y > land.height:
				continue
			var far: float = float(maxi(0, maxi(-BED - off, off - BED - 1))) / float(BED_SIDE)
			var i: int = c.y * stride + c.x
			land.heights[i] = lerpf(level, land.heights[i], clampf(far, 0.0, 1.0))


static func _on(layer: GridLayer, t: Vector2i) -> bool:
	return layer.in_bounds(t.x, t.y) and layer.get_value(t.x, t.y) > 0.0


## Which crossings from next door were already laid, by their new places.
static func _moved_stubs(stubs: Dictionary, by: Vector2i) -> Dictionary:
	var out: Dictionary = {}
	for key: String in stubs.keys():
		var parts: PackedStringArray = key.split(":")
		out["%s:%d:%d" % [parts[0], int(parts[1]) + by.x, int(parts[2]) + by.y]] = stubs[key]
	return out


static func _water_bonus(world: SimWorld, land: TerrainMap) -> GridLayer:
	var cfg: Dictionary = world.tuning.get("land_value", {}) as Dictionary
	return LandValueSystem.build_water_bonus_layer(land, float(cfg.get("water_bonus", 40.0)), int(cfg.get("water_radius", 4)))


## The old land where it was, and beyond the old edge the landscape of the region (or, for a city on its own, of its seed).
static func _new_land(world: SimWorld, size: Vector2i, by: Vector2i, region_origin: Vector2i) -> TerrainMap:
	var origin: Vector2i = -by
	var source: RefCounted = RegionLand.new(world.seed_value)
	if world.wide.land_from_region:
		source = RegionLand.new(world.wide.region_seed, world.wide.region_land_version)
		origin += region_origin
	elif not world.wide.land_gen.is_empty():
		source = LandGen.source(world.wide.land_gen)
		origin += world.wide.land_gen["origin"] as Vector2i
	var out: TerrainMap = TerrainMap.new(size.x, size.y, world.terrain.tile_size, world.terrain.chunk_size, world.terrain.sea_level)
	source.call("fill", out, origin)
	var stride: int = size.x + 1
	var old_stride: int = world.width + 1
	for y: int in range(size.y + 1):
		for x: int in range(size.x + 1):
			var at: Vector2i = Vector2i(x, y) - by
			var edge: Vector2i = at.clamp(Vector2i.ZERO, Vector2i(world.width, world.height))
			var far: int = absi(at.x - edge.x) + absi(at.y - edge.y)
			if far == 0:
				out.heights[y * stride + x] = world.terrain.heights[at.y * old_stride + at.x]
			elif far < BLEND:
				var gap: float = world.terrain.heights[edge.y * old_stride + edge.x] - float(source.call("height", edge.x + by.x + origin.x, edge.y + by.y + origin.y))
				out.heights[y * stride + x] += gap * (1.0 - float(far) / float(BLEND))
	return out


## A copy with every place moved. Sizes and directions stay as they are.
static func _move(value: Variant, by: Vector2i, key: String = "") -> Variant:
	match typeof(value):
		TYPE_VECTOR2I:
			return value if NOT_PLACES.has(key) else (value as Vector2i) + by
		TYPE_VECTOR2:
			return (value as Vector2) + Vector2(by) if key == "pos" else value
		TYPE_RECT2I:
			return Rect2i((value as Rect2i).position + by, (value as Rect2i).size)
		TYPE_ARRAY:
			var list: Array = (value as Array).duplicate()
			for i: int in range(list.size()):
				list[i] = _move(list[i], by, key)
			return list
		TYPE_DICTIONARY:
			var out: Dictionary = {}
			for k: Variant in (value as Dictionary).keys():
				out[_move(k, by)] = _move((value as Dictionary)[k], by, str(k) if k is String else key)
			return out
	return value


## Every grid that was saved with its own size. Coarse ones cover several tiles with one cell.
static func _relay_grids(value: Variant, old: Vector2i, size: Vector2i, by: Vector2i) -> void:
	if not value is Dictionary:
		return
	var d: Dictionary = value as Dictionary
	if d.has("__grid"):
		var info: Array = d["__grid"] as Array
		var cell: int = maxi(1, old.x / int(info[0]))
		d["bytes"] = _relay(d["bytes"] as PackedByteArray, old / cell, size / cell, by / cell, 0)
		d["__grid"] = [size.x / cell, size.y / cell, info[2]]
		return
	for k: Variant in d.keys():
		_relay_grids(d[k], old, size, by)


## The old grid placed in a larger one; the rest is `fill` (0, or -1 for grids of 32-bit ids).
static func _relay(bytes: PackedByteArray, old: Vector2i, size: Vector2i, by: Vector2i, fill: int) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	if bytes.is_empty():
		return out
	out.resize(bytes.size() / (old.x * old.y) * size.x * size.y)
	out.fill(255 if fill < 0 else 0)
	return _over(out, bytes, old, size, by)


static func _over(under: PackedByteArray, bytes: PackedByteArray, old: Vector2i, size: Vector2i, by: Vector2i) -> PackedByteArray:
	var each: int = bytes.size() / (old.x * old.y)
	var out: PackedByteArray = PackedByteArray()
	var row: int = size.x * each
	for y: int in range(size.y):
		var from: int = y * row
		if y < by.y or y >= by.y + old.y:
			out.append_array(under.slice(from, from + row))
			continue
		out.append_array(under.slice(from, from + by.x * each))
		out.append_array(bytes.slice((y - by.y) * old.x * each, (y - by.y + 1) * old.x * each))
		out.append_array(under.slice(from + (by.x + old.x) * each, from + row))
	return out
