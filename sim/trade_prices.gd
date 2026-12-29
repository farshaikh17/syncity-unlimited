class_name TradePrices
extends RefCounted
## Trade prices that drift with what is sold and wanted.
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

var _base_prices: Dictionary = {}
var _multipliers: Dictionary = {}
var _last_deltas: Dictionary = {}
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
	_months_elapsed = 0
	for good: String in GOODS:
		var base_val: float = float(DEFAULT_BASE_PRICES[good])
		if base_prices.has(good):
			base_val = _clean_non_negative(base_prices[good])
		_base_prices[good] = base_val
		_multipliers[good] = 1.0
		_last_deltas[good] = 0.0


func step_month(sold: Dictionary, wanted: Dictionary) -> void:
	_months_elapsed += 1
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

		new_mult = clampf(new_mult, MIN_MULTIPLIER, MAX_MULTIPLIER)
		_last_deltas[good] = new_mult - current_mult
		_multipliers[good] = new_mult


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
	return {
		"base_prices": _base_prices.duplicate(),
		"multipliers": _multipliers.duplicate(),
		"last_deltas": _last_deltas.duplicate(),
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
						instance._last_deltas[good] = clampf(d, -MAX_MONTHLY_DRIFT, MAX_MONTHLY_DRIFT)
	var raw_me: Variant = data.get("months_elapsed", 0)
	var tme: int = typeof(raw_me)
	if tme == TYPE_INT or tme == TYPE_FLOAT:
		instance._months_elapsed = maxi(0, int(raw_me))
	return instance
