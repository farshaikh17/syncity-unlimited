# NOT RUN — statically verified against branch claude/final; not executed in Godot.
# Project path: res://sim/trade_prices.gd
class_name TradePrices
extends RefCounted
## Trade prices that drift with what is sold and wanted, plus rolling history,
## trend reporting, and bounded regional market shocks.
## ResourceSystem moves coal, oil, ore and food prices with it each month.

const GOODS: Array[String] = ["power", "water", "coal", "oil", "ore", "food"]
const DEFAULT_BASE_PRICES: Dictionary = {
	"power": 10.0,
	"water": 8.0,
	"coal": 12.0,
	"oil": 18.0,
	"ore": 15.0,
	"food": 9.0,
}
const MIN_MULTIPLIER: float = 0.70
const MAX_MULTIPLIER: float = 1.30
const MAX_MONTHLY_DRIFT: float = 0.03
const IDLE_RETURN_STEP: float = 0.015
const BALANCED_RETURN_STEP: float = 0.005
const ACTIVE_MEAN_REVERSION: float = 0.004
const MARKET_DEPTH: float = 100.0
const EPSILON: float = 0.000000001
const HISTORY_MONTHS: int = 12
const MAX_SHOCK_DELTA: float = 0.25
const MAX_SHOCK_MONTHS: int = 12
const TREND_THRESHOLD: float = 0.004

var _base_prices: Dictionary = {}
var _multipliers: Dictionary = {}
var _last_deltas: Dictionary = {}
var _history: Dictionary = {} # good -> Array[float] of recent effective multipliers
var _shocks: Array[Dictionary] = [] # active regional price shocks
var _months_elapsed: int = 0


func _init() -> void:
	setup(DEFAULT_BASE_PRICES)


static func _clean_non_negative(raw_value: Variant) -> float:
	var t: int = typeof(raw_value)
	if t != TYPE_INT and t != TYPE_FLOAT:
		return 0.0
	var value: float = float(raw_value)
	if is_nan(value) or is_inf(value) or value < 0.0:
		return 0.0
	return value


func setup(base_prices: Dictionary) -> void:
	_base_prices.clear()
	_multipliers.clear()
	_last_deltas.clear()
	_history.clear()
	_shocks.clear()
	_months_elapsed = 0
	for good: String in GOODS:
		var base_val: float = float(DEFAULT_BASE_PRICES[good])
		if base_prices.has(good):
			base_val = _clean_non_negative(base_prices[good])
		_base_prices[good] = base_val
		_multipliers[good] = 1.0
		_last_deltas[good] = 0.0
		_history[good] = [1.0]


func step_month(sold: Dictionary, wanted: Dictionary) -> void:
	_months_elapsed += 1
	var shock_deltas: Dictionary = _tick_shocks()
	for good: String in GOODS:
		var sold_amt: float = _clean_non_negative(sold.get(good, 0.0))
		var wanted_amt: float = _clean_non_negative(wanted.get(good, 0.0))
		var current_mult: float = float(_multipliers.get(good, 1.0))
		var max_step: float = minf(MAX_MONTHLY_DRIFT, current_mult * MAX_MONTHLY_DRIFT)
		var total_vol: float = sold_amt + wanted_amt
		var new_mult: float = current_mult

		if total_vol <= EPSILON:
			new_mult = move_toward(current_mult, 1.0, minf(IDLE_RETURN_STEP, max_step))
		else:
			var imbalance: float = (wanted_amt - sold_amt) / total_vol
			if absf(imbalance) <= EPSILON:
				new_mult = move_toward(current_mult, 1.0, minf(BALANCED_RETURN_STEP, max_step))
			else:
				var activity: float = total_vol / (total_vol + MARKET_DEPTH)
				var pressure: float = imbalance * activity * MAX_MONTHLY_DRIFT
				var reversion: float = (1.0 - current_mult) * ACTIVE_MEAN_REVERSION
				var raw_delta: float = pressure + reversion
				var clamped_delta: float = clampf(raw_delta, -max_step, max_step)
				new_mult = current_mult + clamped_delta

		var shock_step: float = float(shock_deltas.get(good, 0.0))
		if absf(shock_step) > EPSILON:
			new_mult += shock_step

		new_mult = clampf(new_mult, MIN_MULTIPLIER, MAX_MULTIPLIER)
		_last_deltas[good] = new_mult - current_mult
		_multipliers[good] = new_mult
		_record_history(good, new_mult)


## Applies a bounded regional market shock (e.g. shortage or bumper crop) spread across `months`.
func apply_market_shock(good: String, delta_mult: float, months: int, label: String = "") -> bool:
	if not GOODS.has(good):
		return false
	if is_nan(delta_mult) or is_inf(delta_mult) or absf(delta_mult) <= EPSILON:
		return false
	var dur: int = clampi(months, 1, MAX_SHOCK_MONTHS)
	var clamped_delta: float = clampf(delta_mult, -MAX_SHOCK_DELTA, MAX_SHOCK_DELTA)
	_shocks.append({
		"good": good,
		"per_month": clamped_delta / float(dur),
		"total_delta": clamped_delta,
		"months_left": dur,
		"label": label if not label.is_empty() else ("Shortage" if clamped_delta > 0.0 else "Surplus"),
	})
	return true


func get_active_shocks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s: Dictionary in _shocks:
		out.append(s.duplicate())
	return out


func _tick_shocks() -> Dictionary:
	var deltas: Dictionary = {}
	for i: int in range(_shocks.size() - 1, -1, -1):
		var s: Dictionary = _shocks[i]
		var g: String = str(s.get("good", ""))
		var step_val: float = float(s.get("per_month", 0.0))
		if GOODS.has(g):
			deltas[g] = float(deltas.get(g, 0.0)) + step_val
		var left: int = int(s.get("months_left", 0)) - 1
		if left <= 0:
			_shocks.remove_at(i)
		else:
			s["months_left"] = left
	return deltas


func _record_history(good: String, mult: float) -> void:
	var arr: Array = _history.get(good, []) as Array
	arr.append(mult)
	while arr.size() > HISTORY_MONTHS:
		arr.remove_at(0)
	_history[good] = arr


func history(good: String) -> Array[float]:
	var out: Array[float] = []
	if not _history.has(good):
		return out
	for v: Variant in (_history[good] as Array):
		out.append(float(v))
	return out


func price_history(good: String) -> Array[float]:
	var out: Array[float] = []
	var bp: float = base_price(good)
	for m: float in history(good):
		out.append(bp * m)
	return out


func trend(good: String) -> String:
	if not _last_deltas.has(good):
		return "steady"
	var d: float = float(_last_deltas[good])
	if d > TREND_THRESHOLD:
		return "rising"
	if d < -TREND_THRESHOLD:
		return "falling"
	return "steady"


func market_snapshot() -> Dictionary:
	var out: Dictionary = {}
	for good: String in GOODS:
		var shocks_for_good: Array[Dictionary] = []
		for s: Dictionary in _shocks:
			if str(s.get("good", "")) == good:
				shocks_for_good.append(s.duplicate())
		out[good] = {
			"base_price": base_price(good),
			"price": price(good),
			"price_int": price_int(good),
			"multiplier": multiplier(good),
			"last_delta": last_delta(good),
			"trend": trend(good),
			"history": history(good),
			"active_shocks": shocks_for_good,
		}
	return out


func price(good: String) -> float:
	if not _base_prices.has(good):
		return 0.0
	return float(_base_prices[good]) * float(_multipliers.get(good, 1.0))


func price_int(good: String) -> int:
	var p: float = price(good)
	if p <= 0.0:
		return 0
	return maxi(1, int(round(p)))


func multiplier(good: String) -> float:
	if not _multipliers.has(good):
		return 0.0
	return float(_multipliers[good])


func last_delta(good: String) -> float:
	if not _last_deltas.has(good):
		return 0.0
	return float(_last_deltas[good])


func base_price(good: String) -> float:
	if not _base_prices.has(good):
		return 0.0
	return float(_base_prices[good])


func get_months_elapsed() -> int:
	return _months_elapsed


func to_dict() -> Dictionary:
	var hist_copy: Dictionary = {}
	for good: String in GOODS:
		hist_copy[good] = history(good)
	var shocks_copy: Array[Dictionary] = []
	for s: Dictionary in _shocks:
		shocks_copy.append(s.duplicate())
	return {
		"base_prices": _base_prices.duplicate(),
		"multipliers": _multipliers.duplicate(),
		"last_deltas": _last_deltas.duplicate(),
		"history": hist_copy,
		"shocks": shocks_copy,
		"months_elapsed": _months_elapsed,
	}


static func from_dict(data: Dictionary) -> TradePrices:
	var instance: TradePrices = TradePrices.new()
	var saved_bases: Variant = data.get("base_prices", {})
	if saved_bases is Dictionary:
		instance.setup(saved_bases)
	var saved_mults: Variant = data.get("multipliers", {})
	if saved_mults is Dictionary:
		for good: String in GOODS:
			if saved_mults.has(good):
				var raw_m: Variant = saved_mults[good]
				var tm: int = typeof(raw_m)
				if tm == TYPE_INT or tm == TYPE_FLOAT:
					var m: float = float(raw_m)
					if not is_nan(m) and not is_inf(m):
						instance._multipliers[good] = clampf(m, MIN_MULTIPLIER, MAX_MULTIPLIER)
	var saved_deltas: Variant = data.get("last_deltas", {})
	if saved_deltas is Dictionary:
		for good: String in GOODS:
			if saved_deltas.has(good):
				var raw_d: Variant = saved_deltas[good]
				var td: int = typeof(raw_d)
				if td == TYPE_INT or td == TYPE_FLOAT:
					var d: float = float(raw_d)
					if not is_nan(d) and not is_inf(d):
						instance._last_deltas[good] = clampf(d, -MAX_MONTHLY_DRIFT - MAX_SHOCK_DELTA, MAX_MONTHLY_DRIFT + MAX_SHOCK_DELTA)
	var saved_hist: Variant = data.get("history", {})
	if saved_hist is Dictionary:
		for good: String in GOODS:
			if (saved_hist as Dictionary).has(good) and (saved_hist as Dictionary)[good] is Array:
				var cleaned: Array = []
				for v: Variant in ((saved_hist as Dictionary)[good] as Array):
					var tv: int = typeof(v)
					if tv == TYPE_INT or tv == TYPE_FLOAT:
						var fv: float = float(v)
						if not is_nan(fv) and not is_inf(fv):
							cleaned.append(clampf(fv, MIN_MULTIPLIER, MAX_MULTIPLIER))
				while cleaned.size() > HISTORY_MONTHS:
					cleaned.remove_at(0)
				if not cleaned.is_empty():
					instance._history[good] = cleaned
			else:
				instance._history[good] = [float(instance._multipliers[good])]
	else:
		for good: String in GOODS:
			instance._history[good] = [float(instance._multipliers[good])]
	var saved_shocks: Variant = data.get("shocks", [])
	if saved_shocks is Array:
		for item: Variant in (saved_shocks as Array):
			if item is Dictionary:
				var sd: Dictionary = item as Dictionary
				var sg: String = str(sd.get("good", ""))
				var ml: int = clampi(int(sd.get("months_left", 0)), 0, MAX_SHOCK_MONTHS)
				var pm: float = float(sd.get("per_month", 0.0))
				if GOODS.has(sg) and ml > 0 and not is_nan(pm) and not is_inf(pm):
					instance._shocks.append({
						"good": sg,
						"per_month": clampf(pm, -MAX_SHOCK_DELTA, MAX_SHOCK_DELTA),
						"total_delta": clampf(float(sd.get("total_delta", pm * float(ml))), -MAX_SHOCK_DELTA, MAX_SHOCK_DELTA),
						"months_left": ml,
						"label": str(sd.get("label", "Market shock")),
					})
	var raw_me: Variant = data.get("months_elapsed", 0)
	var tme: int = typeof(raw_me)
	if tme == TYPE_INT or tme == TYPE_FLOAT:
		instance._months_elapsed = maxi(0, int(raw_me))
	return instance
