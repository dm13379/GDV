extends RefCounted

const Finance := preload("res://sim/finance.gd")


static func capture(rows: Array) -> void:
	var finance := Finance.new(0.0, 1)
	# The first month closes without checking solvency.
	finance.close_month(2)
	var balances: Array[int] = [0, 1, -1, 0, 0, 0, 0]
	for index in balances.size():
		finance.post(balances[index] - finance.funds, "misc")
		finance.close_month(index + 3)
		rows.append(["bankruptcy", finance.funds, finance.bankruptcy_months, finance.bankrupt])
