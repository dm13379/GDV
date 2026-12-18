extends RefCounted

signal started(game: Dictionary)
signal published(game: Dictionary)
signal cancelled(game: Dictionary)

const catalog = preload("res://sim/development/catalog.gd")
const PRICES = catalog.PRICE_POINTS
const Release = preload("res://sim/development/release.gd")
const Employee = preload("res://sim/staff/employee.gd")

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
var active: Dictionary = {}
var released: Dictionary[int, Dictionary] = {}
var dev_speed_multiplier := 1.0
var _next_id := 1
var _last_day: int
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
	engines.licensing.active_platforms = market.platforms.active.keys()
	var title: String = setup.get("engine_name", "")
	if not title.is_empty():
		engines.licensing.starting_engine(title, clock.year, clock.month, engines.owned, rng)
		engines.revisions[title] = [engines.owned[title].duplicate(true)]
	engines.licensing.generate(setup.get("engine_count", 0), clock.year, clock.month, clock.time, rng)
	research.setup(clock.year, clock.month, setup.get("randomize_starting", false), rng, setup.get("unlock_tech", false))
	reviews.setup(setup, rng)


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
	if not engines.active.is_empty() or active.get("team") == team:
		return "team"
	var members := _work.engine_staff(self, team)
	if not engines.can_begin(title, features, mode, clock.year, clock.month, researched, members, market.platforms.active.keys()):
		return "engine"
	var cost := engines.cost(title, features, mode)
	if cost > finance.funds:
		return "funds"
	if not engines.begin(title, features, mode):
		return "engine"
	engines.active.team = team
	if cost > 0:
		finance.post(-cost, "game_projects")
	return ""


func start_game(config: Dictionary) -> String:
	var game := config.duplicate(true)
	var team := int(game.get("team", 1))
	if not active.is_empty() or engines.active.get("team") == team or staff.team_members(team).is_empty():
		return "team"
	game.team = team
	game.dev_type = game.get("dev_type", "new_game")
	if game.has("sequel_to"):
		if not released.has(game.sequel_to):
			return "sequel_to"
		var base: Dictionary = released[game.sequel_to]
		game.original_type = base.dev_type
		game.base_features = base.features.duplicate()
		game.original_features = base.features.keys()
		if game.dev_type == "new_expansion":
			game.engine = base.engine
			game.genre = base.genre
			game.theme = base.theme
	if not engines.owned.has(game.get("engine")):
		return "engine"
	var engine: Dictionary = engines.owned[game.engine]
	game.researched = researched
	game.facts = facts
	var problem := catalog.validate(game, engine.features)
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
	var ids := catalog.mandatory_tasks(game.dev_type)
	ids.append_array(game.selected_tasks)
	var tasks: Array[Dictionary] = []
	var cost := 0
	for id: String in ids:
		var data: Dictionary = catalog.TASKS[id]
		tasks.append(data)
		if id in game.selected_tasks:
			cost += roundi(float(data.get("cost", 0)) * float(game.get("priorities", {}).get(data.category, 1)))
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
	active = game
	market.drafts[game.id] = game
	if cost > 0:
		finance.post(-cost, "game_projects")
	started.emit(game)
	return ""


func cancel_game() -> void:
	if active.is_empty():
		return
	var game := active
	testing.cancel(game)
	market.drafts.erase(game.id)
	active = {}
	cancelled.emit(game)


func worker(person: Employee, delta: float) -> Dictionary:
	return _work.worker(self, person, delta)


func work_points(person: Employee, skill: String, delta: float) -> float:
	return _work.work_points(self, person, skill, delta)


func _researcher(person: Employee) -> Dictionary:
	return {"person": person, "id": person.id, "skills": person.skills,
		"workplace": person.desk >= 0, "day": clock.time}


func begin_research(id: String, employee_id: int) -> bool:
	if not staff.can_research(employee_id) or testing.occupied(employee_id):
		return false
	return research.begin(id, _researcher(staff.employees[employee_id]), clock.year, clock.month)


func begin_design(kind: String, employee_id: int) -> bool:
	if not staff.can_research(employee_id) or testing.occupied(employee_id):
		return false
	return research.begin_design(kind, _researcher(staff.employees[employee_id]), clock.time)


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
		if not staff.can_research(id) or staff.paths.has(id) or person.desk < 0:
			continue
		var input := _researcher(person)
		input.efficiency = work_points(person, research.active[id].field, 1.0)
		research.work(input, delta, clock.year, clock.month)


func release(now: float) -> String:
	if active.is_empty() or not active.ready:
		return "stage"
	var game := active
	game.release_date = now
	game.announced = true
	game.year = clock.year
	game.day_of_year = fmod(now, 240.0)
	game.verdict = reviews.evaluate(game)
	game.score = game.verdict.score
	game.rating = game.verdict.rating
	game.real_rating = game.rating
	game.bribe_boosts = {}
	for reviewer: String in reviews.MEDIA:
		game.bribe_boosts[reviewer] = market.ads.press.rating_boost(game.id, reviewer)
	Release.prepare(game, catalog, market)
	reviews.record_release(game)
	released[game.id] = game
	active = {}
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
	return {"active": active, "released": released, "next_id": _next_id, "last_day": _last_day,
		"engines": engines.snapshot(), "reviews": reviews.snapshot(), "research": research.snapshot(),
		"testing": testing.snapshot(), "speed": dev_speed_multiplier}.duplicate(true)


func restore(data: Dictionary) -> void:
	active = data.active.duplicate(true)
	released.assign(data.released.duplicate(true))
	for id: int in released:
		if market.products.has(id):
			released[id] = market.products[id].game
	if not active.is_empty():
		market.drafts[active.id] = active
	_next_id = data.next_id
	_last_day = data.last_day
	dev_speed_multiplier = data.speed
	engines.restore(data.engines)
	reviews.restore(data.reviews)
	research.restore(data.research)
	testing.restore(data.testing)
