class_name TradeReport
extends RefCounted
## Goods prices and standing deals with the neighbours, for the Neighbours page, and the commands that make or end a deal.

const GOODS: Array[String] = ["coal", "oil", "ore", "food"]
const STEP: int = 100 ## Amount a month of one button press
const MAX_DEALS: int = 12


## {"connected": [{side, city}], "prices": [{good, name, price, usual, change, stock}], "deals": [...], "net": int,
## "warnings": Array, "ended": Array, "can_deal": bool}. Each deal: id, side, city, direction, good, amount, price, value, status, last_delivered, last_paid.
static func describe(world: SimWorld) -> Dictionary:
	var n: NeighbourSystem = world.neighbours
	var connected: Array[Dictionary] = []
	for side: String in n.connected:
		connected.append({"side": side, "city": str(n.city_names.get(side, side))})
	var prices: Array[Dictionary] = []
	for good: String in GOODS:
		var stock_key: String = str(NeighbourSystem.TRADE_GOOD_TO_STOCK[good])
		var price: float = world.deposits.price(world, stock_key)
		var usual: float = float(ResourceSystem.BASE_PRICE.get(stock_key, 1.0))
		prices.append({"good": good, "name": _name(good), "price": price, "usual": usual, "change": price / maxf(0.01, usual) - 1.0,
			"stock": int(world.deposits.stock.get(stock_key, 0))})
	var deals: Array[Dictionary] = []
	for d: Dictionary in n.active_trade_deals():
		var mine_sells: bool = str(d["seller_id"]) == NeighbourSystem.CITY_ID
		var side: String = str(d["buyer_id"]) if mine_sells else str(d["seller_id"])
		var good: String = str(d["good"])
		var price: int = _price_of(world, good)
		deals.append({"id": str(d["deal_id"]), "side": side, "city": str(n.city_names.get(side, side)), "direction": "sell" if mine_sells else "buy",
			"good": good, "name": _name(good), "amount": int(d["amount"]), "price": price, "value": price * int(d["amount"]) * (1 if mine_sells else -1),
			"status": str(d["status"]), "last_delivered": int(d.get("last_delivered", 0)), "last_paid": int(d.get("last_paid", 0))})
	return {"connected": connected, "prices": prices, "deals": deals, "net": n.last_trade_deal_net, "warnings": n.last_trade_deal_warnings,
		"ended": n.last_trade_deal_ended, "can_deal": not n.connected.is_empty() and deals.size() < MAX_DEALS}


## "make" (side, direction, good, amount) or "cancel" (id). Returns "" when done, otherwise the reason in plain words.
static func act(world: SimWorld, what: String, args: Dictionary) -> String:
	var n: NeighbourSystem = world.neighbours
	match what:
		"make":
			var side: String = str(args.get("side", ""))
			var good: String = str(args.get("good", ""))
			if not n.connected.has(side):
				return "No road reaches %s yet, so there is nobody to trade with." % str(n.city_names.get(side, side))
			if not GOODS.has(good):
				return "That good can't be traded in a standing deal."
			if n.active_trade_deals().size() >= MAX_DEALS:
				return "You already have %d deals. End one first." % MAX_DEALS
			var amount: int = int(args.get("amount", STEP))
			if amount <= 0:
				return "A deal needs an amount above zero."
			var offer: String = n.offer_trade_deal(side, str(args.get("direction", "")), good, amount, 0, world)
			if offer.is_empty():
				return "That deal was not accepted."
			if n.accept_trade_deal(offer, world).is_empty():
				return "That deal was not accepted."
			return ""
		"cancel":
			return "" if n.cancel_trade_deal(str(args.get("id", ""))) else "That deal is already over."
	return "Unknown deal action."


static func _price_of(world: SimWorld, good: String) -> int:
	if not NeighbourSystem.TRADE_GOOD_TO_STOCK.has(good):
		return 0
	return maxi(1, roundi(world.deposits.price(world, str(NeighbourSystem.TRADE_GOOD_TO_STOCK[good]))))


static func _name(good: String) -> String:
	return "food" if good == "food" else good
