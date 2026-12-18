extends RefCounted

signal funds_changed(amount: float, balance: float)
signal loan_changed(amount: int)
signal monthly_expenses(salaries: float, office: float)
signal engine_sale_due()
signal interest_paid(amount: float)
signal server_billing_due()
signal loan_hint()
signal imminent_bankruptcy(months: int)
signal bankruptcy()

const LOAN_INTEREST_RATE: float = 0.006666666666666666
const LOAN_STEP: int = 50000
const MAX_LOAN: int = 500000
const BANKRUPTCY_PERIOD: int = 5
const HISTORY_LIMIT: int = 5
const CATEGORIES: Array[String] = [
	"paychecks", "activities", "marketing", "game_projects", "contracts", "penalties",
	"engine_licensing", "platform_licensing", "office_expansion", "server_expenses",
	"loans", "misc", "water", "food", "electricity", "communal"
]

var funds: float
var loan: int = 0
var fund_change: float = 0.0
var money_earned: float = 0.0
var money_spent: float = 0.0
var worst_financial_situation: float = 0.0
var best_financial_situation: float = 0.0
var first_payment_done: bool = false
var unpaid_from: int = -1
var bankruptcy_months: int = 0
var bankrupt: bool:
	get:
		return bankruptcy_months >= BANKRUPTCY_PERIOD
var history: Array[Dictionary] = []
var _loan_hint_shown: bool = false


func _init(starting_funds: float = 400000.0, month: int = 1) -> void:
	funds = starting_funds
	_begin_month(month)


func _begin_month(month: int) -> void:
	var totals: Dictionary[String, float] = {}
	for category: String in CATEGORIES:
		totals[category] = 0.0
	history.append({"month": month, "values": totals})
	if history.size() > HISTORY_LIMIT:
		history.pop_front()


func value(category: String, month: int = -1) -> float:
	for index: int in range(history.size() - 1, -1, -1):
		if month == -1 or history[index]["month"] == month:
			return history[index]["values"][category]
	return 0.0


func post(amount: float, category: String) -> void:
	funds += amount
	fund_change += amount
	if amount < 0.0:
		money_spent -= amount
		worst_financial_situation = minf(worst_financial_situation, funds)
	else:
		money_earned += amount
		best_financial_situation = maxf(best_financial_situation, funds)
	if not category.is_empty():
		history[-1]["values"][category] += amount
	funds_changed.emit(amount, funds)


func change_loan(amount: int) -> bool:
	if absi(amount) != LOAN_STEP or loan + amount < 0 or loan + amount > MAX_LOAN:
		return false
	loan += amount
	post(amount, "loans")
	loan_changed.emit(amount)
	return true


func interest() -> float:
	return loan * LOAN_INTEREST_RATE


func close_month(new_month: int, office_costs: Dictionary = {}, salaries: Array = []) -> void:
	unpaid_from = -1
	if first_payment_done:
		fund_change = 0.0
		_pay_expenses(office_costs, salaries)
		engine_sale_due.emit()
		if loan > 0:
			var payment: float = interest()
			post(-payment, "loans")
			interest_paid.emit(payment)
		server_billing_due.emit()
		if funds < 0.0 and not _loan_hint_shown:
			_loan_hint_shown = true
			loan_hint.emit()
		if funds <= 0.0:
			bankruptcy_months += 1
			imminent_bankruptcy.emit(bankruptcy_months)
		else:
			bankruptcy_months = maxi(0, bankruptcy_months - 1)
		if bankrupt:
			bankruptcy.emit()
	first_payment_done = true
	_begin_month(new_month)


func _pay_expenses(office_costs: Dictionary, salaries: Array) -> void:
	var office: float = 0.0
	for cost: float in office_costs.values():
		office += cost
	# 原版无人时仍逐项记账，只有存在雇员时才扣除办公室总额。
	if not salaries.is_empty():
		post(-office, "")
	var totals: Dictionary = history[-1]["values"]
	for key: String in office_costs:
		var category: String = "misc" if key == "miscellaneous" else key
		totals[category] -= office_costs[key]

	var payroll: float = 0.0
	for index: int in salaries.size():
		var salary: float = salaries[index]
		post(-salary, "")
		payroll += salary
		if funds < 0.0 and unpaid_from == -1:
			unpaid_from = index
	totals["paychecks"] -= payroll
	if payroll > 0.0 or office > 0.0:
		monthly_expenses.emit(payroll, office)


func snapshot() -> Dictionary:
	return {
		"funds": funds, "loan": loan, "fund_change": fund_change,
		"money_earned": money_earned, "money_spent": money_spent,
		"worst_financial_situation": worst_financial_situation,
		"best_financial_situation": best_financial_situation,
		"first_payment_done": first_payment_done, "unpaid_from": unpaid_from,
		"bankruptcy_months": bankruptcy_months, "loan_hint_shown": _loan_hint_shown,
		"history": history.duplicate(true)
	}


func restore(data: Dictionary) -> void:
	funds = data.funds
	loan = data.loan
	fund_change = data.fund_change
	money_earned = data.money_earned
	money_spent = data.money_spent
	worst_financial_situation = data.worst_financial_situation
	best_financial_situation = data.best_financial_situation
	first_payment_done = data.first_payment_done
	unpaid_from = data.unpaid_from
	bankruptcy_months = data.bankruptcy_months
	_loan_hint_shown = data.loan_hint_shown
	history.assign(data.history.duplicate(true))
