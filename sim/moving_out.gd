class_name MovingOut
extends RefCounted
## Why people and companies stay away or leave although there is room: high taxes, and a mayor nobody likes.
##
## Every plot has its own patience, fixed by where it lies. "Pressure" is the share of plots that has had enough: at 0.2 one home in
## five empties and stays empty until things get better. So bad choices cost a clear part of the city, and never all of it.

## The monthly check goes past every building, so the pressure of every ordinary tax rate is looked up beforehand.
var _world: SimWorld
var _table: PackedFloat32Array = PackedFloat32Array()
var _in_districts: bool = false
var _calm: bool = true


func _init(world: SimWorld) -> void:
	_world = world
	_in_districts = not world.wide.districts.districts.is_empty()
	for cat: int in range(4):
		for tier: int in range(4):
			_table.append(pressure(world, cat, world.demand_model.get_tax_rate(cat, maxi(1, tier))) if cat > 0 else 0.0)
			_calm = _calm and _table[-1] == 0.0
	for kind_v: Variant in world.demand_model.kind_tax.values():
		_calm = _calm and pressure(world, Zones.Category.COMMERCIAL, float(kind_v)) == 0.0


## Has this building's owner had enough of the taxes or the mayor?
func is_fed_up(b: Dictionary) -> bool:
	if _calm and not _in_districts:
		return false
	var cat: int = b["zone_cat"]
	var origin: Vector2i = b["origin"]
	if _in_districts or _world.demand_model.kind_tax.has(b.get("kind", "")):
		return has_had_enough(_world, cat, origin, tax_at(_world, origin, _world.demand_model.tax_for(b)))
	return patience(origin) < _table[cat * 4 + clampi(b.get("tier", 1), 1, 3)]


## Share (0..max_share) of the people or companies paying this tax that stay away.
static func pressure(world: SimWorld, cat: int, tax: float) -> float:
	if world.demand_model.force_high:
		return 0.0
	var cfg: Dictionary = world.tuning.get("moving_out", {}) as Dictionary
	var out: float = maxf(0.0, tax - float(cfg.get("tax_ok_until", 10.0))) * float(cfg.get("per_tax_point", 0.035))
	if cat == Zones.Category.RESIDENTIAL:
		out += rating_pressure(world.civics.rating, cfg)
	return clampf(out, 0.0, float(cfg.get("max_share", 0.5)))


## Homes also look at the mayor: below "ok" the share rises evenly to its highest at a rating of 0.
static func rating_pressure(rating: float, cfg: Dictionary) -> float:
	var ok: float = maxf(1.0, float(cfg.get("rating_ok_from", 30.0)))
	return clampf((ok - rating) / ok, 0.0, 1.0) * float(cfg.get("rating_share", 0.2))


## 0..1, always the same for one place, spread evenly over the city.
static func patience(origin: Vector2i) -> float:
	return float(hash(origin) % 1000) / 1000.0


static func has_had_enough(world: SimWorld, cat: int, origin: Vector2i, tax: float) -> bool:
	return patience(origin) < pressure(world, cat, tax)


## Not everybody packs on the same day: the last ones go a year after the first.
static func months_until_leaving(origin: Vector2i, abandon_months: int) -> int:
	return abandon_months + hash(origin * 7 + Vector2i(3, 5)) % 12


## The tax at a place, with the district's own rate.
static func tax_at(world: SimWorld, origin: Vector2i, rate: float) -> float:
	var districts: DistrictsSystem = world.wide.districts
	return rate if districts.districts.is_empty() else maxf(0.0, rate + districts.tax_mod_at(origin))


## Low taxes bring extra room for homes and companies before the city needs new attractions; 1.0 at the normal rate and above.
static func low_tax_room(world: SimWorld, cat: int) -> float:
	var cfg: Dictionary = world.tuning.get("moving_out", {}) as Dictionary
	return 1.0 + maxf(0.0, 9.0 - average_tax(world, cat)) * float(cfg.get("room_per_low_tax_point", 0.02))


static func average_tax(world: SimWorld, cat: int) -> float:
	var sum: float = 0.0
	for tier: int in range(1, 4):
		sum += world.demand_model.get_tax_rate(cat, tier)
	return sum / 3.0
