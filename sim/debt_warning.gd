# I12. DebtWarning — Syncity Unlimited (Worker I)
# GDScript not run in Godot.
# Plain deterministic logic: extends RefCounted, no scenes, nodes, or files.

class_name DebtWarning
extends RefCounted

const WARN_12_MONTHS: float = 12.0
const WARN_6_MONTHS: float = 6.0
const WARN_3_MONTHS: float = 3.0
const MAX_CASH_ABS: float = 1000000000.0
const SAFE_RUNWAY_CAP: float = 999.0

const TAX_HIKE_STEP_PCT: float = 1.0
const TAX_BASE_SHARE_OF_RES_INCOME: float = 0.08
const SERVICE_TRIM_FRAC: float = 0.10
const TRANSIT_OPTIMIZE_GAIN_FRAC: float = 0.08
const TRADE_BOOST_GAIN_FRAC: float = 0.10
const LOAN_INTEREST_RATE_ANNUAL: float = 0.06


static func _clamp_f(val: float, lo: float, hi: float) -> float:
	if val < lo:
		return lo
	if val > hi:
		return hi
	return val


static func _fmt_int(val: float) -> String:
	var n: int = int(round(absf(val)))
	var s: String = str(n)
	var out: String = ""
	var count: int = 0
	for i: int in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "," + out
		out = s[i] + out
		count += 1
	if val < -0.5:
		return "-" + out
	return out


static func evaluate(state: Dictionary) -> Dictionary:
	var cash: float = _clamp_f(float(state.get("cash", 0.0)), -MAX_CASH_ABS, MAX_CASH_ABS)
	var tax_rev: float = maxf(0.0, float(state.get("tax_revenue", 0.0)))
	var trade_rev: float = maxf(0.0, float(state.get("trade_revenue", 0.0)))
	var transit_rev: float = maxf(0.0, float(state.get("transit_revenue", 0.0)))
	var other_rev: float = maxf(0.0, float(state.get("other_revenue", 0.0)))

	var svc_cost: float = maxf(0.0, float(state.get("services_cost", 0.0)))
	var roads_cost: float = maxf(0.0, float(state.get("roads_cost", 0.0)))
	var transit_cost: float = maxf(0.0, float(state.get("transit_cost", 0.0)))
	var waste_cost: float = maxf(0.0, float(state.get("waste_cost", 0.0)))
	var debt_interest: float = maxf(0.0, float(state.get("debt_interest", 0.0)))
	var other_cost: float = maxf(0.0, float(state.get("other_cost", 0.0)))
	var current_tax_pct: float = _clamp_f(float(state.get("tax_rate_pct", 9.0)), 0.0, 25.0)
	var loan_balance: float = maxf(0.0, float(state.get("loan_balance", 0.0)))

	var total_income: float = tax_rev + trade_rev + transit_rev + other_rev
	var total_expense: float = svc_cost + roads_cost + transit_cost + waste_cost + debt_interest + other_cost
	var net_monthly: float = total_income - total_expense
	var end_cash: float = cash + net_monthly

	var runway_months: float = SAFE_RUNWAY_CAP
	var warning_level: String = "safe"
	if cash <= 0.0:
		runway_months = 0.0
		warning_level = "bankrupt"
	elif net_monthly >= 0.0:
		runway_months = SAFE_RUNWAY_CAP
		warning_level = "safe"
	else:
		runway_months = cash / absf(net_monthly)
		if runway_months <= WARN_3_MONTHS:
			warning_level = "warn_3m"
		elif runway_months <= WARN_6_MONTHS:
			warning_level = "warn_6m"
		elif runway_months <= WARN_12_MONTHS:
			warning_level = "warn_12m"
		else:
			warning_level = "watch"

	var expense_rows: Array = [
		{"category": "services", "amount": svc_cost},
		{"category": "roads", "amount": roads_cost},
		{"category": "transit", "amount": transit_cost},
		{"category": "waste", "amount": waste_cost},
		{"category": "loan interest", "amount": debt_interest},
		{"category": "other costs", "amount": other_cost},
	]
	expense_rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var aa: float = float(a["amount"])
		var bb: float = float(b["amount"])
		if aa != bb:
			return aa > bb
		return str(a["category"]) < str(b["category"])
	)
	var top_exp_name: String = str(expense_rows[0]["category"])
	var top_exp_val: float = float(expense_rows[0]["amount"])

	var levers: Array = []
	if svc_cost > 0.0:
		var save_svc: float = svc_cost * SERVICE_TRIM_FRAC
		levers.append({
			"id": "trim_services",
			"action": "Trim service budgets by " + str(int(SERVICE_TRIM_FRAC * 100.0)) + "% (about " + _fmt_int(save_svc) + "/month saved).",
			"monthly_gain": snappedf(save_svc, 0.01),
		})
	if tax_rev > 0.0 and current_tax_pct < 18.0:
		var gain_tax: float = tax_rev * TAX_BASE_SHARE_OF_RES_INCOME
		levers.append({
			"id": "raise_tax_1pct",
			"action": "Raise taxes by +" + str(int(TAX_HIKE_STEP_PCT)) + "% (about " + _fmt_int(gain_tax) + "/month extra, slight growth slowdown).",
			"monthly_gain": snappedf(gain_tax, 0.01),
		})
	if trade_rev > 0.0:
		var gain_trade: float = trade_rev * TRADE_BOOST_GAIN_FRAC
		levers.append({
			"id": "fix_trade_jams",
			"action": "Clear jammed trade roads to lift trade income by ~" + str(int(TRADE_BOOST_GAIN_FRAC * 100.0)) + "% (" + _fmt_int(gain_trade) + "/month).",
			"monthly_gain": snappedf(gain_trade, 0.01),
		})
	if transit_cost > transit_rev and transit_cost > 0.0:
		var gain_tr: float = (transit_cost - transit_rev) * 0.25 if transit_rev == 0.0 else transit_cost * TRANSIT_OPTIMIZE_GAIN_FRAC
		levers.append({
			"id": "tune_transit_fares",
			"action": "Adjust transit ticket prices or reduce empty runs (" + _fmt_int(gain_tr) + "/month saved).",
			"monthly_gain": snappedf(gain_tr, 0.01),
		})
	if waste_cost > 0.0:
		var save_waste: float = waste_cost * 0.15
		levers.append({
			"id": "optimize_waste",
			"action": "Add recycling/compost to offset hauling fees (~" + _fmt_int(save_waste) + "/month saved).",
			"monthly_gain": snappedf(save_waste, 0.01),
		})
	if debt_interest > 0.0 and loan_balance > 0.0:
		var save_int: float = debt_interest * 0.20
		levers.append({
			"id": "pay_down_loan",
			"action": "Pay down 20% of loans to cut monthly interest (" + _fmt_int(save_int) + "/month saved).",
			"monthly_gain": snappedf(save_int, 0.01),
		})

	levers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ga: float = float(a["monthly_gain"])
		var gb: float = float(b["monthly_gain"])
		if ga != gb:
			return ga > gb
		return str(a["id"]) < str(b["id"])
	)
	var best_help: String = str(levers[0]["action"]) if not levers.is_empty() else "Grow new zones carefully while keeping spending low."
	var top3: Array = []
	for i: int in range(mini(3, levers.size())):
		top3.append(levers[i])

	var net_abs_str: String = _fmt_int(absf(net_monthly))
	var inc_str: String = _fmt_int(total_income)
	var exp_str: String = _fmt_int(total_expense)
	var cash_str: String = _fmt_int(cash)
	var headline: String = ""

	if warning_level == "bankrupt":
		headline = "OUT OF MONEY: City cash is " + cash_str + ". Income (" + inc_str + ") vs. spending (" + exp_str + ") leaves " + _fmt_int(net_monthly) + "/month. Best move: " + best_help
	elif warning_level == "safe":
		headline = "HEALTHY BUDGET: City earned " + inc_str + " and spent " + exp_str + ", adding +" + net_abs_str + "/month (cash now " + _fmt_int(end_cash) + "). Biggest bill: " + top_exp_name + " (" + _fmt_int(top_exp_val) + "/month)."
	elif warning_level == "warn_3m":
		headline = "URGENT (3 MONTHS LEFT): Losing " + net_abs_str + "/month with " + str(snappedf(runway_months, 0.1)) + " months of cash left (" + cash_str + "). Best move: " + best_help
	elif warning_level == "warn_6m":
		headline = "WARNING (6 MONTHS LEFT): Losing " + net_abs_str + "/month with " + str(snappedf(runway_months, 0.1)) + " months of cash left (" + cash_str + "). Best move: " + best_help
	elif warning_level == "warn_12m":
		headline = "HEADS UP (12 MONTHS LEFT): Losing " + net_abs_str + "/month with " + str(snappedf(runway_months, 0.1)) + " months of cash left (" + cash_str + "). Best move: " + best_help
	else:
		headline = "WATCH SPENDING: Losing " + net_abs_str + "/month, but " + str(snappedf(runway_months, 0.1)) + " months of cash remain (" + cash_str + "). Biggest bill: " + top_exp_name + " (" + _fmt_int(top_exp_val) + "/month)."

	return {
		"warning_level": warning_level,
		"runway_months": snappedf(runway_months, 0.01),
		"cash_start": snappedf(cash, 0.01),
		"cash_end": snappedf(end_cash, 0.01),
		"total_income": snappedf(total_income, 0.01),
		"total_expense": snappedf(total_expense, 0.01),
		"net_monthly": snappedf(net_monthly, 0.01),
		"biggest_expense": {"category": top_exp_name, "amount": snappedf(top_exp_val, 0.01)},
		"best_help": best_help,
		"ranked_levers": top3,
		"plain_report": headline,
	}
