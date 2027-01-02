class_name TestNetworkTouch
extends RefCounted
## A building beside only a highway does not reach anyone, and the game says how to fix it.


static func run(check: Callable) -> void:
	var w: SimWorld = SimWorld.new(5, 64, 64)
	w.terrain.heights.fill(2.0)
	w.cheats.set_flag(w, "unlimited_money", true)
	w.command_bus.place_road(Vector2i(4, 30), Vector2i(60, 30), "highway")
	w.command_bus.place_road(Vector2i(10, 40), Vector2i(50, 40), "road")
	var by_highway: Array[Vector2i] = [Vector2i(20, 29), Vector2i(21, 29), Vector2i(20, 28), Vector2i(21, 28)]
	var by_street: Array[Vector2i] = [Vector2i(20, 39), Vector2i(21, 39), Vector2i(20, 38), Vector2i(21, 38)]
	var nowhere: Array[Vector2i] = [Vector2i(20, 10), Vector2i(21, 10)]
	check.call(not NetworkTouch.touches(w, by_highway, "service"), "Network: a building beside only a highway is not connected")
	check.call(NetworkTouch.only_highway_beside(w, by_highway), "Network: the game knows it is the highway that is beside it")
	check.call(NetworkTouch.touches(w, by_street, "service") and not NetworkTouch.only_highway_beside(w, by_street), "Network: a building beside a street is connected")
	check.call(not NetworkTouch.touches(w, nowhere, "service") and not NetworkTouch.only_highway_beside(w, nowhere), "Network: a building in the open is not connected")
	check.call(NetworkTouch.preview_hint(w, by_highway).contains("highway") and NetworkTouch.preview_hint(w, by_highway).contains("drag"), "Network: the hint says how to join a street to the highway")
	check.call(NetworkTouch.preview_hint(w, nowhere).contains("Not beside a road"), "Network: the old hint stays for open land")
	var plant_tiles: Array[Vector2i] = [Vector2i(20, 37), Vector2i(21, 37)]
	check.call(NetworkTouch.touches(w, plant_tiles, "power_plant"), "Network: a plant reaches a street a few tiles away")
	var plant_hw: Array[Vector2i] = [Vector2i(20, 27), Vector2i(21, 27)]
	check.call(not NetworkTouch.touches(w, plant_hw, "power_plant"), "Network: a plant does not reach a street through a highway")
