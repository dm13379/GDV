extends RefCounted

signal started(game: Dictionary)
signal published(game: Dictionary)
signal cancelled(game: Dictionary)
signal ready_to_release(game: Dictionary)
signal engine_started(title: String, mode: String)
signal initial_finish(game: Dictionary)
signal notable_engine(title: String, body: String)

const Catalog = preload("res://sim/development/catalog.gd")
const PRICES = Catalog.PRICE_POINTS
const Editions = preload("res://sim/development/editions.gd")
const Release = preload("res://sim/development/release.gd")
const Employee = preload("res://sim/staff/employee.gd")

var catalog := Catalog.new()
var engines := preload("res://sim/development/engines.gd").new()
var reviews := preload("res://sim/development/reviews.gd").new()
var flow := preload("res://sim/development/progress.gd").new()
var research := preload("res://sim/development/research.gd").new()
var testing := preload("res://sim/development/testing.gd").new()
var _work := preload("res://sim/development/work.gd").new()
var staff: RefCounted
var finance: RefCounted
var market: RefCounted
var clock: RefCounted
var rng: RandomNumberGenerator
var games: Dictionary[int, Dictionary] = {}
var _selected_team := 1
var active: Dictionary:
	get:
		return games.get(_selected_team, {})
var released: Dictionary[int, Dictionary] = {}
var dev_speed_multiplier := 1.0
var _next_id := 1
var _last_day: int
var quietly_notify_of_new_engines: bool:
	get:
		return engines.licensing.quiet_notifications
	set(value):
		engines.licensing.quiet_notifications = value
var researched: Array:
	get:
		return research.researched
var facts: Array:
	get:
		return research.facts(clock.year, clock.month)


func bind(team: RefCounted, ledger: RefCounted, sales: RefCounted, random: RandomNumberGenerator,
		calendar: RefCounted, setup: Dictionary = {}) -> void:
	staff = team
	finance = ledger
	market = sales
	rng = random
	clock = calendar
	_last_day = floori(clock.time)
	dev_speed_multiplier = setup.get("dev_speed_multiplier", 1.0)
	finance.engine_sale_due.connect(_engine_income)
	engines.licensing.released.connect(_engine_release)
	engines.licensing.active_platforms = market.platforms.active.keys()
	var title: String = setup.get("engine_name", "")
	if not title.is_empty():
		engines.licensing.starting_engine(title, clock.year, clock.month, engines.owned, rng)
		engines.revisions[title] = [engines.owned[title].duplicate(true)]
	engines.licensing.generate(setup.get("engine_count", 0), clock.year, clock.month, clock.time, rng)
	research.setup(clock.year, clock.month, setup.get("randomize_starting", false), rng, setup.get("unlock_tech", false))
	reviews.setup(setup, rng)


func _engine_release(title: String, sequel: bool, feature: String) -> void:
	if not sequel or feature.is_empty():
		return
	var technology: Dictionary = engines.catalog[feature]
	var detail: String = technology.get("notableFeatureText",
		tr("One notable feature that this engine has is 'NOTABLE_FEATURE', which is new tech.").replace("NOTABLE_FEATURE", technology.display))
	var body := tr("NEW_ENGINE has been released.IS_SEQUEL NOTABLE_FEATURES")
	body = body.replace("NEW_ENGINE", title).replace("IS_SEQUEL", tr(" The engine is a large update to their previous engine."))
	notable_engine.emit(tr("New Engine Available"), body.replace("NOTABLE_FEATURES", detail))


func _engine_income() -> void:
	var income := engines.licensing.monthly_income(engines.owned, rng)
	if income > 0:
		finance.post(income, "engine_licensing")


func on_month() -> void:
	engines.licensing.active_platforms = market.platforms.active.keys()
	engines.licensing.monthly_release(clock.year, clock.month, clock.time, rng)


func purchase_engine(title: String) -> String:
	var cost := engines.licensing.purchase(title, floori(finance.funds), engines.owned)
	if cost < 0:
		return "engine"
	engines.revisions[title] = [engines.owned[title].duplicate(true)]
	if cost > 0:
		finance.post(-cost, "engine_licensing")
	return ""


func start_engine(title: String, features: Array, mode: String = "new_engine", team: int = 1) -> String:
	if engines.projects.has(team) or games.has(team):
		return "team"
	var members := _work.engine_staff(self, team)
	if not engines.can_begin(title, features, mode, clock.year, clock.month, researched, members, market.platforms.active.keys(), team):
		return "engine"
	var cost := engines.cost(title, features, mode, team)
	if cost > finance.funds:
		return "funds"
	if not engines.begin(title, features, mode, team):
		return "engine"
	if cost > 0:
		finance.post(-cost, "game_projects")
	engine_started.emit(title, mode)
	return ""


func start_game(config: Dictionary) -> String:
	var game := config.duplicate(true)
	var team := int(game.get("team", 1))
	if games.has(team) or engines.projects.has(team) or staff.team_members(team).is_empty():
		return "team"
	game.team = team
	game.dev_type = game.get("dev_type", "new_game")
	var inheritance := Release.inherit_game(game, released)
	if not inheritance.is_empty():
		return inheritance
	if not engines.owned.has(game.get("engine")):
		return "engine"
	var engine: Dictionary = engines.owned[game.engine]
	game.researched = researched
	game.facts = facts
	var problem := Catalog.validate(game, engine.features)
	game.erase("researched")
	game.erase("facts")
	if not problem.is_empty():
		return problem
	game.scale = float(game.get("scale", 1.0))
	if game.scale < 1.0 or game.scale > (8.0 if game.dev_type == "new_expansion" else 20.0):
		return "scale"
	game.platform_difficulty = 0.0
	var seen: Dictionary = {}
	for id: String in game.platforms:
		if not market.platforms.active.has(id) or not market.platforms.licenses.has(id) or seen.has(id):
			return "platforms"
		seen[id] = true
		if game.scale > market.platforms.max_scale(id):
			return "scale"
		game.platform_difficulty += market.platforms.active[id].difficulty
	game.selected_tasks = game.get("tasks", [])
	var ids := Catalog.mandatory_tasks(game.dev_type)
	ids.append_array(game.selected_tasks)
	var tasks: Array[Dictionary] = []
	var cost := 0
	for id: String in ids:
		var data: Dictionary = catalog.TASKS[id]
		tasks.append(data)
		if id in game.selected_tasks:
			cost += roundi(float(data.get("cost", 0)) * float(game.get("priorities", {}).get(data.category, 1)))
	Editions.setup(game)
	cost += game.edition_payment
	if cost > finance.funds:
		return "funds"
	game.id = _next_id
	_next_id += 1
	game.announced = false
	game.year = clock.year
	game.start_of_work = clock.time
	game.cost = cost
	game.ease_of_use = engine.ease_of_use
	game.performance = engine.performance
	game.development_speed = engine.speed
	game.engine_features = {}
	game.quality = {}
	for aspect: String in reviews.ASPECTS:
		game.quality[aspect] = 0.0
	for feature: String in engine.features:
		game.engine_features[feature] = true
		var tech: Dictionary = engines.catalog[feature]
		if not tech.has("implementation"):
			for aspect: String in tech.get("gameQuality", {}):
				game.quality[aspect] += tech.gameQuality[aspect]
	flow.start(game, tasks)
	games[team] = game
	select_team(team)
	market.drafts[game.id] = game
	if cost > 0:
		finance.post(-cost, "game_projects")
	started.emit(game)
	return ""


func select_team(team: int) -> void:
	_selected_team = team
	engines.select_team(team)


func _remove_project(game: Dictionary) -> void:
	market.drafts.erase(game.id)
	games.erase(game.team)
	if not games.is_empty():
		_selected_team = games.keys().front()


func cancel_game() -> void:
	if active.is_empty():
		return
	var game := active
	testing.cancel(game)
	_remove_project(game)
	cancelled.emit(game)


func worker(person: Employee, delta: float) -> Dictionary:
	return _work.worker(self, person, delta)


func work_points(person: Employee, skill: String, delta: float) -> float:
	return _work.work_points(self, person, skill, delta)


func _researcher(person: Employee) -> Dictionary:
	return {"person": person, "id": person.id, "skills": person.skills, "role": person.role,
		"workplace": person.desk >= 0, "day": clock.time, "book_boosts": staff.book_boosts(person.id)}


func begin_research(id: String, employee_id: int) -> bool:
	if not staff.can_research(employee_id) or testing.occupied(employee_id):
		return false
	return research.begin(id, _researcher(staff.employees[employee_id]), clock.year, clock.month)


func begin_design(kind: String, employee_id: int) -> bool:
	if not staff.can_research(employee_id) or testing.occupied(employee_id):
		return false
	return research.begin_design(kind, _researcher(staff.employees[employee_id]), clock.time)


func begin_auto_research(employee_id: int) -> bool:
	if not staff.can_research(employee_id) or testing.occupied(employee_id):
		return false
	return research.begin_auto(_researcher(staff.employees[employee_id]), clock.year, clock.month)


func advance(delta: float) -> void:
	var today := floori(clock.time)
	testing.tick(self, delta, today != _last_day)
	_last_day = today
	_work.advance(self, delta)
	for id: int in research.active.keys():
		if not staff.employees.has(id):
			research.cancel(id)
			continue
		var person: Employee = staff.employees[id]
		if not staff.can_research(id) or testing.occupied(id) or staff.paths.has(id) or person.desk < 0:
			continue
		var input := _researcher(person)
		input.efficiency = work_points(person, research.active[id].field, 1.0)
		research.work(input, delta, clock.year, clock.month)


func release(now: float) -> String:
	if active.is_empty() or not active.ready:
		return "stage"
	var game := active
	if game.dev_type == "new_mmo" and market.mmo.warn_before_release(str(game.id), game.name, rng):
		return "server_capacity"
	game.release_date = now
	game.announced = true
	game.year = clock.year
	game.day_of_year = fmod(now, 240.0)
	game.verdict = reviews.evaluate(game)
	game.score = game.verdict.score
	game.rating = game.verdict.rating
	game.bribe_boosts = {}
	for reviewer: String in reviews.MEDIA:
		game.bribe_boosts[reviewer] = market.ads.press.rating_boost(game.id, reviewer)
	Release.prepare(game, catalog, market, reviews, rng)
	var reaction := Editions.reaction(game, market.reputation)
	market._change_reputation(reaction.reputation)
	market._change_opinion(reaction.opinion)
	reviews.record_release(game)
	released[game.id] = game
	_remove_project(game)
	market.release(game)
	published.emit(game)
	return ""


static func price_factor(price: float) -> float:
	return lerpf(1.0, 0.1, (price - 4.99) / 55.0)


static func ideal_price(maximum: float, scale: float) -> float:
	var limit := scale / maximum * 59.99
	var result := 4.99
	for price: float in PRICES:
		if price >= limit:
			break
		result = price
	return result


func snapshot() -> Dictionary:
	return {"games": games, "selected_team": _selected_team, "released": released, "next_id": _next_id, "last_day": _last_day,
		"engines": engines.snapshot(), "reviews": reviews.snapshot(), "research": research.snapshot(),
		"testing": testing.snapshot(), "speed": dev_speed_multiplier}.duplicate(true)


func restore(data: Dictionary) -> void:
	games.assign(data.games.duplicate(true))
	_selected_team = data.selected_team
	released.assign(data.released.duplicate(true))
	for id: int in released:
		if market.products.has(id):
			released[id] = market.products[id].game
	for game: Dictionary in games.values():
		market.drafts[game.id] = game
	_next_id = data.next_id
	_last_day = data.last_day
	dev_speed_multiplier = data.speed
	engines.restore(data.engines)
	reviews.restore(data.reviews)
	research.restore(data.research)
	testing.restore(data.testing)
