class_name RegionMap
extends RefCounted
## P6-1 Region: one continuous landscape holding at least 16 city plots of three sizes. The player builds a city on any plot and
## moves between them. Every plot keeps a skyline: the real one for cities the player built, a made-up one for towns that are
## simulated only in a simple way.

const COLS: int = 8
const ROWS: int = 6
const MIN_PLOTS: int = 16
## Plot footprint on the region map in cells (width, height) to map size in tiles.
const SIZE_CLASSES: Array[Dictionary] = [
	{"name": "Small", "cells": Vector2i(1, 1), "tiles": 128},
	{"name": "Medium", "cells": Vector2i(2, 1), "tiles": 256},
	{"name": "Large", "cells": Vector2i(2, 2), "tiles": 256},
]
const NAMES: Array[String] = ["Alder Vale", "Brightwater", "Cedar Point", "Dunmore", "Elmstead", "Fairhaven", "Goldcrest", "Hollowbrook",
	"Ironbridge", "Juniper Bay", "Kingsford", "Larkspur", "Marlow", "Northgate", "Oakhurst", "Pinecrest", "Quarry Hill", "Redmoor",
	"Stonebridge", "Thornfield", "Upland", "Verdant", "Westmere", "Yarrow", "Zephyr Cove", "Ashby", "Bramwell", "Copperton"]
const SKYLINE_BINS: int = 24
## Compact painted map, stored alongside the optional skyline in the region save.
const PLAN_SIZE: int = 96
## Version of the map preview data, not the region or city save format.
const PLAN_PAINT_VERSION: int = 4
## A highway and railway may occupy the same downsampled map cell.
const PLAN_HIGHWAY_RAIL: int = 7
## Additional footprint shades preserve actual city height and public open space.
## Codes 0–7 retain their original meanings for old cached region plans.
const PLAN_MIDRISE: int = 8
const PLAN_HIGHRISE: int = 9
const PLAN_OPEN_SPACE: int = 10
const MAX_SKYLINE_M: float = 90.0

var seed_value: int = 1
var plots: Array[Dictionary] = []
var current_plot: int = -1
var month: int = 0
## Off: only the player's own cities live in the region. The towns' land is empty and nobody there trades, visits or commutes.
var computer_towns: bool = true
## Which landscape new cities are cut from; a region with cities of the player on the first one keeps it.
var land_version: int = 2
## Road and rail links the player drew between two plots: {"a": id, "b": id, "kind": "road"|"rail"}, a < b. Saved with the region.
var links: Array[Dictionary] = []
## "pack": the older region of many plots (and Mumbai). "nine": nine separate plots with highways and railways between (RegionLayout).
var layout: String = "pack"
var cols: int = COLS
var rows: int = ROWS
## Set once the four sample cities (RegionSamples) have been put on plots of this region.
var samples_done: bool = false


## The random region of the menu map: nine lands of different sizes and shapes (RegionNatural).
func generate_natural(p_seed: int) -> void:
	seed_value = p_seed
	layout = "natural"
	land_version = RegionLand.NATURAL_VERSION
	cols = RegionLayout.CELLS
	rows = RegionLayout.CELLS
	var natural: RegionNatural = RegionNatural.of(p_seed)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = p_seed + 4242
	var pool: Array[String] = NAMES.duplicate()
	plots.clear()
	for i: int in range(natural.plots.size()):
		var r: Rect2i = natural.plots[i]["rect"] as Rect2i
		var p: Dictionary = {"rect": r, "class": clampi(maxi(r.size.x, r.size.y) - 1, 0, 2), "size": r.size.x * RegionLand.CELL_TILES, "w": r.size.x * RegionLand.CELL_TILES, "h": r.size.y * RegionLand.CELL_TILES}
		p["id"] = i
		p["name"] = pool.pop_at(rng.randi() % pool.size())
		p["seed"] = p_seed * 131 + i * 977 + 11
		p["status"] = "free"
		p["pop"] = 0
		p["save"] = ""
		p["skyline"] = PackedFloat32Array()
		p["exits"] = {"road": 1, "rail": 0}
		if i in [1, 4, 6]:
			p["status"] = "town"
			p["pop"] = rng.randi_range(300, 4000) if i != 1 else rng.randi_range(9000, 30000)
			p["skyline"] = skyline_for_population(int(p["pop"]), int(p["seed"]))
		plots.append(p)


## Lands that never touch, with highways and railways between them: exits can jam, the routes themselves never.
func has_corridors() -> bool:
	return layout == "nine" or layout == "natural"


## The region of nine separate plots on made-up land.
func generate_nine(p_seed: int) -> void:
	seed_value = p_seed
	layout = "nine"
	land_version = RegionLand.GENERIC_VERSION
	cols = RegionLayout.CELLS
	rows = RegionLayout.CELLS
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = p_seed + 4242
	var pool: Array[String] = NAMES.duplicate()
	plots.clear()
	for i: int in range(9):
		var r: Rect2i = RegionLayout.plot_rect(i)
		var p: Dictionary = {"rect": r, "class": 2, "size": r.size.x * RegionLand.CELL_TILES, "w": r.size.x * RegionLand.CELL_TILES, "h": r.size.y * RegionLand.CELL_TILES}
		p["id"] = i
		p["name"] = pool.pop_at(rng.randi() % pool.size())
		p["seed"] = p_seed * 131 + i * 977 + 11
		p["status"] = "free"
		p["pop"] = 0
		p["save"] = ""
		p["skyline"] = PackedFloat32Array()
		p["exits"] = {"road": 1, "rail": 0}
		if i in [1, 4, 6]:
			p["status"] = "town"
			p["pop"] = rng.randi_range(300, 4000)
			p["skyline"] = skyline_for_population(int(p["pop"]), int(p["seed"]))
		plots.append(p)


func generate(p_seed: int) -> void:
	seed_value = p_seed
	land_version = RegionLand.MUMBAI_VERSION if p_seed == RegionLand.MUMBAI_SEED else 2
	var attempt: int = 0
	while true:
		plots = _pack(p_seed + attempt * 7919)
		if plots.size() >= MIN_PLOTS:
			break
		attempt += 1
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = p_seed + 4242
	var pool: Array[String] = NAMES.duplicate()
	for i: int in range(plots.size()):
		var p: Dictionary = plots[i]
		p["id"] = i
		p["name"] = pool.pop_at(rng.randi() % pool.size()) if not pool.is_empty() else place_name(i)
		p["seed"] = p_seed * 131 + i * 977 + 11
		p["status"] = "free"
		p["pop"] = 0
		p["save"] = ""
		p["skyline"] = PackedFloat32Array()
		# About a third of the land already holds a small town that grows by itself.
		if rng.randf() < 0.35:
			p["status"] = "town"
			p["pop"] = rng.randi_range(300, 4000)
			p["skyline"] = skyline_for_population(int(p["pop"]), int(p["seed"]))
	if land_version == RegionLand.MUMBAI_VERSION:
		_name_mumbai_plots()


## Geographic starting plot names, not invented city populations. Locations use the
## official MMMOCL Line 2A station coordinates (tender 0002606, p. 6).
## A plain place name for land that has none (never "Plot 6"): the same name for the same plot every time.
static func place_name(id: int) -> String:
	var name: String = NAMES[(id * 11 + 5) % NAMES.size()]
	return name if id < NAMES.size() else "%s %s" % ["Upper" if (id / NAMES.size()) % 2 == 1 else "Lower", name]


## Old regions called empty land "Plot 6": give it a place name.
func _rename_numbered_plots() -> void:
	for p: Dictionary in plots:
		var n: String = str(p.get("name", ""))
		if str(p.get("status", "")) == "free" and n.begins_with("Plot ") and n.substr(5).strip_edges().is_valid_int():
			p["name"] = place_name(int(p["id"]))


func _name_mumbai_plots() -> void:
	var locations: Dictionary = {
		"Andheri": Vector2(19.128594, 72.831075),
		"Malad": Vector2(19.185114, 72.835797),
		"Borivali": Vector2(19.231306, 72.840828),
	}
	var names: Dictionary = {}
	for label: String in locations:
		var coords: Vector2 = locations[label]
		var at: Vector2i = RegionLand.mumbai_tile(coords.x, coords.y)
		var id: int = plot_at_cell(at / RegionLand.CELL_TILES)
		if id >= 0:
			var labels: PackedStringArray = names.get(id, PackedStringArray())
			labels.append(label)
			names[id] = labels
	var land: RegionLand = RegionLand.new(seed_value, land_version)
	for p: Dictionary in plots:
		var id: int = int(p["id"])
		p["name"] = " / ".join(names[id]) if names.has(id) else place_name(id)
		# Do not start computer towns in the sea. This doesn't prevent a player
		# from shaping their own coastline or remove the existing town system.
		if str(p["status"]) == "town" and land.buildable_share(plot_origin(id), plot_dims(id), 16) < 0.2:
			p["status"] = "free"
			p["pop"] = 0
			p["skyline"] = PackedFloat32Array()


## Turns the towns the computer runs into empty land, or brings them back as they were where the player hasn't built.
func set_computer_towns(on: bool) -> void:
	computer_towns = on
	for p: Dictionary in plots:
		if not on and str(p["status"]) == "town":
			p["town_pop"] = int(p["pop"])
			p["status"] = "free"
			p["pop"] = 0
			p["skyline"] = PackedFloat32Array()
		elif on and str(p["status"]) == "free" and p.has("town_pop"):
			p["status"] = "town"
			p["pop"] = int(p["town_pop"])
			p["skyline"] = skyline_for_population(int(p["pop"]), int(p["seed"]))
			p.erase("town_pop")


## Sides of a plot where nobody lives. Only counted while the computer's towns are off: otherwise somebody beyond the plot is assumed.
func empty_sides(plot_id: int) -> Array[String]:
	var out: Array[String] = []
	if computer_towns:
		return out
	out.assign(NeighbourSystem.SIDES)
	for nb: Dictionary in neighbours_of(plot_id):
		if str(plots[int(nb["id"])]["status"]) == "player":
			out.erase(str(nb["side"]))
	return out


func _pack(p_seed: int) -> Array[Dictionary]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = p_seed
	var taken: Dictionary = {}
	var out: Array[Dictionary] = []
	for y: int in range(ROWS):
		for x: int in range(COLS):
			if taken.has(Vector2i(x, y)):
				continue
			var order: Array[int] = [0, 1, 2]
			var r: float = rng.randf()
			if r < 0.3:
				order = [2, 1, 0]
			elif r < 0.6:
				order = [1, 0, 2]
			else:
				order = [0, 1, 2]
			for cls: int in order:
				var cells: Vector2i = SIZE_CLASSES[cls]["cells"] as Vector2i
				if _fits(taken, Vector2i(x, y), cells):
					for yy: int in range(cells.y):
						for xx: int in range(cells.x):
							taken[Vector2i(x + xx, y + yy)] = true
					out.append({"rect": Rect2i(x, y, cells.x, cells.y), "class": cls, "size": cells.x * RegionLand.CELL_TILES, "w": cells.x * RegionLand.CELL_TILES, "h": cells.y * RegionLand.CELL_TILES})
					break
	return out


func _fits(taken: Dictionary, at: Vector2i, cells: Vector2i) -> bool:
	if at.x + cells.x > cols or at.y + cells.y > rows:
		return false
	for yy: int in range(cells.y):
		for xx: int in range(cells.x):
			if taken.has(at + Vector2i(xx, yy)):
				return false
	return true


func plot_at_cell(cell: Vector2i) -> int:
	for p: Dictionary in plots:
		if (p["rect"] as Rect2i).has_point(cell):
			return int(p["id"])
	return -1


## The strip of one-cell width along a side of a plot.
func _strip(plot_id: int, side: String) -> Rect2i:
	var r: Rect2i = plots[plot_id]["rect"] as Rect2i
	match side:
		"north":
			return Rect2i(r.position.x, r.position.y - 1, r.size.x, 1)
		"south":
			return Rect2i(r.position.x, r.end.y, r.size.x, 1)
		"west":
			return Rect2i(r.position.x - 1, r.position.y, 1, r.size.y)
	return Rect2i(r.end.x, r.position.y, 1, r.size.y)


## Why the land beside a plot is not for sale, or "". Only empty land is: a town or another city of yours keeps its own.
func why_not_grow(plot_id: int, side: String) -> String:
	if plot_id < 0 or plot_id >= plots.size():
		return ""
	var strip: Rect2i = _strip(plot_id, side)
	if not Rect2i(0, 0, cols, rows).encloses(strip):
		return "This is the edge of the region"
	if layout == "natural":
		return "" # how much of the strip is free is measured by MapGrowth.free_tiles
	if layout == "nine":
		for y: int in range(strip.position.y, strip.end.y):
			for x: int in range(strip.position.x, strip.end.x):
				var cell: Vector2i = Vector2i(x, y)
				if RegionLayout.owner_of(cell) != plot_id:
					return "The highway and the railway run there. They cannot be built on or moved" if RegionLayout.is_corridor(cell) else "This is the edge of the region"
	for y: int in range(strip.position.y, strip.end.y):
		for x: int in range(strip.position.x, strip.end.x):
			var owner: int = plot_at_cell(Vector2i(x, y))
			if owner >= 0 and str(plots[owner]["status"]) != "free":
				return "%s lives on that land" % str(plots[owner]["name"]) if str(plots[owner]["status"]) == "town" else "That land belongs to your city %s" % str(plots[owner]["name"])
	return ""


## Gives a plot the strip beside it. Empty plots that lose land keep the largest piece left of them. Returns the new rect, in cells.
func grow_plot(plot_id: int, side: String) -> Rect2i:
	var strip: Rect2i = _strip(plot_id, side)
	for p: Dictionary in plots:
		var r: Rect2i = p["rect"] as Rect2i
		# Natural lands keep their drawn shapes; the buyer's limits stop at them.
		if layout == "natural" or int(p["id"]) == plot_id or not r.intersects(strip):
			continue
		var best: Rect2i = Rect2i(r.position, Vector2i.ZERO)
		for piece: Rect2i in [Rect2i(r.position.x, r.position.y, strip.position.x - r.position.x, r.size.y), Rect2i(strip.end.x, r.position.y, r.end.x - strip.end.x, r.size.y),
				Rect2i(r.position.x, r.position.y, r.size.x, strip.position.y - r.position.y), Rect2i(r.position.x, strip.end.y, r.size.x, r.end.y - strip.end.y)]:
			if piece.size.x > 0 and piece.size.y > 0 and piece.get_area() > best.get_area():
				best = piece
		_set_rect(p, best)
		if best.get_area() == 0:
			p.erase("town_pop")
	var mine: Dictionary = plots[plot_id]
	if not mine.has("first_rect"):
		mine["first_rect"] = mine["rect"]
	_set_rect(mine, (mine["rect"] as Rect2i).merge(strip))
	return mine["rect"] as Rect2i


func _set_rect(p: Dictionary, rect: Rect2i) -> void:
	p["rect"] = rect
	_set_dims(p)


## Plots that share an edge with this one, with the side they are on as seen from it.
func neighbours_of(plot_id: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if plot_id < 0 or plot_id >= plots.size():
		return out
	if layout == "natural":
		# The nearest land in each direction, along the highways.
		var from: Vector2 = Vector2((plots[plot_id]["rect"] as Rect2i).get_center())
		for entry: Array in [["north", Vector2.UP], ["south", Vector2.DOWN], ["west", Vector2.LEFT], ["east", Vector2.RIGHT]]:
			var best: int = -1
			var best_d: float = INF
			for p: Dictionary in plots:
				var to: Vector2 = Vector2((p["rect"] as Rect2i).get_center()) - from
				if int(p["id"]) != plot_id and to.dot(entry[1] as Vector2) >= to.length() * 0.7071 and to.length() < best_d:
					best_d = to.length()
					best = int(p["id"])
			if best >= 0:
				out.append({"id": best, "side": str(entry[0]), "name": str(plots[best]["name"]), "pop": int(plots[best]["pop"])})
		return out
	if layout == "nine":
		# The plots never touch. A neighbour is the next plot along the highway and railway, in the same row or column.
		var zx: int = plot_id % 3
		var zy: int = plot_id / 3
		for entry: Array in [["north", 0, -1], ["south", 0, 1], ["west", -1, 0], ["east", 1, 0]]:
			var nx: int = zx + int(entry[1])
			var ny: int = zy + int(entry[2])
			if nx >= 0 and nx < 3 and ny >= 0 and ny < 3 and ny * 3 + nx < plots.size():
				var id: int = ny * 3 + nx
				out.append({"id": id, "side": str(entry[0]), "name": str(plots[id]["name"]), "pop": int(plots[id]["pop"])})
		return out
	var r: Rect2i = plots[plot_id]["rect"] as Rect2i
	var seen: Dictionary = {}
	for x: int in range(r.position.x, r.end.x):
		_add_neighbour(out, seen, plot_at_cell(Vector2i(x, r.position.y - 1)), "north")
		_add_neighbour(out, seen, plot_at_cell(Vector2i(x, r.end.y)), "south")
	for y: int in range(r.position.y, r.end.y):
		_add_neighbour(out, seen, plot_at_cell(Vector2i(r.position.x - 1, y)), "west")
		_add_neighbour(out, seen, plot_at_cell(Vector2i(r.end.x, y)), "east")
	return out


func _add_neighbour(out: Array[Dictionary], seen: Dictionary, id: int, side: String) -> void:
	var key: String = "%d_%s" % [id, side]
	if id >= 0 and not seen.has(key) and not seen.has(str(id)):
		seen[key] = true
		seen[str(id)] = true
		out.append({"id": id, "side": side, "name": str(plots[id]["name"]), "pop": int(plots[id]["pop"])})


## Sum for the demand bonus: how many nearby plots hold a real town.
func trade_partners(plot_id: int) -> int:
	var n: int = 0
	for nb: Dictionary in neighbours_of(plot_id):
		if int(nb["pop"]) >= 500:
			n += 1
	return mini(n, 3)


## What the ground of a plot holds, kind -> 0 (nothing) to 3 (very rich). Same numbers the city's own deposits are made from.
func plot_richness(plot_id: int) -> Dictionary:
	if plot_id < 0 or plot_id >= plots.size():
		return {}
	return ResourceSystem.richness_for_seed(int(plots[plot_id]["seed"]))


## Price factors for selling resources: every neighbouring plot with none of a kind pays 8 percent more for it.
func resource_demand(plot_id: int) -> Dictionary:
	var out: Dictionary = {}
	for k: String in ResourceSystem.STOCKS:
		out[k] = 1.0
	for nb: Dictionary in neighbours_of(plot_id):
		var rich: Dictionary = plot_richness(int(nb["id"]))
		for k: String in ResourceSystem.KINDS:
			if int(rich.get(k, 0)) == 0:
				out[k] = float(out[k]) + 0.08
	return out


## Where roads, power lines and pipes reach the edge of a city map, as tiles of the one landscape of the region. The plot next
## door gets the same crossings at the same spot (apply_ports), so a road that leaves one city arrives in the next.
func collect_ports(world: SimWorld, plot_id: int) -> Dictionary:
	var origin: Vector2i = plot_origin(plot_id)
	var layers: Dictionary = {
		"road": world.road_graph.tile_layer,
		"power": world.utilities.power_lines,
		"water": world.utilities.water_pipes,
	}
	var out: Dictionary = {}
	for kind: String in layers.keys():
		var layer: GridLayer = layers[kind] as GridLayer
		var tiles: Array[Vector2i] = []
		for x: int in range(world.width):
			for y: int in [0, world.height - 1]:
				if layer.get_value(x, y) > 0.0:
					tiles.append(origin + Vector2i(x, y))
		for y: int in range(1, world.height - 1):
			for x: int in [0, world.width - 1]:
				if layer.get_value(x, y) > 0.0:
					tiles.append(origin + Vector2i(x, y))
		out[kind] = tiles
	return out


func set_ports(plot_id: int, ports: Dictionary) -> void:
	if plot_id >= 0 and plot_id < plots.size():
		plots[plot_id]["ports"] = ports


## Crossings the neighbours of a plot reach across the border into it: kind -> local tiles on this plot's edge.
func ports_into(plot_id: int) -> Dictionary:
	var out: Dictionary = {"road": [], "power": [], "water": []}
	var origin: Vector2i = plot_origin(plot_id)
	var dims: Vector2i = plot_dims(plot_id)
	var mine: Rect2i = Rect2i(origin, dims)
	for nb: Dictionary in neighbours_of(plot_id):
		var other: int = int(nb["id"])
		var ports: Dictionary = plots[other].get("ports", {}) as Dictionary
		var theirs: Rect2i = Rect2i(plot_origin(other), plot_dims(other))
		for kind: String in ["road", "power", "water"]:
			for g_v: Variant in (ports.get(kind, []) as Array):
				var g: Vector2i = g_v as Vector2i
				if not theirs.has_point(g):
					continue
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var t: Vector2i = g + d
					if mine.has_point(t) and not theirs.has_point(t):
						(out[kind] as Array).append(t - origin)
	return out


## Lays the crossings that neighbours reach into a city map: a short stub of road, power line or pipe at the very same spot. It is
## a gift (no cost), done once per crossing, and never over water or something already built. Returns how many were laid.
func apply_ports(world: SimWorld, plot_id: int) -> int:
	var laid: int = 0
	var into: Dictionary = ports_into(plot_id)
	var funds_before: int = world.funds
	var founded_before: bool = world.wide.founded
	for kind: String in into.keys():
		for t_v: Variant in (into[kind] as Array):
			var t: Vector2i = t_v as Vector2i
			var key: String = "%s:%d:%d" % [kind, t.x, t.y]
			if world.wide.border_stubs.has(key):
				continue
			world.wide.border_stubs[key] = true
			if world.terrain.is_water_tile(t.x, t.y) or world.tile_to_building[t.y * world.width + t.x] >= 0:
				continue
			var inward: Vector2i = t
			if t.x == 0:
				inward = t + Vector2i(2, 0)
			elif t.x == world.width - 1:
				inward = t - Vector2i(2, 0)
			elif t.y == 0:
				inward = t + Vector2i(0, 2)
			else:
				inward = t - Vector2i(0, 2)
			var ok: bool = false
			match kind:
				"road":
					world.funds = maxi(world.funds, 1000)
					ok = world.command_bus.place_road(t, inward, "road") if not world.road_graph.has_road(t) else false
				"power":
					ok = _apply_utility_stub(world, t, inward, "power_line", world.utilities.power_lines)
				"water":
					ok = _apply_utility_stub(world, t, inward, "water_pipe", world.utilities.water_pipes)
			if ok:
				laid += 1
	world.funds = funds_before
	world.wide.founded = founded_before
	if laid > 0:
		world.utilities.dirty = true
	return laid


## Complete all three tiles of a gifted conduit, accepting existing sections and avoiding blocked land.
static func _apply_utility_stub(world: SimWorld, edge: Vector2i, inward: Vector2i, def_id: String, layer: GridLayer) -> bool:
	var tiles: Array[Vector2i] = [edge, (edge + inward) / 2, inward]
	for tile: Vector2i in tiles:
		if not layer.in_bounds(tile.x, tile.y):
			return false
		if layer.get_value(tile.x, tile.y) == 1.0:
			continue
		if world.terrain.is_water_tile(tile.x, tile.y) or world.tile_to_building[tile.y * world.width + tile.x] >= 0:
			return false
	var changed: bool = false
	var funds: int = world.funds
	world.funds = maxi(funds, int(world.utilities.get_def(def_id).get("cost", 0)))
	for tile: Vector2i in tiles:
		if layer.get_value(tile.x, tile.y) != 1.0:
			changed = world.utilities.place_utility(tile, def_id, world) >= 0 or changed
	world.funds = funds
	return changed


## Simple real numbers for a plot next door: people, jobs, spare power and water, goods. A city the player built reports what it
## had when it was last left; towns the computer runs have numbers worked out from their people and spare nothing.
func town_numbers(plot_id: int) -> Dictionary:
	var p: Dictionary = plots[plot_id]
	if str(p["status"]) == "player" and p.has("stats"):
		return (p["stats"] as Dictionary).duplicate()
	var pop: int = int(p["pop"])
	# A town the computer runs keeps a little power and water over; the bigger it is the more it can sell.
	return {"people": pop, "jobs": roundi(float(pop) * 0.45), "power_spare": roundi(float(pop) * 0.04), "water_spare": roundi(float(pop) * 0.03), "goods": roundi(float(pop) * 0.2)}


## What each side of a plot can really sell: side -> {"power", "water"}. Only sides that have a plot next to them are listed.
func supply_by_side(plot_id: int) -> Dictionary:
	var out: Dictionary = {}
	for nb: Dictionary in neighbours_of(plot_id):
		var id: int = int(nb["id"])
		var side: String = str(nb["side"])
		if not out.has(side):
			out[side] = {"power": 0, "water": 0}
		for what: String in TRADED:
			(out[side] as Dictionary)[what] = int((out[side] as Dictionary)[what]) + free_supply(id, what, plot_id)
	return out


## ---- Trade between cities. What a city buys is taken from real neighbours: every plot keeps "imports", what -> {seller id: units}.
## So the same power is never sold twice, and a seller that is one of the player's own cities gets the money.
const TRADED: Array[String] = ["power", "water"]


## What a plot can still sell of "power" or "water", without what other cities already buy from it. `buyer` may count its own share.
func free_supply(seller: int, what: String, buyer: int = -1) -> int:
	return maxi(0, int(town_numbers(seller).get(what + "_spare", 0)) - sold_by(seller, what, buyer))


## What all player cities together buy from a plot, `except` left out.
func sold_by(seller: int, what: String, except: int = -1) -> int:
	var total: int = 0
	for p: Dictionary in plots:
		if int(p["id"]) != except and str(p["status"]) == "player":
			total += int((((p.get("imports", {}) as Dictionary).get(what, {})) as Dictionary).get(seller, 0))
	return total


## Works out again from whom a city buys: the player's own cities first, then the towns, through the sides a road leads to.
func update_imports(world: SimWorld) -> void:
	var plot_id: int = world.wide.plot_id
	if plot_id < 0 or plot_id >= plots.size() or str(plots[plot_id]["status"]) != "player":
		return
	var imports: Dictionary = {}
	var sellers: Array[Dictionary] = neighbours_of(plot_id)
	for what: String in TRADED:
		var from: Dictionary = {}
		var need: int = world.neighbours.units("buy_" + what)
		for own: bool in [true, false] as Array[bool]:
			for nb: Dictionary in sellers:
				var id: int = int(nb["id"])
				if need <= 0 or not world.neighbours.connected.has(str(nb["side"])) or (str(plots[id]["status"]) == "player") != own:
					continue
				var take: int = mini(need, free_supply(id, what, plot_id))
				if take > 0:
					from[id] = take
					need -= take
		imports[what] = from
	plots[plot_id]["imports"] = imports


## One month of the city that is being played: it pays its own sister cities for what it buys, and gets paid for what they buy. Their
## clocks stand still, so their share waits for them in "owed" until the player opens them again.
func settle_trade(world: SimWorld) -> void:
	var plot_id: int = world.wide.plot_id
	if plot_id < 0 or plot_id >= plots.size() or str(plots[plot_id]["status"]) != "player":
		return
	plots[plot_id]["stats"] = RegionMap.stats_of(world)
	update_imports(world)
	for what: String in TRADED:
		var from: Dictionary = (plots[plot_id]["imports"] as Dictionary)[what] as Dictionary
		for seller_v: Variant in from.keys():
			var seller: Dictionary = plots[int(seller_v)]
			if str(seller["status"]) == "player":
				seller["owed"] = int(seller.get("owed", 0)) + NeighbourSystem.export_value(what, int(from[seller_v]))
	for p: Dictionary in plots:
		if int(p["id"]) == plot_id or str(p["status"]) != "player":
			continue
		for what: String in TRADED:
			var bought: int = int((((p.get("imports", {}) as Dictionary).get(what, {})) as Dictionary).get(plot_id, 0))
			if bought > 0:
				p["owed"] = int(p.get("owed", 0)) - NeighbourSystem.export_value(what, bought)
	for what: String in TRADED:
		var now: int = sold_by(plot_id, what)
		if now != NeighbourSystem.exports(world, what):
			world.wide.region_exports[what] = now
			world.utilities.dirty = true


## Money that came in or fell due while the player was in another city. Returns it once.
func collect_owed(world: SimWorld) -> int:
	var plot_id: int = world.wide.plot_id
	if plot_id < 0 or plot_id >= plots.size():
		return 0
	var owed: int = int(plots[plot_id].get("owed", 0))
	plots[plot_id].erase("owed")
	world.funds += owed
	return owed


## How much of each good the plots around this one can take in a month: kind -> units. A plot that is rich in a thing needs less of it.
## Empty when no plot has people (the old flat limit then stays).
const MARKET_NEED: Dictionary = {"coal": 0.020, "oil": 0.020, "ore": 0.015, "farmland": 0.030, "gas": 0.020, "steel": 0.006, "plastics": 0.006, "electronics": 0.004, "fuel": 0.020, "food": 0.020, "chips": 0.006}
const ROAD_EXIT_CAPACITY: int = 2500
const RAIL_EXIT_CAPACITY: int = 3500


## The roads and railway stations through which a city reaches the highway and the railway. Cities start with one road exit.
func exits_of(plot_id: int) -> Dictionary:
	var e: Dictionary = plots[plot_id].get("exits", {}) as Dictionary
	return {"road": int(e.get("road", 1)), "rail": int(e.get("rail", 0))}


## What the city sends out and takes in over the exits: people and goods on the move, in trips a day.
func exit_demand(plot_id: int) -> int:
	return roundi(float(int(plots[plot_id].get("pop", 0))) * 0.5)


func exit_capacity(plot_id: int) -> int:
	var e: Dictionary = exits_of(plot_id)
	return int(e["road"]) * ROAD_EXIT_CAPACITY + int(e["rail"]) * RAIL_EXIT_CAPACITY


## 0 when the exits cope, up to 1 when nearly nothing gets through. Only the exits jam: the highway and railway never do.
func jam_of(plot_id: int) -> float:
	var need: int = exit_demand(plot_id)
	var room: int = exit_capacity(plot_id)
	if need <= room or need <= 0:
		return 0.0
	return clampf(1.0 - float(room) / float(need), 0.0, 1.0)


## What trade, commuters and visitors get through the exits of a plot: 1 when free, down to 0.4 when jammed.
func exit_factor(plot_id: int) -> float:
	return 1.0 - 0.6 * jam_of(plot_id)


func exit_price(plot_id: int, kind: String) -> int:
	var n: int = int(exits_of(plot_id).get(kind, 0))
	return (6000 if kind == "road" else 15000) * (n + 1)


## Adds an exit. The caller takes the money.
func add_exit(plot_id: int, kind: String) -> bool:
	if plot_id < 0 or plot_id >= plots.size() or kind not in ["road", "rail"]:
		return false
	var e: Dictionary = exits_of(plot_id)
	if int(e[kind]) >= 6:
		return false
	e[kind] = int(e[kind]) + 1
	plots[plot_id]["exits"] = e
	return true


func market_capacity(plot_id: int) -> Dictionary:
	var out: Dictionary = {}
	var any: bool = false
	for k: String in MARKET_NEED.keys():
		out[k] = 0
	for nb: Dictionary in neighbours_of(plot_id):
		var id: int = int(nb["id"])
		var people: int = int(town_numbers(id).get("people", 0))
		if people <= 0:
			continue
		any = true
		var rich: Dictionary = plot_richness(id)
		for k: String in MARKET_NEED.keys():
			var have: int = int(rich.get(k, 0))
			var need: float = float(people) * float(MARKET_NEED[k]) * (0.5 if have >= 2 else 1.0)
			out[k] = int(out[k]) + roundi(need * exit_factor(id))
	return out if any else {}


## Dirty air that drifts in from the plots around: a big town next door adds some, a city of the player's own adds a share of
## its own air. Added to this city's average air; never more than 3 points.
func air_drift(plot_id: int) -> float:
	var total: float = 0.0
	for nb: Dictionary in neighbours_of(plot_id):
		var id: int = int(nb["id"])
		var n: Dictionary = town_numbers(id)
		var people: float = float(n.get("people", 0))
		if str(plots[id]["status"]) == "player" and n.has("air"):
			total += 0.3 * float(n["air"]) + people / 50000.0
		else:
			total += people / 25000.0
	return minf(total, 3.0)


## Work across the border: jobs the plots around have open for people from here, and people there who look for work.
## Towns the computer runs keep 12% of their jobs open and have 5% of their people out of work. -1 for both when no plot has people.
func worker_market(plot_id: int) -> Dictionary:
	var openings: int = 0
	var seekers: int = 0
	var any: bool = false
	for nb: Dictionary in neighbours_of(plot_id):
		var n: Dictionary = town_numbers(int(nb["id"]))
		var people: int = int(n.get("people", 0))
		if people <= 0:
			continue
		any = true
		var jobs: int = int(n.get("jobs", 0))
		openings += roundi(float(jobs) * 0.12 * exit_factor(int(nb["id"])))
		seekers += maxi(0, roundi(float(people) * 0.5) - jobs)
	if not any:
		return {"openings": -1, "seekers": -1}
	return {"openings": openings, "seekers": seekers}


## People next door who could visit here, and what the shops next door can take of goods per month (half their goods number).
func visit_numbers(plot_id: int) -> Dictionary:
	var people: int = 0
	var goods: int = 0
	var any: bool = false
	for nb: Dictionary in neighbours_of(plot_id):
		var n: Dictionary = town_numbers(int(nb["id"]))
		if int(n.get("people", 0)) <= 0:
			continue
		any = true
		var open: float = exit_factor(int(nb["id"]))
		people += roundi(float(n.get("people", 0)) * open)
		goods += roundi(float(n.get("goods", 0)) * 0.5 * open)
	return {"people": people if any else -1, "goods": goods if any else -1}


func player_cities() -> int:
	var n: int = 0
	for p: Dictionary in plots:
		if str(p["status"]) == "player":
			n += 1
	return n


## Marks a plot as the player's city and records its summary; called when saving or leaving a city.
func record_city(plot_id: int, city_name: String, pop: int, skyline: PackedFloat32Array, save_path: String, stats: Dictionary = {}) -> void:
	if plot_id < 0 or plot_id >= plots.size():
		return
	# A city lives on exactly one plot: a stale record of the same save elsewhere goes back to being a town.
	for i: int in range(plots.size()):
		var other: Dictionary = plots[i]
		if i != plot_id and str(other["status"]) == "player" and str(other.get("save", "")) == save_path:
			other["status"] = "free"
			other["pop"] = 0
			other["save"] = ""
			other["name"] = place_name(i)
			other.erase("plan")
			other.erase("plan_saved_at")
			other.erase("plan_version")
			other.erase("plan_population")
			other.erase("plan_route_edges")
			other.erase("plan_route_rect")
	var p: Dictionary = plots[plot_id]
	p["status"] = "player"
	p["name"] = city_name
	p["pop"] = pop
	p["skyline"] = skyline
	p["save"] = save_path
	if not stats.is_empty():
		p["stats"] = stats
	current_plot = plot_id


## One project for the whole region: an airport that every city of the region profits from once it is paid for. The cities build it over
## time; the player's cities can pay a share. Everything you put in is kept in project_players (plot id -> money).
const PROJECT_COST: int = 300000
var project_funded: int = 0
var project_players: Dictionary = {}
## Shared mega projects finished in the region: id -> the plot that built it.
var mega: Dictionary = {}


func project_done() -> bool:
	return project_funded >= PROJECT_COST


## Pays money into the airport. Returns what was really taken (never more than is missing).
func contribute(plot_id: int, amount: int) -> int:
	var put: int = clampi(amount, 0, PROJECT_COST - project_funded)
	if put <= 0:
		return 0
	project_funded += put
	project_players[plot_id] = int(project_players.get(plot_id, 0)) + put
	return put


## What the plots next door tell this city: trade only (supply, markets, visitors, workers, resources).
## Each city stands alone — no smoke, noise, roads, power lines or pipes cross a border.
func apply_to_world(world: SimWorld) -> void:
	var plot_id: int = world.wide.plot_id
	for nb: Dictionary in neighbours_of(plot_id):
		if world.neighbours.city_names.has(str(nb["side"])) and not str(nb["name"]).is_empty():
			world.neighbours.city_names[str(nb["side"])] = str(nb["name"])
	var empty: Array[String] = empty_sides(plot_id)
	if empty != world.wide.empty_sides:
		world.wide.empty_sides = empty
		world.neighbours.refresh_connections(world)
		world.utilities.dirty = true
	world.wide.region_bonus = trade_partners(plot_id)
	world.wide.neighbour_supply = supply_by_side(plot_id)
	for what: String in TRADED:
		world.wide.region_exports[what] = sold_by(plot_id, what)
	world.wide.market_capacity = market_capacity(plot_id) if computer_towns else {}
	world.wide.air_drift = 0.0
	var visit: Dictionary = visit_numbers(plot_id)
	world.wide.visitor_pool = int(visit["people"])
	world.wide.goods_demand = int(visit["goods"]) if computer_towns else -1
	world.wide.regional_airport = project_done()
	world.wide.region_towns = plots.filter(func(q: Dictionary) -> bool: return str(q["status"]) == "town").size() if computer_towns else 0
	world.wide.region_projects = mega.keys().filter(func(id: Variant) -> bool: return int(mega[id]) != plot_id)
	var market: Dictionary = worker_market(plot_id)
	world.wide.neighbour_openings = int(market["openings"])
	world.wide.neighbour_seekers = int(market["seekers"])
	world.wide.region_demand = resource_demand(plot_id)
	if world.wide.resources.richness.is_empty() and not world.wide.resources.has_layers():
		world.wide.resources.richness = plot_richness(plot_id)


## What the plots next door can learn about a city: people, jobs, spare power and water, goods, air.
static func stats_of(world: SimWorld) -> Dictionary:
	var jobs: int = 0
	for v: Variant in world.demand_model.jobs_by_kind.values():
		jobs += int(v)
	return {
		"people": world.demand_model.pop_total, "jobs": jobs,
		"power_spare": maxi(0, world.neighbours.own_spare(world, "power_plant")),
		"water_spare": maxi(0, world.neighbours.own_spare(world, "water_source")),
		"goods": roundi(float(jobs) * 0.1),
		"air": world.civics.avg_air,
	}


## Writes a city into the region: its crossings, its numbers, its skyline.
func record_world(world: SimWorld, save_path: String) -> void:
	# The plot is as big as the city that was saved, also when an older save is loaded again.
	var id: int = world.wide.plot_id
	if id >= 0 and id < plots.size() and world.wide.land_from_region:
		var rect: Rect2i = world.wide.land_rect
		if rect.get_area() == 0:
			rect = plots[id].get("first_rect", plots[id]["rect"]) as Rect2i
		_set_rect(plots[id], rect)
	for project: String in MegaProjects.region_unique(world):
		if MegaProjects.finished(world, project):
			mega[project] = world.wide.plot_id
		elif int(mega.get(project, -1)) == world.wide.plot_id:
			mega.erase(project) # bulldozed
	set_ports(world.wide.plot_id, collect_ports(world, world.wide.plot_id))
	record_city(world.wide.plot_id, world.city_name, world.demand_model.pop_total, RegionMap.skyline_from_world(world), save_path, RegionMap.stats_of(world))
	if id >= 0 and id < plots.size():
		plots[id]["plan"] = plan_from_world(world)
		# Only a city cut from this region can give exact geographical
		# border positions. Standalone maps are scaled to fit their plot.
		var edges: Dictionary = _route_edges(world.road_graph, world.transit.tracks, Vector2i(world.width, world.height))
		_set_preview_edges(id, edges, world.wide.land_from_region and world.wide.region_seed == seed_value and Vector2i(world.width, world.height) == plot_dims(id))
		plots[id]["plan_version"] = PLAN_PAINT_VERSION
		# A live snapshot supersedes older saved previews. Do not let the
		# title screen subsequently rewind the city to its previous autosave.
		plots[id]["plan_saved_at"] = Time.get_unix_time_from_system()
		plots[id].erase("plan_population")
	update_imports(world)


## A compact top-down record of actual terrain, building footprints, highways and railway.
## Painting from tiles keeps the main menu cheap even with many saved cities.
static func plan_from_world(world: SimWorld) -> PackedByteArray:
	return _paint_plan(world.terrain, [world.buildings, world.services.service_buildings, world.utilities.utility_buildings], world.road_graph, world.transit.tracks)


## A region preview and its Go to city action must refer to the same city.
## Legacy saves can have unset region/plot IDs; the recorded path and name
## identify those saves. An explicitly different region or plot never matches.
func _matches_plot_save(plot_id: int, data: Dictionary) -> bool:
	if data.is_empty() or str(data.get("city_name", "")) != str(plots[plot_id]["name"]):
		return false
	var runtime: Dictionary = data.get("runtime", {})
	var wide: Dictionary = runtime.get("wide", {})
	return int(wide.get("region_seed", 0)) in [0, seed_value] and int(wide.get("plot_id", -1)) in [-1, plot_id]


## Read the newest matching save for this plot, not just the newest filename.
## Do not bind the city until its identity has been checked.
func load_plot_city(plot_id: int) -> SimWorld:
	if plot_id < 0 or plot_id >= plots.size():
		return null
	var p: Dictionary = plots[plot_id]
	var path: String = str(p.get("save", ""))
	if str(p["status"]) != "player" or path.is_empty():
		return null
	for candidate: String in SaveFiles.newest_paths(path):
		var data: Dictionary = SaveLoad.read_city_data(candidate)
		if not _matches_plot_save(plot_id, data):
			continue
		var city: SimWorld = SaveLoad.load_from_dict(data)
		if city != null:
			# A linked legacy save must stay on the selected plot, rather
			# than being assigned a different free plot by WorldHost.
			city.wide.region_seed = seed_value
			city.wide.plot_id = plot_id
			return city
	return null


## Fill a missing preview or refresh one older than a matching saved city, without
## ticking, binding or rewriting that city. Keep a known newer live plan or the old
## real skyline when no usable newer snapshot exists. The timestamp and population
## are optional preview metadata; the region's trade/settlement numbers are untouched.
func backfill_plot_plan(plot_id: int) -> bool:
	if plot_id < 0 or plot_id >= plots.size():
		return false
	var p: Dictionary = plots[plot_id]
	var old: PackedByteArray = p.get("plan", PackedByteArray())
	var path: String = str(p.get("save", ""))
	if str(p["status"]) != "player" or path.is_empty():
		return false
	var known_at: float = float(p.get("plan_saved_at", 0.0)) if old.size() == PLAN_SIZE * PLAN_SIZE else 0.0
	for candidate: String in SaveFiles.newest_paths(path):
		var header: Dictionary = SaveLoad.read_header(candidate)
		var saved_at: float = float(header.get("saved_at", 0.0))
		# Old JSON or old region files with no timestamp can still be decoded.
		if known_at > 0.0 and (saved_at < known_at or (saved_at == known_at and int(p.get("plan_version", 1)) >= PLAN_PAINT_VERSION)):
			continue
		var data: Dictionary = SaveLoad.read_city_data(candidate)
		if not _matches_plot_save(plot_id, data):
			continue
		var edges: Dictionary = {}
		var plan: PackedByteArray = plan_from_saved_data(data, edges)
		if plan.size() == PLAN_SIZE * PLAN_SIZE:
			p["plan"] = plan
			var wide: Dictionary = (data.get("runtime", {}) as Dictionary).get("wide", {})
			var dims: Vector2i = Vector2i(int(data.get("width", 0)), int(data.get("height", 0)))
			var rect: Rect2i = wide.get("land_rect", Rect2i())
			_set_preview_edges(plot_id, edges, bool(wide.get("land_from_region", false)) and int(wide.get("region_seed", 0)) == seed_value and int(wide.get("plot_id", -1)) == plot_id and dims == plot_dims(plot_id) and (not rect.has_area() or rect == p["rect"]))
			p["plan_version"] = PLAN_PAINT_VERSION
			p["plan_saved_at"] = saved_at
			if header.has("population"):
				p["plan_population"] = int(header["population"])
			else:
				p.erase("plan_population")
			return true
	return false


## Only decode data required by the map: height samples, footprint records, road IDs,
## railway tiles. No simulation systems or routing graph are initialized.
static func plan_from_saved_data(data: Dictionary, out_edges: Dictionary = {}) -> PackedByteArray:
	var w: int = int(data.get("width", 0))
	var h: int = int(data.get("height", 0))
	if w <= 0 or h <= 0:
		return PackedByteArray()
	var layers: Dictionary = data.get("layers", {})
	var heights: PackedFloat32Array = SaveLoad._bytes(layers.get("terrain")).to_float32_array()
	var roads: PackedByteArray = SaveLoad._bytes(layers.get("roads"))
	if heights.size() != (w + 1) * (h + 1) or roads.size() != w * h:
		return PackedByteArray()
	var terrain_cfg: Dictionary = Tuning.load_from_file().get("terrain", {})
	var terrain: TerrainMap = TerrainMap.new(w, h, 8.0, 32, float(terrain_cfg.get("sea_level", 0.0)))
	terrain.heights = heights
	var items: Array[Dictionary] = []
	for key: String in ["buildings", "service_buildings", "utility_buildings"]:
		items.append(SaveLoad._restore_items(data.get(key, {})))
	# Use the existing road graph's read-only span queries, without building
	# a routing graph or allocating a map-sized road layer.
	var road_graph: RoadGraph = RoadGraph.new(1, 1)
	var road_defs: Dictionary = road_graph.road_defs
	var by_id: Dictionary = {}
	for kind: String in road_defs:
		by_id[int((road_defs[kind] as Dictionary).get("id", 0))] = kind
	for i: int in range(roads.size()):
		if roads[i] > 0 and by_id.has(int(roads[i])):
			road_graph.road_tiles[Vector2i(i % w, i / w)] = by_id[int(roads[i])]
	var runtime: Dictionary = data.get("runtime", {})
	var extras: Dictionary = runtime.get("road_extras", {})
	road_graph.extras.span = extras.get("span", {})
	road_graph.extras.levels = extras.get("levels", {})
	var transit: Dictionary = runtime.get("transit", {})
	out_edges.merge(_route_edges(road_graph, transit.get("tracks", {}), Vector2i(w, h)), true)
	return _paint_plan(terrain, items, road_graph, transit.get("tracks", {}))


## Exact boundary tiles, separate from the 96x96 downsampled paint.
## A route tile touching an edge does not prove a cross-border link.
static func _route_edges(roads: RoadGraph, tracks: Dictionary, dims: Vector2i) -> Dictionary:
	var highway: Array[Vector2i] = []
	var rail: Dictionary = {}
	for tile: Vector2i in roads.road_tiles:
		if _on_plot_edge(tile, dims) and RoadGraph.is_highway(roads.get_road_type(tile)):
			highway.append(tile)
	for mode: String in TransitSystem.RAILWAY_MODES:
		for tile: Vector2i in tracks.get(mode, {}):
			if _on_plot_edge(tile, dims):
				rail[tile] = true
	var train: Array[Vector2i] = []
	train.assign(rail.keys())
	return {"highway": highway, "rail": train}


static func _on_plot_edge(tile: Vector2i, dims: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, dims).has_point(tile) and (tile.x == 0 or tile.y == 0 or tile.x == dims.x - 1 or tile.y == dims.y - 1)


func _set_preview_edges(id: int, edges: Dictionary, aligned: bool) -> void:
	var p: Dictionary = plots[id]
	if aligned:
		p["plan_route_edges"] = edges
		p["plan_route_rect"] = p["rect"]
	else:
		p.erase("plan_route_edges")
		p.erase("plan_route_rect")


## Project only recorded route ends belonging to aligned neighbour plots.
## Unlike ports_into(), these are display metadata and never lay a stub.
func preview_route_entries(plot_id: int) -> Dictionary:
	var out: Dictionary = {"highway": [], "rail": []}
	if plot_id < 0 or plot_id >= plots.size():
		return out
	var origin: Vector2i = plot_origin(plot_id)
	var mine: Rect2i = Rect2i(origin, plot_dims(plot_id))
	for nb: Dictionary in neighbours_of(plot_id):
		var other: int = int(nb["id"])
		var p: Dictionary = plots[other]
		if str(p["status"]) != "player" or p.get("plan_route_rect") != p["rect"]:
			continue
		var edges: Dictionary = p.get("plan_route_edges", {})
		var other_origin: Vector2i = plot_origin(other)
		var other_dims: Vector2i = plot_dims(other)
		for kind: String in ["highway", "rail"]:
			for tile: Vector2i in edges.get(kind, []):
				if not _on_plot_edge(tile, other_dims):
					continue
				var g: Vector2i = other_origin + tile
				for delta: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var into: Vector2i = g + delta
					if mine.has_point(into) and not out[kind].has(into - origin):
						out[kind].append(into - origin)
	return out


static func _paint_plan(terrain: TerrainMap, groups: Array[Dictionary], roads: RoadGraph, tracks: Dictionary) -> PackedByteArray:
	var plan: PackedByteArray = PackedByteArray()
	plan.resize(PLAN_SIZE * PLAN_SIZE)
	var w: int = terrain.width
	var h: int = terrain.height
	for y: int in range(PLAN_SIZE):
		for x: int in range(PLAN_SIZE):
			var height: float = terrain.get_tile_height(x * w / PLAN_SIZE, y * h / PLAN_SIZE)
			plan[y * PLAN_SIZE + x] = 1 if height < terrain.sea_level else (2 if height > 12.0 else 0)
	for items: Dictionary in groups:
		for value: Variant in items.values():
			var b: Dictionary = value as Dictionary
			var origin: Vector2i = b["origin"] as Vector2i
			var size: Vector2i = b["size"] as Vector2i
			var lo: Vector2i = Vector2i(origin.x * PLAN_SIZE / w, origin.y * PLAN_SIZE / h)
			var hi: Vector2i = Vector2i(ceili(float(origin.x + size.x) * PLAN_SIZE / w), ceili(float(origin.y + size.y) * PLAN_SIZE / h))
			var height_m: float = float(b.get("height_m", 0.0))
			var shade: int = 3
			if str(b.get("category", "")) == "park":
				shade = PLAN_OPEN_SPACE
			elif height_m >= 30.0:
				shade = PLAN_HIGHRISE
			elif height_m >= 12.0:
				shade = PLAN_MIDRISE
			for y: int in range(maxi(0, lo.y), mini(PLAN_SIZE, hi.y)):
				for x: int in range(maxi(0, lo.x), mini(PLAN_SIZE, hi.x)):
					var i: int = y * PLAN_SIZE + x
					var old: int = int(plan[i])
					# Several footprints may share a single sample. Keep the tallest
					# recorded building, and paint open space only in unused samples.
					if old <= 2 or old == PLAN_OPEN_SPACE or (shade != PLAN_OPEN_SPACE and shade > old):
						plan[i] = shade
	for tile: Vector2i in roads.road_tiles:
		_paint_plan_tile(plan, terrain, tile, 4 if RoadGraph.is_highway(roads.get_road_type(tile)) else 5)
	# At a crossing the ground road owns the tile. The real bridge/tunnel
	# continues through a span stored separately, just as in the road mesh.
	for tile_v: Variant in roads.extras.span:
		if not tile_v is Vector2i:
			continue
		var tile: Vector2i = tile_v
		var axis: int = int(roads.extras.span[tile])
		if axis < 0 or axis >= RoadGraph.DIRS.size():
			continue
		var flanks: Array[Vector2i] = roads.span_flanks(tile)
		if not flanks.is_empty():
			_paint_plan_tile(plan, terrain, tile, 4 if RoadGraph.is_highway(roads.get_road_type(flanks[0])) else 5)
	for mode: String in TransitSystem.RAILWAY_MODES:
		for tile: Vector2i in tracks.get(mode, {}):
			_paint_plan_tile(plan, terrain, tile, 6)
	return plan


static func _paint_plan_tile(plan: PackedByteArray, terrain: TerrainMap, tile: Vector2i, color: int) -> void:
	if terrain.in_tile_bounds(tile.x, tile.y):
		var x: int = tile.x * PLAN_SIZE / terrain.width
		var y: int = tile.y * PLAN_SIZE / terrain.height
		# Do not let a minor road hide a highway or railway in the same sample cell.
		var old: int = int(plan[y * PLAN_SIZE + x])
		if (old == 4 and color == 6) or (old == 6 and color == 4):
			plan[y * PLAN_SIZE + x] = PLAN_HIGHWAY_RAIL
		elif old != PLAN_HIGHWAY_RAIL and old != 6 and (old != 4 or color == 6):
			plan[y * PLAN_SIZE + x] = color


## Other towns grow a little each month, with their own random numbers.
func step_month() -> void:
	month += 1
	if not project_done():
		# The towns the computer runs put a little into the shared airport every month.
		var gift: int = 0
		for q: Dictionary in plots:
			if str(q["status"]) == "town":
				gift += int(q["pop"]) / 20
		project_funded = mini(PROJECT_COST, project_funded + gift)
	for p: Dictionary in plots:
		if str(p["status"]) == "town":
			var pop: int = int(p["pop"])
			var h: int = (int(p["seed"]) * 2654435761 + month * 40503) & 0x7fffffff
			var grow: float = 0.002 + float(h % 100) / 100.0 * 0.006
			p["pop"] = mini(60000, pop + maxi(1, roundi(float(pop) * grow)))
			if month % 12 == 0:
				p["skyline"] = skyline_for_population(int(p["pop"]), int(p["seed"]))


## Real silhouette of a city seen from the south: the tallest building in each column.
static func skyline_from_world(world: SimWorld) -> PackedFloat32Array:
	var bins: PackedFloat32Array = PackedFloat32Array()
	bins.resize(SKYLINE_BINS)
	for b_v: Variant in world.buildings.values():
		var b: Dictionary = b_v as Dictionary
		var o: Vector2i = b["origin"] as Vector2i
		var bin: int = clampi(o.x * SKYLINE_BINS / maxi(1, world.width), 0, SKYLINE_BINS - 1)
		bins[bin] = maxf(bins[bin], clampf(float(b.get("height_m", 6.0)) / MAX_SKYLINE_M, 0.02, 1.0))
	return bins


static func skyline_for_population(pop: int, p_seed: int) -> PackedFloat32Array:
	var bins: PackedFloat32Array = PackedFloat32Array()
	bins.resize(SKYLINE_BINS)
	var tall: float = clampf(log(float(maxi(pop, 50))) / log(60000.0), 0.08, 1.0)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = p_seed
	for i: int in range(SKYLINE_BINS):
		var centre: float = 1.0 - absf(float(i) - float(SKYLINE_BINS) * 0.5) / (float(SKYLINE_BINS) * 0.5)
		bins[i] = clampf(tall * (0.18 + 0.82 * centre) * rng.randf_range(0.35, 1.0), 0.02, 1.0)
	return bins


func link_index(a: int, b: int, kind: String) -> int:
	var lo: int = mini(a, b)
	var hi: int = maxi(a, b)
	for i: int in range(links.size()):
		if int(links[i]["a"]) == lo and int(links[i]["b"]) == hi and str(links[i]["kind"]) == kind:
			return i
	return -1


## Draws a link between two plots, or takes it away when it is already there. Returns true when it was added.
func toggle_link(a: int, b: int, kind: String) -> bool:
	if a == b or a < 0 or b < 0 or a >= plots.size() or b >= plots.size() or kind not in ["road", "rail"]:
		return false
	var at: int = link_index(a, b, kind)
	if at >= 0:
		links.remove_at(at)
		return false
	links.append({"a": mini(a, b), "b": maxi(a, b), "kind": kind})
	return true


func to_dict() -> Dictionary:
	var arr: Array = []
	for p: Dictionary in plots:
		arr.append(p.duplicate(true))
	return {"seed": seed_value, "plots": arr, "current": current_plot, "month": month, "computer_towns": computer_towns, "land_version": land_version, "project_funded": project_funded, "project_players": project_players.duplicate(), "mega": mega.duplicate(), "links": links.duplicate(true), "layout": layout, "cols": cols, "rows": rows, "samples_done": samples_done}


func from_dict(d: Dictionary) -> void:
	seed_value = int(d.get("seed", 1))
	plots.clear()
	for p_v: Variant in (d.get("plots", []) as Array):
		plots.append((p_v as Dictionary).duplicate(true))
	current_plot = int(d.get("current", -1))
	month = int(d.get("month", 0))
	computer_towns = bool(d.get("computer_towns", true))
	project_funded = int(d.get("project_funded", 0))
	project_players = (d.get("project_players", {}) as Dictionary).duplicate()
	mega = (d.get("mega", {}) as Dictionary).duplicate()
	layout = str(d.get("layout", "pack"))
	cols = int(d.get("cols", COLS))
	rows = int(d.get("rows", ROWS))
	samples_done = bool(d.get("samples_done", false))
	links.clear()
	for l_v: Variant in (d.get("links", []) as Array):
		var l: Dictionary = l_v as Dictionary
		if l.has("a") and l.has("b") and str(l.get("kind", "")) in ["road", "rail"]:
			links.append({"a": int(l["a"]), "b": int(l["b"]), "kind": str(l["kind"])})
	for p: Dictionary in plots:
		_set_dims(p)
	_rename_numbered_plots()
	# A region saved before V3-500 moves to the varied landscape only while the player has no city on it.
	var built: bool = plots.any(func(p: Dictionary) -> bool: return str(p.get("status", "")) == "player")
	land_version = int(d.get("land_version", 1 if built else 2))


## Plots made before the shared landscape only had a square "size"; the shape on the region map is what counts now.
func _set_dims(p: Dictionary) -> void:
	var cells: Vector2i = (p["rect"] as Rect2i).size
	p["w"] = cells.x * RegionLand.CELL_TILES
	p["h"] = cells.y * RegionLand.CELL_TILES
	p["size"] = int(p["w"])


## Width and height in tiles of the city map on a plot.
func plot_dims(plot_id: int) -> Vector2i:
	var p: Dictionary = plots[plot_id]
	return Vector2i(int(p["w"]), int(p["h"]))


## Where the plot's top left corner lies in the one landscape of the region, in tiles.
func plot_origin(plot_id: int) -> Vector2i:
	return (plots[plot_id]["rect"] as Rect2i).position * RegionLand.CELL_TILES


const STORE_DIR: String = "user://regions"


static func store_path(region_seed: int) -> String:
	return STORE_DIR.path_join("region_%d.dat" % region_seed)


## Read a usable saved region without generating a new landscape.
static func load_saved(region_seed: int) -> RegionMap:
	var r: RegionMap = RegionMap.new()
	var file: FileAccess = FileAccess.open(store_path(region_seed), FileAccess.READ)
	if file != null:
		var parsed: Variant = bytes_to_var(file.get_buffer(file.get_length()))
		if parsed is Dictionary and not ((parsed as Dictionary).get("plots", []) as Array).is_empty():
			r.from_dict(parsed as Dictionary)
			# An older region of many plots that holds no city of the player's gives way to the nine-plot region.
			if r.layout == "natural" or region_seed == RegionLand.MUMBAI_SEED or r.player_cities() > 0:
				return r
	return null


static func load_or_create(region_seed: int) -> RegionMap:
	var r: RegionMap = load_saved(region_seed)
	if r != null:
		# A region made before the samples existed gets them once, on land nobody has built on.
		if RegionSamples.assign(r):
			r.save()
		return r
	r = RegionMap.new()
	if region_seed == RegionLand.MUMBAI_SEED:
		r.generate(region_seed)
	else:
		r.generate_natural(region_seed)
		RegionCatalog.name_plots(r)
		RegionSamples.assign(r)
	return r


func save() -> bool:
	DirAccess.make_dir_recursive_absolute(STORE_DIR)
	var file: FileAccess = FileAccess.open(store_path(seed_value), FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(var_to_bytes(to_dict()))
	return true
