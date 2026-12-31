class_name TerrainBrushPlan
extends RefCounted
## Immutable preview of a terrain stroke. Heights are corner samples, not tile
## centres. The caller supplies corner protection and the configured price.
## No map change happens until apply(), and a stale preview is rejected.

static func make(terrain: TerrainMap, mode: String, tiles: Array[Vector2i], strength: float,
		price_per_tile: int, free: bool, locked: Callable = Callable(),
		step: float = 1.5, depth: float = 4.0, min_height: float = -14.0,
		max_height: float = 120.0) -> Dictionary:
	var plan: Dictionary = {"before": {}, "after": {}, "cost": 0, "reason": ""}
	if not mode in ["raise", "lower", "level", "smooth", "river", "lake"]:
		plan["reason"] = "Unknown terrain tool"
		return plan
	if not is_finite(step) or not is_finite(depth) or not is_finite(min_height) or not is_finite(max_height) or min_height > max_height or step < 0.0 or depth < 0.0:
		plan["reason"] = "Invalid terrain brush parameters"
		return plan
	if not is_finite(strength) or strength <= 0.0:
		plan["reason"] = "Brush strength must be positive"
		return plan
	var amount: float = clampf(strength, 0.0, 1.0)
	var footprint: Dictionary = {}
	var corners: Dictionary = {}
	for tile: Vector2i in tiles:
		if not terrain.in_tile_bounds(tile.x, tile.y):
			continue
		footprint[tile] = true
		for y: int in range(2):
			for x: int in range(2):
				var corner: Vector2i = tile + Vector2i(x, y)
				if not locked.is_valid() or not bool(locked.call(corner.x, corner.y)):
					corners[corner] = true
	if corners.is_empty():
		plan["reason"] = "No editable land"
		return plan
	var average: float = 0.0
	for c: Vector2i in corners:
		average += terrain.get_corner_height(c.x, c.y)
	average /= float(corners.size())
	var before: Dictionary = plan["before"]
	var after: Dictionary = plan["after"]
	for c: Vector2i in corners:
		var old: float = terrain.get_corner_height(c.x, c.y)
		var target: float = old
		match mode:
			"raise":
				target += step * amount
			"lower":
				target -= step * amount
			"level":
				target = lerpf(old, average, amount)
			"smooth":
				var sum: float = 0.0
				for y: int in range(-1, 2):
					for x: int in range(-1, 2):
						sum += terrain.get_corner_height(c.x + x, c.y + y)
				target = lerpf(old, sum / 9.0, 0.6 * amount)
			"river", "lake":
				# Cut to water in one stroke, including on hills. Strength
				# controls depth below sea level rather than an unreliable lerp.
				target = minf(old, terrain.sea_level - depth * amount)
		target = clampf(target, min_height, max_height)
		# Match the actual PackedFloat32Array storage before quoting or inverting.
		target = PackedFloat32Array([target])[0]
		if target != old:
			before[c] = old
			after[c] = target
	var charged_tiles: int = 0
	for t: Vector2i in footprint:
		if after.has(t) or after.has(t + Vector2i.RIGHT) or after.has(t + Vector2i.DOWN) or after.has(t + Vector2i.ONE):
			charged_tiles += 1
	plan["cost"] = 0 if free else charged_tiles * maxi(0, price_per_tile)
	if after.is_empty():
		plan["reason"] = "Nothing changed"
	return plan


## Atomically applies a quoted stroke; caller updates funds and dependent layers.
## Recheck every affected corner before changing any height.
static func apply(terrain: TerrainMap, plan: Dictionary, locked: Callable = Callable()) -> bool:
	var before: Dictionary = plan["before"]
	var after: Dictionary = plan["after"]
	if after.is_empty() or before.size() != after.size():
		return false
	for c: Vector2i in after:
		if not before.has(c) or c.x < 0 or c.y < 0 or c.x > terrain.width or c.y > terrain.height:
			return false
		if locked.is_valid() and bool(locked.call(c.x, c.y)):
			return false
		if not is_finite(float(after[c])) or not is_finite(float(before[c])):
			return false
		if terrain.get_corner_height(c.x, c.y) != float(before[c]):
			return false
	for c: Vector2i in after:
		terrain.set_corner_height(c.x, c.y, float(after[c]))
	return true


## Returns an inverse plan; it can be refused if construction now occupies the land.
static func inverse(plan: Dictionary) -> Dictionary:
	return {"before": (plan["after"] as Dictionary).duplicate(),
		"after": (plan["before"] as Dictionary).duplicate(),
		"cost": -int(plan["cost"]), "reason": ""}
