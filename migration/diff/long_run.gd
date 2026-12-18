extends SceneTree

const Session := preload("res://sim/session.gd")

var ledger: Array = []
var months: Array = []
var years: Array = []
var balance: float
var error := ""


func _post(amount: float, actual: float) -> void:
	balance += amount
	ledger.append([amount, actual])
	if balance != actual and error.is_empty():
		error = "posting %d: %s vs %s" % [ledger.size(), balance, actual]


func _step(game: Session) -> void:
	while game.failure.is_empty() and (game.popup_count() > 0 or not game.campaign.page.is_empty()):
		if game.popup_count() > 0:
			game.confirm_popup()
		elif game.campaign.page.options.is_empty():
			error = "dialogue without choices"
			return
		else:
			game.campaign.choose(0)
	if not game.failure.is_empty():
		error = game.failure
		return
	game.advance(1.0 / 24.0)


func _run(folder: String) -> String:
	var game := Session.new()
	game.new_game("freeplay", "normal", 1988, {"starting_employees": false})
	if not game.name_studio("长线工作室"):
		return "name rejected"
	balance = game.finance.funds
	game.finance.funds_changed.connect(_post)
	game.clock.new_month.connect(func() -> void:
		months.append([game.clock.time, game.clock.month, game.finance.funds, game.finance.value("loans", 12 if game.clock.month == 1 else game.clock.month - 1)]))
	game.clock.new_year.connect(func() -> void: years.append([game.clock.time, game.clock.year]))
	if not game.finance.change_loan(50000):
		return "loan rejected"
	var restored: Session
	# 24 Hz at 0.75 days/s gives exactly 32 steps per day.
	for tick in range(1, 720 * 32 + 1):
		_step(game)
		if not error.is_empty():
			return error
		if game.clock.time != tick / 32.0 or game.finance.funds != balance:
			return "tick %d: time or ledger mismatch" % tick
		if tick == 240 * 32:
			var path := folder.path_join("year-one.save")
			restored = Session.new()
			if game.save_game(path) != OK or restored.load_game(path) != OK:
				return "save or load failed"
		elif restored != null:
			_step(restored)
			if not error.is_empty():
				return error
		if restored != null:
			if game.rng.state != restored.rng.state or game.clock.time != restored.clock.time or game.finance.funds != restored.finance.funds or game.popup != restored.popup:
				return "tick %d: restored RNG, time, funds or popup diverged" % tick
			if tick % 640 == 0 and game.finance.snapshot() != restored.finance.snapshot():
				return "tick %d: restored financial history diverged" % tick
	if years != [[240.0, 1989], [480.0, 1990], [720.0, 1991]] or months.size() != 36:
		return "boundary count or year date mismatch"
	for index in 36:
		var date := (index + 1) * 20.0
		if (index + 1) % 12 != 0:
			date += 1.0 / 32.0
		var expected := 50000.0 if index == 0 else -50000.0 * 0.006666666666666666
		if months[index][0] != date or months[index][1] != (index + 1) % 12 + 1 or months[index][3] != expected:
			return "month %d: boundary or loan history mismatch" % (index + 1)
	return ""


func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		quit(1)
		return
	var failure := _run(folder)
	var report := FileAccess.open(folder.path_join("long-run.json"), FileAccess.WRITE)
	if report == null:
		quit(1)
		return
	report.store_string(JSON.stringify({"failure": failure, "months": months, "years": years, "ledger": ledger}, "\t", true, true))
	report.close()
	if not failure.is_empty():
		push_error(failure)
	quit(int(not failure.is_empty()))
