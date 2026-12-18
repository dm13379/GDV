extends RefCounted

signal popup_changed(title: String)
signal event_posted(text: String, importance: int, target: String)
signal game_over(reason: String)

const Calendar = preload("res://sim/calendar.gd")
const Finance = preload("res://sim/finance.gd")
const Staff = preload("res://sim/staff.gd")
const Office = preload("res://sim/office.gd")
const Market = preload("res://sim/market.gd")
const AutoInterview = preload("res://sim/market/ads/auto_interview.gd")
const Campaign = preload("res://sim/campaign.gd")
const Development = preload("res://sim/development.gd")
const Business = preload("res://sim/business.gd")
const AnnualGoals = preload("res://sim/annual_goals.gd")
const SaveFile = preload("res://sim/save_file.gd")
const DIFFICULTIES := {
	"ultra_easy": {"salary": 0.5, "dev_speed_multiplier": 1.6, "sale_multiplier": 1.5},
	"very_easy": {"salary": 0.7, "dev_speed_multiplier": 1.35, "sale_multiplier": 1.3},
	"easy": {"salary": 0.8, "dev_speed_multiplier": 1.15, "sale_multiplier": 1.15},
	"normal": {"salary": 1.0, "dev_speed_multiplier": 1.0, "sale_multiplier": 1.0},
}
const MAPS := ["story_mode", "back_in_the_game", "pay_denbts", "ravioli_and_pepperoni", "console_domination"]
const NAME_PROMPT := "Enter Studio Name"

var mode: String
var playthrough_id: String
var event_log: Array[Dictionary] = []
var preferences: Dictionary = {}
var difficulty: String
var studio_name: String
var failure: String
var rng: RandomNumberGenerator
var clock: Calendar
var finance: Finance
var staff: Staff
var office: Office
var market: Market
var campaign: Campaign
var development: Development
var business: Business
var annual_goals: AnnualGoals
var _messages: Array[Dictionary] = []
var founder_retiring: bool:
	get:
		return not _messages.is_empty() and _messages.front().get("founder", false)
var popup: String:
	get:
		return "" if _messages.is_empty() else _messages.front().title
var popup_body: String:
	get:
		return "" if _messages.is_empty() else _messages.front().body


func new_game(game_mode: String = "freeplay", level: String = "normal", seed_value: int = 1, options: Dictionary = {}) -> void:
	mode = game_mode
	playthrough_id = ""
	difficulty = level
	studio_name = ""
	failure = ""
	_messages.clear()
	event_log.clear()
	preferences = {
		"auto_activity": false, "auto_manager": false, "always_hype": false,
		"quiet_engines": false, "stop_time_on_game_finish": false, "skip_retire": false
	}
	rng = RandomNumberGenerator.new()
	rng.seed = seed_value
	campaign = Campaign.new()
	var opening: Array[Dictionary] = []
	var capture := func(effect: Dictionary) -> void: opening.append(effect)
	campaign.effect_requested.connect(capture)
	var config := campaign.start(mode, rng, options)
	campaign.effect_requested.disconnect(capture)
	if config.is_empty():
		return
	config.merge(DIFFICULTIES[difficulty])
	if options.has("player"):
		config.player = options.player.duplicate(true)
	for key: String in ["randomize_genre_theme", "randomize_genre_quality", "randomize_platforms", "randomize_starting"]:
		config[key] = options.get(key, false)
	clock = Calendar.new()
	clock.timescale = options.get("timescale", clock.timescale)
	clock.set_time(config.time)
	finance = Finance.new(config.funds, clock.month)
	office = Office.new()
	office.current_day = clock.time
	office.reset(config.map, finance, config.objects)
	staff = Staff.new()
	staff.setup(rng, config.salary, config)
	staff.set_office(office)
	market = Market.new()
	market.reset(clock.year, clock.month, rng, config.advertising, MAPS.find(config.map) + 1, config)
	_bind()
	_show(NAME_PROMPT)
	for effect: Dictionary in opening:
		_effect(effect)
	annual_goals.start()


func _bind() -> void:
	office.weather.bind(clock, rng.seed)
	office.building_purchases = campaign.config.get("building_purchases", true)
	office.construction_event.connect(_construction)
	market.mmo.bind(staff, campaign)
	market.rivals.player.funds = finance.funds
	development = Development.new()
	development.bind(staff, finance, market, rng, clock, campaign.config)
	business = Business.new()
	business.bind(clock, finance, staff, market, development, rng)
	annual_goals = AnnualGoals.new()
	annual_goals.bind(clock, staff, development, rng)
	annual_goals.popup_requested.connect(_show)
	campaign.staff = staff
	campaign.popup_requested.connect(_show)
	campaign.dialogue_changed.connect(_dialogue_changed)
	campaign.effect_requested.connect(_effect)
	clock.new_day.connect(_day)
	clock.new_week.connect(_week)
	clock.new_month.connect(_month)
	clock.new_year.connect(_year)
	clock.step.connect(_step)
	clock.speed_changed.connect(_speed_changed)
	finance.server_billing_due.connect(_bill_servers)
	finance.funds_changed.connect(_funds_changed)
	finance.loan_changed.connect(_loan_changed)
	finance.bankruptcy.connect(_fail.bind("Bankruptcy"))
	staff.refund.connect(_refund)
	staff.offer_sent.connect(_offer_sent)
	staff.offer_resolved.connect(_offer_resolved)
	staff.activity_finished.connect(_activity_finished)
	staff.activity_proposed.connect(_activity_proposed)
	staff.retirement_notice.connect(_retirement)
	staff.founder_retiring.connect(_founder_retirement)
	market.promotion.connect(_promotion)
	market.income.connect(finance.post)
	market.popup_requested.connect(_show)
	market.platforms.dev_stage_set.connect(_platform_stage)
	market.platforms.dev_search_finished.connect(_platform_search)
	market.rivals.event.connect(_rival_event)
	development.started.connect(_started)
	development.ready_to_release.connect(_ready_to_release)
	development.initial_finish.connect(_initial_finish)
	development.notable_engine.connect(_show)
	development.engine_started.connect(_engine_started)
	development.published.connect(_published)
	development.engines.completed.connect(_engine_completed)


func name_studio(value: String) -> bool:
	if popup != NAME_PROMPT or value.strip_edges().is_empty():
		return false
	studio_name = value
	dispatch("studio.EVENTS.CONFIRM_STUDIO_NAME")
	confirm_popup()
	return true


func popup_count() -> int:
	return _messages.size()


func _show(title: String, body: String = "", closed: String = "", founder: bool = false) -> void:
	_messages.append({"title": title, "body": body, "closed": closed, "founder": founder})
	if _messages.size() == 1:
		clock.pause()
		clock.break_iteration()
		popup_changed.emit(title)


func confirm_popup() -> void:
	if _messages.is_empty() or founder_retiring or (popup == NAME_PROMPT and studio_name.is_empty()):
		return
	_close_popup()


func _close_popup() -> void:
	var message: Dictionary = _messages.pop_front()
	if not message.closed.is_empty():
		dispatch(message.closed)
	if _messages.is_empty():
		dispatch("frameController.EVENTS.CLEARED_FRAMES")
		_dialogue_changed(campaign.page)
	popup_changed.emit(popup)


func _dialogue_changed(page: Dictionary) -> void:
	if not page.is_empty():
		clock.pause()
		clock.break_iteration()
	elif _messages.is_empty() and failure.is_empty():
		clock.resume()


func advance(delta: float) -> void:
	if failure.is_empty():
		clock.advance(delta)


func _step(delta: float) -> void:
	office.current_day = clock.time
	staff.advance(delta, office)
	market.mmo.advance_feedback(delta * clock.timescale, rng)
	development.advance(delta)


func _day() -> void:
	office.current_day = clock.time
	staff.on_day(floori(clock.time), rng, finance.funds, market.reputation)
	market.drafts.clear()
	for game: Dictionary in development.games.values():
		market.drafts[game.id] = game
	market.on_day(clock.year, clock.month, clock.day, rng, clock.time)
	business.on_day()
	dispatch("day")


func _week() -> void:
	staff.on_week(development)
	market.mmo.owned_capacity = office.server_capacity()
	var people: Array[Dictionary] = []
	for person: RefCounted in staff.employees.values():
		people.append(person.snapshot())
	var reputation := market.reputation
	market.on_week(rng, people)
	if reputation != market.reputation:
		dispatch("studio.EVENTS.REPUTATION_CHANGED")
	business.on_week()
	dispatch("week")


func _month() -> void:
	var paid := finance.first_payment_done
	finance.close_month(clock.month, office.monthly_costs(staff.employees), staff.salaries(clock.time))
	staff.on_month(rng, finance.unpaid_from, clock.time, paid, preferences.auto_activity)
	market.on_month(rng)
	development.quietly_notify_of_new_engines = preferences.quiet_engines
	development.on_month()
	business.on_month()
	dispatch("month")


func _year() -> void:
	dispatch("year")


func _bill_servers() -> void:
	var rent := market.mmo.monthly_rent()
	if rent > 0:
		finance.post(-rent, "server_expenses")


func schedule_activity(id: String, auto: bool = false) -> bool:
	var cost := staff.activities.schedule(id, clock.time, staff.employees, rng, int(finance.funds), auto)
	if cost == 0:
		return false
	finance.post(-cost, "activities")
	return true


func _refund(amount: int) -> void:
	finance.post(amount, "activities")


func start_listing(role: String, level: int, budget: int, interests: Array = []) -> bool:
	if finance.funds < budget or not staff.recruitment.start_listing(role, level, budget, interests):
		return false
	finance.post(-budget, "misc")
	return true


func negotiate(id: String, choice: String) -> String:
	var result := market.rivals.negotiate(id, choice, staff, clock.time, rng, finance.funds < 0)
	if result == "left" or result == "stayed":
		dispatch("rivalGameCompany.EVENTS.SUCCEED_STEAL" if result == "left" else "rivalGameCompany.EVENTS.FAIL_STEAL")
	return result


func _platform_stage(id: String, stage: int) -> void:
	dispatch("playerPlatform.EVENTS.DEV_STAGE_SET", {"id": id, "stage": stage})


func _platform_search(id: String) -> void:
	dispatch("playerPlatform.EVENTS.DEV_SEARCH_FINISHED", {"id": id})


func _rival_event(kind: String, company_id: String, data: Dictionary) -> void:
	var action := ""
	match kind:
		"employee_arrived":
			staff.employ(data.employee)
		"attempt_steal":
			action = "ATTEMPT_STEAL"
			_show("Job Offer", "A rival made an offer to an employee. Open Rival Companies to negotiate.")
		"offer_accepted":
			action = "PLAYER_SUCCEED_STEAL"
		"offer_declined":
			action = "PLAYER_FAIL_STEAL"
		"threatened_player":
			action = "THREATENED_PLAYER"
		"court":
			finance.post(data.amount, "penalties")
			action = "FINISHED_COURT"
		"bought_out":
			office.take_over(data.offices)
			for employee: Dictionary in data.staff:
				staff.employ(employee)
			staff.set_office(office)
		"player_slander", "rival_slander":
			action = "PERFORMED_SLANDER"
			if data.found:
				dispatch("rivalGameCompany.EVENTS.SLANDER_FOUND_OUT", data)
			var source := "Your studio" if kind == "player_slander" else "A competitor"
			var result := "succeeded" if data.success else "failed"
			_show("Slander", "%s launched a smear campaign. It %s." % [source, result],
				"rivalGameCompany.EVENTS.SLANDER_POPUP_CLOSED")
		"asked_about_bribe":
			action = "ASKED_ABOUT_BRIBE"
	if not action.is_empty():
		dispatch("rivalGameCompany.EVENTS." + action, data.merged({"company_id": company_id}))


func _funds_changed(change: float, balance: float) -> void:
	market.rivals.player.funds = balance
	dispatch("studio.EVENTS.FUNDS_CHANGED", {"change": change})


func _loan_changed(amount: int) -> void:
	dispatch("studio.EVENTS.CHANGED_LOAN", {"amount": amount})


func _offer_sent(role: String) -> void:
	dispatch("employeeCirculation.EVENTS.JOB_OFFER_SENT", {"role": role})


func _activity_finished(result: Dictionary) -> void:
	dispatch("activities.EVENTS.ACTIVITY_FINISHED", result)


func _activity_proposed(id: String) -> void:
	if preferences.auto_activity and schedule_activity(id, true):
		return
	event_posted.emit(tr("Team-building activity proposed") + " · " + id.capitalize(), 1, "staff")


func _retirement(title: String, body: String) -> void:
	if preferences.skip_retire:
		event_posted.emit(body, 1, "staff")
	else:
		_show(title, body)


func _founder_retirement() -> void:
	_show(tr("Player Character Retired"), tr("Having steered the company and worked on various game projects for years, you've grown old and have retired.\n\nYour descendant inherits the company, and now you will have to create a new player character."), "", true)


func succeed_founder(config: Dictionary) -> bool:
	if not founder_retiring or not staff.succeed_founder(config):
		return false
	_close_popup()
	return true


func _promotion(event: Dictionary) -> void:
	AutoInterview.handle(event, self)


func _offer_resolved(id: int, accepted: bool) -> void:
	if accepted:
		dispatch("studio.EVENTS.EMPLOYEE_HIRED", {"role": staff.employees[id].role, "player": true})


func _construction(event: String) -> void:
	dispatch(event, office.construction_counts())


func dispatch(event: String, details: Dictionary = {}) -> void:
	var games: Array[Dictionary] = []
	games.assign(development.games.values())
	campaign.dispatch(event, clock.time, {
		"year": clock.year, "week": clock.week, "month": clock.month, "time": clock.time,
		"funds": finance.funds, "loan": finance.loan, "employee_count": staff.employees.size(),
		"reputation": int(market.reputation), "studio_name": studio_name, "difficulty": difficulty,
		"staff": staff, "office": office, "market": market, "development": development, "games": games
	}.merged(details, true))


func _speed_changed(speed: int) -> void:
	dispatch("timeline.EVENTS.SPEED_CHANGED", {"speed": speed})


func _started(game: Dictionary) -> void:
	dispatch("gameProject.EVENTS.BEGAN_WORK", game)


func _published(game: Dictionary) -> void:
	dispatch("gameProject.ON_FINISHED_FIRE_EVENT", game)
	dispatch("studio.EVENTS.RELEASED_GAME", game)
	dispatch("gameProject.EVENTS.NEW_REVIEW", game)


func _ready_to_release(game: Dictionary) -> void:
	dispatch("gameProject.EVENTS.REACHED_RELEASE_STATE", game)


func _initial_finish(game: Dictionary) -> void:
	if preferences.stop_time_on_game_finish:
		clock.set_speed(0)
		clock.break_iteration()
	dispatch("gameProject.EVENTS.INITIAL_FINISH", game)


func _engine_started(title: String, kind: String) -> void:
	dispatch("engine.EVENTS.BEGAN_WORK", {"title": title, "mode": kind})


func _engine_completed(title: String, kind: String) -> void:
	dispatch("engine.EVENTS.FINISHED_ENGINE", {"title": title, "mode": kind})


func _effect(data: Dictionary) -> void:
	office.building_purchases = campaign.config.get("building_purchases", true)
	if data.has("stopTime"):
		clock.can_adjust_speed = false
		clock.set_speed(0)
	if data.has("allowTimeAdjustment"):
		clock.can_adjust_speed = data.allowTimeAdjustment
	if data.has("resumeTime"):
		clock.can_adjust_speed = true
		_dialogue_changed(campaign.page)
	if data.has("resetTime"):
		clock.can_adjust_speed = true
		if clock.speed != 1:
			clock.set_speed(1)
	if data.has("quietFunds"):
		finance.post(data.quietFunds, "misc")
	if data.has("popularity") and not development.games.is_empty():
		var first: Dictionary = development.games.values().front()
		first.popularity = first.get("popularity", 0) + data.popularity
	if data.has("jobAcceptChance"):
		staff.job_accept_chance = -1.0 if data.jobAcceptChance == null else data.jobAcceptChance
	match data.get("action", ""):
		"game_over":
			_fail(data.text)
		"hire":
			staff.employ(data.employee)
		"job_seeker":
			staff.add_candidate(data.employee)
		"employee_info":
			var person: Dictionary = data.employee
			var details: Array[String] = [
				"%s · Level %d · Age %d" % [String(person.role).capitalize(), person.level, person.age]
			]
			for skill: String in person.skills:
				if person.skills[skill] > 0:
					details.append("%s  %d" % [skill.capitalize(), person.skills[skill]])
			_show(person.full_name, "\n".join(details))


func _fail(reason: String) -> void:
	failure = reason
	clock.pause()
	clock.break_iteration()
	_show("Game Over", reason)
	game_over.emit(reason)


func snapshot() -> Dictionary:
	return {
		"version": 1, "mode": mode, "difficulty": difficulty, "studio_name": studio_name, "playthrough_id": playthrough_id,
		"failure": failure, "messages": _messages, "seed": rng.seed, "state": rng.state,
		"clock": clock.snapshot(), "finance": finance.snapshot(), "campaign": campaign.snapshot(),
		"office": office.snapshot(), "staff": staff.snapshot(), "market": market.snapshot(),
		"development": development.snapshot(), "business": business.snapshot(), "annual_goals": annual_goals.snapshot(),
		"event_log": event_log, "preferences": preferences
	}.duplicate(true)


func restore(data: Dictionary) -> Error:
	if data.get("version") != 1:
		return ERR_FILE_UNRECOGNIZED
	if not data.has_all(["mode", "difficulty", "studio_name", "playthrough_id", "failure", "messages", "seed", "state", "event_log", "preferences",
			"clock", "finance", "campaign", "office", "staff", "market", "development", "business", "annual_goals"]):
		return ERR_FILE_CORRUPT
	mode = data.mode
	playthrough_id = data.playthrough_id
	difficulty = data.difficulty
	studio_name = data.studio_name
	failure = data.failure
	_messages.assign(data.messages.duplicate(true))
	event_log.assign(data.event_log.duplicate(true))
	preferences = data.preferences.duplicate()
	rng = RandomNumberGenerator.new()
	rng.seed = data.seed
	clock = Calendar.new()
	clock.restore(data.clock)
	finance = Finance.new()
	finance.restore(data.finance)
	campaign = Campaign.new()
	campaign.rng = rng
	campaign.restore(data.campaign)
	office = Office.new()
	office.finance = finance
	office.restore(data.office)
	staff = Staff.new()
	staff.restore(data.staff)
	staff.bind_rng(rng)
	staff.set_office(office)
	market = Market.new()
	market.restore(data.market)
	_bind()
	development.restore(data.development)
	business.restore(data.business)
	annual_goals.restore(data.annual_goals)
	rng.state = data.state
	popup_changed.emit(popup)
	return OK


func save_game(path: String = "user://studio.save") -> Error:
	return SaveFile.write(path, snapshot())


func load_game(path: String = "user://studio.save") -> Error:
	var data := SaveFile.read(path)
	return ERR_FILE_CORRUPT if data.is_empty() else restore(data)
