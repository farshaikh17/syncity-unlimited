# NOT RUN — statically verified against branch claude/final; not executed in Godot.
# Project path: res://sim/trade_deals.gd
class_name TradeDeals
extends RefCounted
## Standing deals between cities: a good, an amount each month, floating or fixed
## contract price, traffic-throttled deliveries, money and warnings.

const GOODS: Array[String] = ["power", "water", "coal", "oil", "ore", "food"]
const MIN_DELIVERY_RATIO: float = 0.50
const WARNING_THRESHOLD_MONTHS: int = 1
const BREAK_THRESHOLD_MONTHS: int = 3
const MAX_DEAL_AMOUNT: int = 1000000000
const MAX_UNIT_PRICE: int = 1000000

const STATUS_ACTIVE: String = "active"
const STATUS_WARNING: String = "warning"
const STATUS_ENDED: String = "ended"

var _deals: Dictionary = {}
var _next_id: int = 1
var _months_elapsed: int = 0


func create_deal(seller_id: String, buyer_id: String, good: String, amount: int, priority: int = 0, locked_price: int = 0) -> String:
	if seller_id.is_empty() or buyer_id.is_empty() or seller_id == buyer_id:
		return ""
	if not GOODS.has(good):
		return ""
	if amount <= 0 or amount > MAX_DEAL_AMOUNT:
		return ""
	var clean_locked: int = clampi(locked_price, 0, MAX_UNIT_PRICE)
	var deal_id: String = "deal_%d" % _next_id
	var created_order: int = _next_id
	_next_id += 1
	_deals[deal_id] = {
		"deal_id": deal_id,
		"seller_id": seller_id,
		"buyer_id": buyer_id,
		"good": good,
		"amount": amount,
		"priority": priority,
		"locked_price": clean_locked,
		"created_order": created_order,
		"status": STATUS_ACTIVE,
		"missed_months": 0,
		"end_reason": "",
		"last_delivered": 0,
		"last_paid": 0,
		"last_delivery_ratio": 1.0,
	}
	return deal_id


func modify_deal_amount(deal_id: String, new_amount: int) -> bool:
	if not _deals.has(deal_id):
		return false
	var deal: Dictionary = _deals[deal_id]
	if str(deal["status"]) == STATUS_ENDED:
		return false
	if new_amount <= 0 or new_amount > MAX_DEAL_AMOUNT:
		return false
	deal["amount"] = new_amount
	return true


func cancel_deal(deal_id: String) -> bool:
	if not _deals.has(deal_id):
		return false
	var deal: Dictionary = _deals[deal_id]
	if str(deal["status"]) == STATUS_ENDED:
		return false
	deal["status"] = STATUS_ENDED
	deal["end_reason"] = "cancelled"
	return true


func get_deal(deal_id: String) -> Dictionary:
	if not _deals.has(deal_id):
		return {}
	return (_deals[deal_id] as Dictionary).duplicate()


func get_active_deals() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for key: Variant in _deals.keys():
		var deal: Dictionary = _deals[key]
		if str(deal["status"]) != STATUS_ENDED:
			result.append(deal.duplicate())
	result.sort_custom(_compare_deals)
	return result


func get_city_deals(city_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for key: Variant in _deals.keys():
		var deal: Dictionary = _deals[key]
		if str(deal["status"]) != STATUS_ENDED and (str(deal["seller_id"]) == city_id or str(deal["buyer_id"]) == city_id):
			result.append(deal.duplicate())
	result.sort_custom(_compare_deals)
	return result


func get_deal_summary(city_id: String = "") -> Dictionary:
	var active_count: int = 0
	var warning_count: int = 0
	var ended_count: int = 0
	var fixed_count: int = 0
	var volume_by_good: Dictionary = {}
	for g: String in GOODS:
		volume_by_good[g] = 0
	for key: Variant in _deals.keys():
		var d: Dictionary = _deals[key] as Dictionary
		if not city_id.is_empty() and str(d["seller_id"]) != city_id and str(d["buyer_id"]) != city_id:
			continue
		var st: String = str(d["status"])
		if st == STATUS_ENDED:
			ended_count += 1
			continue
		active_count += 1
		if st == STATUS_WARNING:
			warning_count += 1
		if int(d.get("locked_price", 0)) > 0:
			fixed_count += 1
		var g: String = str(d["good"])
		if volume_by_good.has(g):
			volume_by_good[g] = int(volume_by_good[g]) + int(d["amount"])
	return {
		"active_count": active_count,
		"warning_count": warning_count,
		"ended_count": ended_count,
		"fixed_price_count": fixed_count,
		"volume_by_good": volume_by_good,
	}


static func _compare_deals(a: Dictionary, b: Dictionary) -> bool:
	var prio_a: int = int(a["priority"])
	var prio_b: int = int(b["priority"])
	if prio_a != prio_b:
		return prio_a > prio_b
	var order_a: int = int(a["created_order"])
	var order_b: int = int(b["created_order"])
	if order_a != order_b:
		return order_a < order_b
	return str(a["deal_id"]) < str(b["deal_id"])


static func _clean_unit_price(raw_price: Variant) -> int:
	var t: int = typeof(raw_price)
	if t != TYPE_INT and t != TYPE_FLOAT:
		return 0
	var f: float = float(raw_price)
	if is_nan(f) or is_inf(f) or f <= 0.0:
		return 0
	return mini(MAX_UNIT_PRICE, maxi(1, int(round(f))))


static func _clean_ratio(raw_ratio: Variant) -> float:
	var t: int = typeof(raw_ratio)
	if t != TYPE_INT and t != TYPE_FLOAT:
		return 1.0
	var f: float = float(raw_ratio)
	if is_nan(f) or is_inf(f):
		return 1.0
	return clampf(f, 0.0, 1.0)


func step_month(city_stocks: Dictionary, city_money: Dictionary, prices: Dictionary, delivery_ratios: Dictionary = {}) -> Dictionary:
	_months_elapsed += 1
	var active_deals: Array[Dictionary] = []
	for key: Variant in _deals.keys():
		var deal_ref: Dictionary = _deals[key]
		if str(deal_ref["status"]) != STATUS_ENDED:
			active_deals.append(deal_ref)
	active_deals.sort_custom(_compare_deals)

	var deliveries: Array[Dictionary] = []
	var warnings: Array[Dictionary] = []
	var ended: Array[Dictionary] = []
	var total_delivered_by_good: Dictionary = {}
	for g: String in GOODS:
		total_delivered_by_good[g] = 0
	var total_money_transferred: int = 0

	for deal: Dictionary in active_deals:
		var deal_id: String = str(deal["deal_id"])
		var seller: String = str(deal["seller_id"])
		var buyer: String = str(deal["buyer_id"])
		var good: String = str(deal["good"])
		var contracted: int = int(deal["amount"])

		if not city_stocks.has(seller) or not (city_stocks[seller] is Dictionary):
			city_stocks[seller] = {}
		if not city_stocks.has(buyer) or not (city_stocks[buyer] is Dictionary):
			city_stocks[buyer] = {}
		if not city_money.has(seller):
			city_money[seller] = 0
		if not city_money.has(buyer):
			city_money[buyer] = 0

		var seller_stock_dict: Dictionary = city_stocks[seller]
		var buyer_stock_dict: Dictionary = city_stocks[buyer]
		var seller_current: int = int(seller_stock_dict.get(good, 0))
		var buyer_current: int = int(buyer_stock_dict.get(good, 0))
		var seller_avail: int = maxi(0, seller_current)
		var buyer_cash: int = maxi(0, int(city_money[buyer]))
		var locked: int = int(deal.get("locked_price", 0))
		var unit_cost: int = locked if locked > 0 else _clean_unit_price(prices.get(good, 0))

		var ratio: float = _clean_ratio(delivery_ratios.get(deal_id, 1.0)) if delivery_ratios.has(deal_id) else 1.0
		var transport_cap: int = contracted if ratio >= 0.9999 else int(floor(float(contracted) * ratio))

		var max_affordable: int = contracted
		if unit_cost > 0:
			@warning_ignore("integer_division")
			max_affordable = buyer_cash / unit_cost

		var delivered: int = maxi(0, mini(transport_cap, mini(contracted, mini(seller_avail, max_affordable))))
		var paid: int = delivered * unit_cost

		if delivered > 0:
			seller_stock_dict[good] = seller_current - delivered
			buyer_stock_dict[good] = buyer_current + delivered
		if paid > 0:
			city_money[buyer] = int(city_money[buyer]) - paid
			city_money[seller] = int(city_money[seller]) + paid

		deal["last_delivered"] = delivered
		deal["last_paid"] = paid
		deal["last_delivery_ratio"] = ratio
		total_delivered_by_good[good] = int(total_delivered_by_good[good]) + delivered
		total_money_transferred += paid

		var min_required: int = int(ceil(float(contracted) * MIN_DELIVERY_RATIO))
		var shortfall: bool = delivered < min_required

		if not shortfall:
			deal["missed_months"] = 0
			deal["status"] = STATUS_ACTIVE
		else:
			deal["missed_months"] = int(deal["missed_months"]) + 1
			var seller_short: bool = seller_avail < min_required
			var buyer_short: bool = max_affordable < min_required
			var traffic_short: bool = transport_cap < min_required
			var cause: String = "buyer_insolvent"
			if traffic_short and not seller_short and not buyer_short:
				cause = "route_blocked" if ratio <= 0.0 else "traffic_jam"
			elif seller_short and buyer_short:
				cause = "both_shortfall"
			elif seller_short:
				cause = "seller_shortfall"

			if int(deal["missed_months"]) >= BREAK_THRESHOLD_MONTHS:
				deal["status"] = STATUS_ENDED
				deal["end_reason"] = cause
				ended.append({
					"deal_id": deal_id,
					"reason": cause,
					"missed_months": int(deal["missed_months"]),
				})
			elif int(deal["missed_months"]) >= WARNING_THRESHOLD_MONTHS:
				deal["status"] = STATUS_WARNING
				warnings.append({
					"deal_id": deal_id,
					"reason": cause,
					"missed_months": int(deal["missed_months"]),
					"months_left": BREAK_THRESHOLD_MONTHS - int(deal["missed_months"]),
				})

		deliveries.append({
			"deal_id": deal_id,
			"seller_id": seller,
			"buyer_id": buyer,
			"good": good,
			"contracted": contracted,
			"delivered": delivered,
			"delivery_ratio": ratio,
			"unit_cost": unit_cost,
			"locked_price": locked,
			"paid": paid,
			"status": str(deal["status"]),
		})

	return {
		"month": _months_elapsed,
		"deliveries": deliveries,
		"warnings": warnings,
		"ended": ended,
		"total_delivered_by_good": total_delivered_by_good,
		"total_money_transferred": total_money_transferred,
	}


func to_dict() -> Dictionary:
	var deals_copy: Dictionary = {}
	for key: Variant in _deals.keys():
		deals_copy[str(key)] = (_deals[key] as Dictionary).duplicate()
	return {
		"next_id": _next_id,
		"months_elapsed": _months_elapsed,
		"deals": deals_copy,
	}


static func from_dict(data: Dictionary) -> TradeDeals:
	var instance: TradeDeals = TradeDeals.new()
	instance._next_id = maxi(1, int(data.get("next_id", 1)))
	instance._months_elapsed = maxi(0, int(data.get("months_elapsed", 0)))
	var max_order: int = 0
	var raw_deals: Variant = data.get("deals", {})
	if raw_deals is Dictionary:
		for key: Variant in (raw_deals as Dictionary).keys():
			var item: Variant = (raw_deals as Dictionary)[key]
			if item is Dictionary:
				var d: Dictionary = item
				var order: int = maxi(0, int(d.get("created_order", 0)))
				max_order = maxi(max_order, order)
				instance._deals[str(key)] = {
					"deal_id": str(d.get("deal_id", str(key))),
					"seller_id": str(d.get("seller_id", "")),
					"buyer_id": str(d.get("buyer_id", "")),
					"good": str(d.get("good", "")),
					"amount": clampi(int(d.get("amount", 0)), 0, MAX_DEAL_AMOUNT),
					"priority": int(d.get("priority", 0)),
					"locked_price": clampi(int(d.get("locked_price", 0)), 0, MAX_UNIT_PRICE),
					"created_order": order,
					"status": str(d.get("status", STATUS_ACTIVE)),
					"missed_months": maxi(0, int(d.get("missed_months", 0))),
					"end_reason": str(d.get("end_reason", "")),
					"last_delivered": maxi(0, int(d.get("last_delivered", 0))),
					"last_paid": maxi(0, int(d.get("last_paid", 0))),
					"last_delivery_ratio": _clean_ratio(d.get("last_delivery_ratio", 1.0)),
				}
	instance._next_id = maxi(instance._next_id, max_order + 1)
	return instance
