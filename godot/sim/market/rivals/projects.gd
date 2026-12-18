extends RefCounted

const Content = preload("res://sim/development/catalog.gd")
const Progress = preload("res://sim/development/progress.gd")
const Reviews = preload("res://sim/development/reviews.gd")
const Licensing = preload("res://sim/development/engines/licensing.gd")
const WEIGHTS = preload("res://sim/market/rivals/staff.gd").WEIGHTS
const Employee = preload("res://sim/staff/employee.gd")
const MAIN = preload("res://sim/staff/recruitment.gd").MAIN_SKILL
const Ads = preload("res://sim/market/ads.gd")
const Popularity = preload("res://sim/market/ads/popularity.gd")
const Sales = preload("res://sim/market/sales.gd")
const Trends = preload("res://sim/market/trends.gd")
const FIRST := ["Call of", "Rise of the", "Knights and", "Knights of", "Counter ", "My Wonderful", "Full", "Five Days of", "Need for", "Holy", "Big", "Big Little", "Sea", "Path to", "Hand of", "Deity of", "The Evil", "Streets of", "World of", "Soul of", "Dungeon of", "Den", "Strength & Spells:", "Sword of", "Anonymous", "From God", "Power of", "Dungeons and", "The Oldest Parchments:", "Death to", "Right for", "Zombie", "Universal", "Anime", "Shadow", "Special Service:", "Life is", "Trial of", "Crypt Searcher:", "The Dynasty of", "Day of the", "Avenger Stranger:"]
const LAST := ["Exile", "Blast", "Terrorism", "Dominator", "God", "Warfare", "Outside", "Impact", "Discord", "Storm", "Dead", "Hexagon", "Destroyer", "Heaven", "Destruction", "Annihilation", "Grace", "Limit", "Intervention", "Origins", "Warrior", "Victory", "Ruin", "Overworld", "Underworld", "Induction", "Sacrifice", "Fusion", "War", "Honor", "Deliverance"]

static func _name(c: Dictionary, companies: Dictionary, rng: RandomNumberGenerator) -> String:
	if not c.has("series"):
		var available: Array[String] = []
		for first: String in FIRST:
			var titles: Array[String] = []
			for last: String in LAST:
				var title := first + " " + last
				var reserved := false
				for other: Dictionary in companies.values():
					if title in other.get("series", {}):
						reserved = true
						break
				if not reserved:
					titles.append(title)
			if not titles.is_empty():
				available.append(titles[rng.randi_range(0, titles.size() - 1)])
		c.series = {}
		for i in mini(8, available.size()):
			c.series[available.pop_at(rng.randi_range(0, available.size() - 1))] = 0
	var choice: String = c.series.keys()[rng.randi_range(0, c.series.size() - 1)]
	c.series[choice] += 1
	return choice if c.series[choice] == 1 else "%s %d" % [choice, c.series[choice]]

static func _pick(options: Dictionary, mastery: Dictionary, trends: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0
	var limits := {}
	for id: String in options:
		total += 101 + int(mastery.get(id, 1.0) * 700) + (150 if trends.get(id, false) else 0)
		limits[id] = total
	var roll := rng.randi_range(1, total)
	for id: String in limits:
		if roll <= limits[id]:
			return id
	return ""

static func _design(c: Dictionary, cfg: Dictionary, game: Dictionary, platforms: RefCounted, rng: RandomNumberGenerator) -> void:
	var licenses: Array = c.get_or_add("licenses", ["pc"])
	var available: Array = platforms.active.keys()
	available.sort_custom(func(a: String, b: String) -> bool: return platforms.active[a].users > platforms.active[b].users)
	for id: String in available:
		if id in licenses or platforms.active[id].expired or not platforms.catalog.has(id):
			continue
		var cost := int(platforms.catalog[id].get("licenseCost", 0))
		if cost <= c.funds * 0.15:
			licenses.append(id)
			c.funds -= cost
			break
	var limit := 5 if rng.randi_range(1, 100) <= 30 else 3
	var maximum := INF
	var market_scale := 0.0
	for id: String in available:
		var scale: float = platforms.max_scale(id)
		market_scale = maxf(market_scale, scale)
		if id in licenses and game.platforms.size() < limit and not platforms.active[id].expired:
			game.platforms.append(id)
			maximum = minf(maximum, scale)
			game.platform_difficulty += platforms.active[id].difficulty
	if game.platforms.is_empty():
		return
	var score := 0.0
	var best := {}
	for member: Dictionary in c.staff:
		for field: String in WEIGHTS:
			var level := int(member.skills.get(field, 0))
			score += level * WEIGHTS[field]
			best[field] = maxi(best.get(field, 0), level)
	var affordable := float(c.funds) / float(c.salaries) * 0.5 if c.salaries > 0 else INF
	var bonus := maxf(0.0, affordable - 10.0) * 0.5
	var skill_limit := clampf(score / WEIGHTS.size() / 200.0, 1.0, maximum)
	game.scale = maxf(1.0, minf(1.0 + bonus, minf(maximum, skill_limit + bonus * 0.5)))
	var calculated := minf(1.0, game.scale / market_scale) * float(cfg.maximumPrice)
	game.price = maxf(cfg.minimumPrice, floorf((calculated + 0.01) / 5.0) * 5.0 - 0.01)
	var selected := {}
	var work := 0.0
	for id: String in Reviews.annual_features(game):
		if Content.TASKS.has(id):
			var data: Dictionary = Content.TASKS[id]
			if data.taskID == "game_task" and not data.get("IMPLEMENTATION_TASK", false):
				work += data.totalWork
	var remaining := ceilf(maxf(0.15, work * game.scale / market_scale * 0.9))
	var budget := floorf(c.funds * 0.5) * 0.5
	var paid: Array[Dictionary] = []
	var free: Array[Dictionary] = []
	var perspectives: Array[Dictionary] = []
	var alternatives := {}
	for id: String in Content.TASK_ORDER:
		var data: Dictionary = Content.TASKS[id]
		var option: String = data.get("optionCategory", "")
		if not option.is_empty():
			alternatives.get_or_add(option, []).append(data)
		if data.get("category") == "game_perspective":
			perspectives.append(data)
			continue
		if data.get("invisible", false) or data.get("category") not in Content.NEW_CATEGORIES:
			continue
		var date: Dictionary = data.get("releaseDate", {})
		if date.get("year", 0) * 12 + date.get("month", 1) > game.year * 12 + game.month:
			continue
		if data.get("minimumLevel", 0) > best.get(data.workField, 0):
			continue
		var cost := int(data.get("cost", 0))
		if cost <= 0:
			free.append(data)
		elif cost <= budget:
			paid.append(data)
	_select(selected, perspectives[rng.randi_range(0, perspectives.size() - 1)], game)
	for pool: Array in [paid, free]:
		while remaining > 0 and not pool.is_empty():
			var task: Dictionary = pool.pop_at(rng.randi_range(0, pool.size() - 1))
			if task.get("cost", 0) > budget:
				continue
			if task.has("optionCategory"):
				var eligible: Array[Dictionary] = []
				for other: Dictionary in alternatives[task.optionCategory]:
					if other.get("cost", 0) <= budget:
						eligible.append(other)
						pool.erase(other)
				task = eligible[rng.randi_range(0, eligible.size() - 1)]
			_select(selected, task, game)
			remaining -= task.totalWork
			budget -= task.get("cost", 0)
	var filled := {}
	for task: Dictionary in selected.values():
		filled[task.category] = true
	for category: String in Content.NEW_CATEGORIES:
		if category in Content.OPTIONAL_CATEGORIES or category in filled:
			continue
		var choices := free.filter(func(t: Dictionary) -> bool: return t.category == category)
		if not choices.is_empty():
			_select(selected, choices[rng.randi_range(0, choices.size() - 1)], game)
	for id: String in Content.mandatory_tasks():
		selected[id] = Content.TASKS[id]
	var tasks: Array[Dictionary] = []
	for data: Dictionary in selected.values():
		var definition := data.duplicate()
		definition.noIssues = true
		tasks.append(definition)
	Progress.new().start(game, tasks)


static func _select(selected: Dictionary, task: Dictionary, game: Dictionary) -> void:
	if selected.has(task.id):
		return
	selected[task.id] = task
	for id: String in task.get("implementationTasks", []):
		var implementation: Dictionary = Content.TASKS[id].duplicate()
		implementation.get_or_add("category", task.category)
		_select(selected, implementation, game)
	if task.has("extraTasks"):
		for field: String in ["genre", "theme"]:
			for id: String in task.extraTasks.get(field, {}).get(game[field], []):
				var extra: Dictionary = Content.TASKS[id].duplicate()
				extra.get_or_add("category", task.category)
				_select(selected, extra, game)


static func _advertise(c: Dictionary, day: float, rng: RandomNumberGenerator) -> void:
	var game: Dictionary = c.project
	if game.stage < 3 or game.has("campaign"):
		return
	var completed := 0
	var required := 0
	for task: Dictionary in game.tasks:
		if task.stage == 3:
			completed += task.done
			required += task.required
	if completed * 2 < required:
		return
	var money := minf(c.funds * 0.65, game.price * 50000.0)
	var options: Array[String] = []
	for channel: String in Ads.CHANNELS:
		if money > Ads.CHANNELS[channel].cost:
			options.append(channel)
	game.campaign = []
	while not options.is_empty() and money > 0.0:
		var id: String = options.pop_at(rng.randi_range(0, options.size() - 1))
		var ad: Dictionary = Ads.CHANNELS[id]
		if money >= ad.cost:
			money -= ad.cost
			c.funds -= ad.cost
			game.campaign.append(id)
			Popularity.gain(game, ad.base + ad.ratio * c.reputation, c.reputation, day)

static func _record_sales(product: Sales) -> void:
	var game := product.game
	game.on_market = product.active
	game.total_sales = product.total_sales
	game.total_income = product.total_income
	var state := product.snapshot()
	state.erase("game")
	game.sales = state

static func on_week(c: Dictionary, cfg: Dictionary, day: float, rng: RandomNumberGenerator, companies: Dictionary, trends: Dictionary, platforms: RefCounted) -> Dictionary:
	var market_trends := Trends.new()
	market_trends.genres.assign(trends.get("genres", {}))
	market_trends.themes.assign(trends.get("themes", {}))
	for game_on_sale: Dictionary in c.games:
		if not game_on_sale.on_market:
			continue
		var product := Sales.new()
		var state: Dictionary = game_on_sale.sales
		game_on_sale.erase("sales")
		state.game = game_on_sale
		product.restore(state)
		product.game = game_on_sale
		c.funds += product.on_week(day, c.reputation, market_trends.contribution(game_on_sale), platforms, 1.0)
		_record_sales(product)
	if not c.project.is_empty():
		if c.project.finished:
			return release(c, day, platforms)
		_advertise(c, day, rng)
		return {}
	if day < c.get("next_project", 0) or c.staff.is_empty() or platforms == null:
		return {}
	var engine := {"features": [], "feature_count": 0, "speed": 1.0}
	var licensing := Licensing.new()
	licensing.active_platforms = platforms.active.keys()
	licensing._fill(engine, 1988 * 12 + floori(day / 20) + 1, 0.8, rng)
	var game := {
		"name": _name(c, companies, rng), "dev_type": "new_game", "month": floori(day / 20) % 12 + 1, "year": 1988 + floori(day / 240),
		"genre": _pick(Content.GENRES, c.get_or_add("genre_mastery", {}), trends.get("genres", {}), rng),
		"theme": _pick(Content.THEMES, c.get_or_add("theme_mastery", {}), trends.get("themes", {}), rng),
		"audience": Content.AUDIENCES.keys()[rng.randi_range(0, Content.AUDIENCES.size() - 1)],
		"platforms": [], "platform_difficulty": 0.0, "performance": rng.randi_range(50, 85) / 100.0,
		"engine_features": {}, "development_speed": engine.speed,
		"integrity": rng.randi_range(30, 90) / 100.0, "ease_of_use": rng.randi_range(40, 90) / 100.0,
		"rng_state": rng.state, "familiarity": {}
	}
	for id: String in engine.features:
		game.engine_features[id] = true
	_design(c, cfg, game, platforms, rng)
	if not game.platforms.is_empty():
		c.project = game
	return {}

static func on_day(c: Dictionary) -> void:
	if c.project.is_empty() or c.project.finished:
		return
	var game: Dictionary = c.project
	var rng := RandomNumberGenerator.new()
	rng.state = game.rng_state
	var progress := Progress.new()
	Popularity.fade_before_release(game)
	var available := {}
	var unrestricted := true
	var teamwork := 0.0
	var charisma := 0.0
	for member: Dictionary in c.staff:
		available[member.id] = member
		if not MAIN.has(member.role):
			unrestricted = false
		teamwork += member.skills.get("teamwork", 0)
		charisma += member.attributes.get("charisma", 0)
		var initial := 0.8 if game.finished_work == 0 else 0.3
		game.familiarity[member.id] = minf(1.0, game.familiarity.get(member.id, initial) + 0.02)
	var factor := 1.0
	if c.staff.size() > 1:
		teamwork /= c.staff.size()
		factor = lerpf(0.8, 1.0, teamwork / 30.0) if teamwork < 30.0 else lerpf(1.0, 1.2, (teamwork - 30.0) / 70.0)
		factor *= 1.0 + 0.25 * charisma / c.staff.size() / 10.0
	var assigned := {}
	for task: Dictionary in game.tasks:
		if task.complete or task.stage != game.stage:
			continue
		var field: String = task.data.workField
		var best: Dictionary = available.get(task.assignee, {})
		for member: Dictionary in available.values():
			if not unrestricted and MAIN.get(member.role, field) != field:
				continue
			if best.is_empty() or member.skills.get(field, 0) > best.skills.get(field, 0):
				best = member
		if best.is_empty():
			task.assignee = null
			continue
		if task.assignee != best.id:
			task.assignee = best.id
			task.delay = 0.33
		available.erase(best.id)
		assigned[best.id] = task
	var employee := Employee.new()
	var support := {}
	for task: Dictionary in assigned.values():
		if task.data.get("multipleEmployees", false):
			support[task.data.workField] = 0.0
	for colleague: Dictionary in available.values():
		employee.setup(0, colleague)
		for field: String in support:
			support[field] += employee.skill_boost(field) - 1.0
	for field: String in support:
		if support[field] > 7.0:
			support[field] = 7.0 + pow(support[field] - 7.0, 0.6) * 0.8
	for worker: Dictionary in c.staff:
		if not assigned.has(worker.id):
			continue
		var skill: String = assigned[worker.id].data.workField
		employee.setup(0, worker)
		var amount: float = employee.efficiency(skill, "game") * factor * game.familiarity[worker.id] * 1.5 / 0.75
		var input := worker.duplicate()
		input.delta = 1.0
		input.team_skill_boost = (1.5 / 0.75) * support.get(skill, 0.0) / amount
		progress.work(game, input, amount, rng)
	game.rng_state = rng.state

static func release(c: Dictionary, day: float, platforms: RefCounted) -> Dictionary:
	var game: Dictionary = c.project
	game.year = 1988 + floori(day / 240)
	game.rating = Reviews.new().evaluate(game).rating
	game.release_day = day
	game.erase("tasks")
	game.erase("quality_by_tasks")
	Popularity.gain(game, clampf(c.reputation, 5000.0, 50000.0), c.reputation, day)
	game.release_date = day
	var product := Sales.new()
	product.setup(game, platforms, false)
	_record_sales(product)
	c.genre_mastery[game.genre] = minf(1.0, c.genre_mastery.get(game.genre, 1.0) + 0.02)
	c.theme_mastery[game.theme] = minf(1.0, c.theme_mastery.get(game.theme, 1.0) + 0.02)
	c.games.append(game)
	if day > c.games[0].release_day + 1200:
		c.games.pop_front()
	c.project = {}
	c.next_project = day + 10
	return game
