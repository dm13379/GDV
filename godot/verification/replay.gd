extends SceneTree

const Session = preload("res://sim/session.gd")
const Calendar = preload("res://sim/calendar.gd")
const Finance = preload("res://sim/finance.gd")
const Comparison = preload("res://verification/comparison.gd")
const BankruptcyProbe = preload("res://verification/bankruptcy_probe.gd")
const DevelopmentProbe = preload("res://verification/development_probe.gd")
const RivalProbe = preload("res://verification/rival_probe.gd")
const TrendProbe = preload("res://verification/trend_probe.gd")
const DELTA := 1.0 / 60.0
const OUTSIDE_SIMULATION := [
	"config", "window", "main", "load", "frame", "mod", "campaign", "preview", "menu", "complete"
]

var session := Session.new()
var rows: Array = []
var errors: Array[String] = []
var frame := 0
var balance := 0.0
var practice_inputs: Array[Array] = []
var final_frame := 0
var daily: Array = []
var last_observation: Dictionary = {}


func _initialize() -> void:
	quit(2)
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or args[1] not in ["save", "restart"]:
		printerr("replay.gd -- <directory> save|restart [baseline-directory]")
		return
	var directory := args[0]
	var restart := args[1] == "restart"
	var source := args[2] if args.size() == 3 else "res://verification"
	var oracle: Array = JSON.parse_string(FileAccess.get_file_as_string(source.path_join("trace.json")))
	for row: Array in oracle:
		if row[0] == "practice_rng":
			practice_inputs.append(row)
		elif row[0] == "research":
			final_frame = int(row[1])
	if restart:
		oracle = JSON.parse_string(FileAccess.get_file_as_string(source.path_join("restart.json")))
	var expected: Array = oracle.filter(func(row: Array) -> bool: return row[0] not in OUTSIDE_SIMULATION)
	var save_path := directory.path_join("studio.save")
	if not restart:
		var bankruptcy := source.path_join("../finance/trace.json" if args.size() == 3 else "bankruptcy.json")
		var credit: Array = JSON.parse_string(FileAccess.get_file_as_string(bankruptcy))
		expected = credit + expected
		BankruptcyProbe.capture(rows)
		_check_calendar_and_ledger()
		_start(source)
		var saved := session.save_game(save_path)
		if saved != OK:
			printerr(error_string(saved))
			return
	var loaded := Session.new()
	var status := loaded.load_game(save_path)
	if status != OK:
		printerr(error_string(status))
		return
	rows.append(["reload", loaded.mode, loaded.difficulty, loaded.finance.funds,
			loaded.clock.day, loaded.clock.time])
	rows.append(["reload-ledger", loaded.finance.value("marketing"), loaded.finance.value("contracts")])
	var checkpoint := directory.path_join("continuation.bin")
	if restart:
		session = loaded
		RivalProbe.bind(session, source)
		TrendProbe.bind(session, source)
		session.market.platforms.daily_observed.connect(_observe_platform)
		errors.append_array(Comparison.compare(expected, rows))
		rows.clear()
	else:
		var restored := loaded.market.platforms
		for id: String in restored.active:
			var item: Dictionary = restored.active[id]
			_observe_platform(restored.elapsed, id, restored.catalog[id].defaultAttractiveness + item.game_appeal,
					item.appeal, item.attractiveness, item.users)
	_continue_year()
	errors.append_array(RivalProbe.differences(session))
	errors.append_array(TrendProbe.differences(session))
	var platforms := session.market.platforms
	if not platforms.advertisement_mismatch.is_empty():
		errors.append("平台广告抽样顺序不同 " + str(platforms.advertisement_mismatch))
	if not platforms.advertisement_draws.is_empty():
		errors.append("未使用的平台广告抽样数 %d" % platforms.advertisement_draws.size())
	if not platforms.background_mismatch.is_empty():
		errors.append("市场游戏抽样顺序不同 " + str(platforms.background_mismatch))
	if not platforms.background_draws.is_empty():
		errors.append("未使用的市场游戏抽样数 %d" % platforms.background_draws.size())
	if restart:
		var previous := FileAccess.open(checkpoint, FileAccess.READ)
		if previous == null:
			printerr(error_string(FileAccess.get_open_error()))
			return
		var original: Dictionary = previous.get_var()
		errors.append_array(Comparison.compare(original.rows, rows))
		errors.append_array(Comparison.compare(original.daily, daily))
		var resumed := session.snapshot()
		for key: String in original.state:
			if not resumed.has(key) or original.state[key] != resumed[key]:
				errors.append("跨进程续玩后状态不同 " + key)
		if original.state.size() != resumed.size():
			errors.append("跨进程续玩后状态字段数量不同")
	else:
		errors.append_array(Comparison.compare(expected, rows))
		var observations: Array = JSON.parse_string(FileAccess.get_file_as_string(source.path_join("platform-daily.json")))
		var daily_reference: Array = []
		var last_time: Dictionary = {}
		for observation: Array in observations:
			daily_reference.append(_daily_record(observation, last_time))
		errors.append_array(Comparison.compare(daily_reference, daily))
		var stream := FileAccess.open(checkpoint, FileAccess.WRITE)
		if stream == null:
			printerr(error_string(FileAccess.get_open_error()))
			return
		var start := rows.find_custom(func(row: Array) -> bool: return row[0] == "loan")
		stream.store_var({"rows": rows.slice(start), "state": session.snapshot(),
				"daily": daily.filter(func(row: Array) -> bool: return row[1] > loaded.clock.time)})
		stream.close()
	for suffix: String in ["", "-daily"]:
		var output := FileAccess.open(directory.path_join(args[1] + suffix + ".json"), FileAccess.WRITE)
		if output == null:
			printerr(error_string(FileAccess.get_open_error()))
			return
		output.store_string(JSON.stringify(rows if suffix.is_empty() else daily, "\t", true, true))
		output.close()
	for message in errors:
		print(message)
	print("REPLAY_DONE ", args[1], " ", rows.size(), " rows, ", errors.size(), " differences")
	quit(0 if errors.is_empty() else 1)


func _check_calendar_and_ledger() -> void:
	var clock := Calendar.new()
	clock.time_set.connect(func(time: float) -> void:
		rows.append(["time", time, clock.day, clock.week, clock.month, clock.year])
	)
	clock.set_time(239)
	var history := Finance.new(0, clock.month)
	history.post(1000, "loans")
	history.post(-235, "paychecks")
	rows.append(["history", history.value("loans"), history.value("paychecks")])
	clock.set_time(241)
	history.close_month(clock.month)
	history.post(-500, "loans")
	var restored := Finance.new()
	restored.restore(bytes_to_var(var_to_bytes(history.snapshot())))
	rows.append(["restored", restored.value("loans", 12), restored.value("paychecks", 12),
			restored.value("loans")])


func _start(source: String) -> void:
	session.new_game("freeplay", "normal", 1609459200)
	RivalProbe.bind(session, source)
	TrendProbe.bind(session, source)
	session.market.platforms.daily_observed.connect(_observe_platform)
	var background: Array = JSON.parse_string(FileAccess.get_file_as_string(source.path_join("platform-input.json")))
	if not session.market.platforms.replay_background(background):
		errors.append("市场游戏初始抽样不匹配")
	var draws: Array = JSON.parse_string(FileAccess.get_file_as_string(source.path_join("platform.json")))
	for draw: Array in draws:
		if draw[0] in ["roll", "boost", "duration"]:
			session.market.platforms.advertisement_draws.append(draw)
	var clock := session.clock
	var finance := session.finance
	rows.append(["world", session.mode, finance.funds, clock.time])
	finance.post(-4200, "marketing")
	rows.append(["marketing", finance.funds, finance.value("marketing")])
	finance.post(12500, "contracts")
	rows.append(["contracts", finance.funds, finance.value("contracts")])
	rows.append(["naming", session.popup])
	if not session.name_studio("Prowfish"):
		errors.append("命名失败")
	rows.append(["studio", session.studio_name, session.popup_count(), clock.paused])
	if clock.speed != 1:
		clock.set_speed(1)
	var on_day := func() -> void: rows.append(["day", clock.time, clock.day, finance.funds])
	clock.new_day.connect(on_day)
	for i in 120:
		session.advance(DELTA)
	clock.new_day.disconnect(on_day)
	rows.append(["progress", clock.time, clock.passed_time, finance.funds, clock.paused, clock.speed])
	_dismiss()
	rows.append(["remaining", session.popup_count(), clock.paused])
	clock.set_speed(0)


func _observe_platform(time: float, id: String, base: float, background: float,
		appeal: float, users: int) -> void:
	daily.append(_daily_record([time, id, base, background, appeal, users], last_observation))


func _daily_record(observation: Array, last_time: Dictionary) -> Array:
	var id: String = observation[1]
	var topic := "platform-recalculation" if last_time.get(id) == observation[0] else "platform-day"
	last_time[id] = observation[0]
	return [topic] + observation


func _dismiss() -> void:
	while session.clock.paused:
		var title := session.popup
		if title.is_empty():
			errors.append("无弹窗时暂停，帧 %d" % frame)
			return
		if frame == 0:
			rows.append(["popup", title])
		else:
			var clock := session.clock
			rows.append(["choice", frame, title, 1, clock.time, clock.real_speed, clock.simulated_time])
		session.confirm_popup()
		if session.popup == title and session.clock.paused:
			errors.append("弹窗未关闭 " + title)
			return


func _continue_year() -> void:
	var clock := session.clock
	var finance := session.finance
	balance = finance.funds
	finance.funds_changed.connect(_post)
	if not finance.change_loan(50000):
		errors.append("贷款失败")
	rows.append(["loan", finance.funds, finance.loan, finance.value("loans")])
	if clock.speed != 1:
		clock.set_speed(1)
	for i in 3400:
		var month := clock.month
		session.advance(DELTA)
		if month != clock.month:
			var total := 0.0
			for amount: Variant in session.office.monthly_costs(session.staff.employees).values():
				total += float(amount)
			rows.append(["month", month, finance.funds, total, finance.value("loans", month)])
		_dismiss()
		if clock.paused:
			return
	rows.append(["end", clock.time, finance.funds, finance.loan, clock.month])
	DevelopmentProbe.capture(session, rows)
	var boundaries: Array[Signal] = [
		clock.new_day, clock.new_week, clock.new_month, clock.new_year, clock.new_timeline
	]
	for event in boundaries:
		event.connect(_boundary.bind(String(event.get_name()).to_upper()))
	for speed in 6:
		clock.set_speed(speed)
		_sample(speed)
	clock.pause()
	_sample("pause")
	clock.resume()
	_sample("resume")
	while clock.year < 1989:
		_dismiss()
		var before := clock.time
		frame += 1
		session.advance(DELTA)
		if clock.time <= before:
			errors.append("跨年时日历停止推进，帧 %d" % frame)
			return
	rows.append(["year", frame, clock.year, clock.time, finance.funds, finance.loan])
	for event in boundaries:
		event.disconnect(_boundary.bind(String(event.get_name()).to_upper()))
	session.development.research.practice_roll = _practice_roll
	DevelopmentProbe.capture_after_year(session, rows, _tick, frame, final_frame)
	session.development.research.practice_roll = Callable()


func _practice_roll(skill: String, kind: String, low: float, high: float) -> float:
	var value: float
	if practice_inputs.is_empty() or practice_inputs[0].slice(2, 6) != [skill, kind, low, high]:
		errors.append("练习随机输入不匹配，帧 %d，%s %s" % [frame, skill, kind])
		if kind == "experience":
			value = session.rng.randi_range(int(low), int(high))
		else:
			value = session.rng.randf_range(low, high)
	else:
		value = float(practice_inputs.pop_front()[6])
	rows.append(["practice_rng", frame, skill, kind, low, high, value])
	return value


func _tick() -> void:
	frame += 1
	session.advance(DELTA)
	_dismiss()


func _post(amount: float, reported: float) -> void:
	balance += amount
	if balance != reported:
		errors.append("流水与余额不符 %s ≠ %s" % [balance, reported])
		balance = reported


func _sample(action: Variant) -> void:
	frame += 1
	session.advance(DELTA)
	var clock := session.clock
	rows.append(["speed", frame, action, clock.speed, clock.paused, clock.time,
			clock.passed_time, session.finance.funds])


func _boundary(event: String) -> void:
	var clock := session.clock
	rows.append(["boundary", frame, event, clock.time, clock.day, clock.week, clock.month,
			clock.year, session.finance.funds])
