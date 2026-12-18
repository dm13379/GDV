extends SceneTree

# standalone/project/game/monthly_cost.lua and studio/studio.lua:deductFunds
const RATE := 0.006666666666666666
const LOAN_STEP := 50000
const MAX_LOAN := 500000

class Loan:
	extends RefCounted
	var funds: float

class LoanNode:
	extends Node
	var funds: float

func _initialize() -> void:
	var balances: Array[float] = []
	var node_balances: Array[float] = []
	var started := Time.get_ticks_usec()
	var loan: Loan
	var reference: WeakRef
	for principal: int in range(LOAN_STEP, MAX_LOAN + 1, LOAN_STEP):
		loan = Loan.new()
		loan.funds = principal
		for month: int in 12:
			loan.funds -= principal * RATE
		balances.append(loan.funds)
		reference = weakref(loan)
		loan = null
	var ref_us := Time.get_ticks_usec() - started

	started = Time.get_ticks_usec()
	var node: LoanNode
	var node_reference: WeakRef
	var retained := false
	for principal: int in range(LOAN_STEP, MAX_LOAN + 1, LOAN_STEP):
		node = LoanNode.new()
		node.funds = principal
		for month: int in 12:
			node.funds -= principal * RATE
		node_balances.append(node.funds)
		node_reference = weakref(node)
		node = null
		retained = node_reference.get_ref() != null
		if retained:
			node_reference.get_ref().free()
	var node_us := Time.get_ticks_usec() - started
	var clock: Dictionary = load("res://clock.gd").new().run()
	var state: Dictionary = load("res://state.gd").new().run()
	var path: Dictionary = load("res://path.gd").new().run()
	print(JSON.stringify({
		"engine": Engine.get_version_info().string,
		"loan": {
			"ref_balances": balances, "node_balances": node_balances,
			"ref_us": ref_us, "node_us": node_us,
			"ref_retained": reference.get_ref() != null, "node_retained": retained,
			"node_freed": node_reference.get_ref() == null,
		},
		"clock": clock, "state": state, "path": path,
	}, "", true, true))
	quit(0 if balances == node_balances else 1)
