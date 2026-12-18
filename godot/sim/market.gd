extends RefCounted

signal popup_requested(title: String)
signal income(amount: int, category: String)
signal sale(project_id: String, money: float, copies: int)
signal reviewed(game: Dictionary, rating: float)
signal promotion(event: Dictionary)

const Platforms = preload("res://sim/market/platforms.gd")
const Ads = preload("res://sim/market/ads.gd")
const Rivals = preload("res://sim/market/rivals.gd")
const MMO = preload("res://sim/market/mmo.gd")
const Trends = preload("res://sim/market/trends.gd")
const Sales = preload("res://sim/market/sales.gd")
const Reviews = preload("res://sim/development/reviews.gd")
const Popularity = preload("res://sim/market/ads/popularity.gd")

var platforms: Platforms
var ads: Ads
var rivals: Rivals
var mmo: MMO
var trends: Trends
var products: Dictionary[int, Sales] = {}
var drafts: Dictionary[int, Dictionary] = {}
var reputation := 0.0
var opinion := 500.0
var sale_multiplier := 1.0
var _year: int
var _month: int
var _time: float


func _initialize() -> void:
	products.clear()
	drafts.clear()
	platforms = Platforms.new()
	ads = Ads.new()
	rivals = Rivals.new()
	rivals.event.connect(_rival_notice)
	rivals.platforms = platforms
	rivals.press = ads.press
	mmo = MMO.new()
	trends = Trends.new()
	platforms.popup_requested.connect(popup_requested.emit)
	trends.popup_requested.connect(popup_requested.emit)
	platforms.reputation_change.connect(_change_reputation)
	mmo.opinion_changed.connect(_change_opinion)
	mmo.shutdown_penalty.connect(_shutdown_penalty)


func reset(year: int, month: int, rng: RandomNumberGenerator, advertising: bool = true,
		map_id: int = 1, config: Dictionary = {}) -> void:
	_initialize()
	_year = year
	_month = month
	_time = (year - 1988) * 240 + (month - 1) * 20
	reputation = config.get("reputation", 0.0)
	opinion = 500.0
	sale_multiplier = config.get("sale_multiplier", 1.0)
	trends.locked = not config.get("trends", true)
	platforms.reset(year, month, rng, advertising, config.get("users", -1), config.get("randomize_platforms", false))
	rivals.new_game(map_id, rng, config)
	mmo.set_day(_time)


func _rival_notice(kind: String, _company_id: String, _payload: Dictionary) -> void:
	if kind == "rival_bribe_revealed":
		popup_requested.emit("Bribe revealed")


func _change_reputation(amount: float) -> void:
	reputation = maxf(0.0, reputation + amount)


func _change_opinion(amount: float) -> void:
	opinion = clampf(opinion + amount, 1.0, 1000.0)


func _shutdown_penalty(_id: String, loss: float) -> void:
	_change_reputation(-minf(reputation * 0.9, loss))


func release(game: Dictionary) -> void:
	var product := Sales.new()
	drafts.erase(game.id)
	products[game.id] = product
	game.sale_multiplier = sale_multiplier
	game.is_mmo = game.dev_type == "new_mmo"
	product.setup(game, platforms)
	if game.is_mmo:
		var max_scale := 0.0
		for id: String in game.platforms:
			max_scale = maxf(max_scale, platforms.max_scale(id))
		mmo.launch(str(game.id), game.rating, game.complexity, game.attractiveness,
			game.content, game.fee, game.scale, max_scale)
		mmo.set_project(str(game.id), game.name, game.genre, game.features.keys())


func _projects() -> Dictionary[int, Dictionary]:
	var projects := drafts.duplicate()
	for id: int in products:
		if products[id].active:
			projects[id] = products[id].game
	return projects


func _promotions(events: Array[Dictionary]) -> void:
	for event: Dictionary in events:
		_change_reputation(event.get("reputation_gain", 0.0))
		_change_opinion(event.get("opinion_gain", 0.0))
		promotion.emit(event)


func on_day(year: int, month: int, day: int, rng: RandomNumberGenerator, time: float) -> void:
	_year = year
	_month = month
	_time = time
	var cash := roundi(platforms.on_day(year, month, day, rng, time, reputation))
	if cash != 0:
		income.emit(cash, "misc")
	rivals.on_day(time)
	mmo.set_day(time)
	_promotions(ads.advance_day(time, _projects(), platforms.platform_users, reputation, rng, platforms.total_users))
	var published := 0
	var ids := products.keys()
	ids.reverse()
	for id: int in ids:
		var game := products[id].game
		if time - game.release_date >= 14.0 or published >= 10:
			break
		var report := Reviews.publish(game, rng, platforms.max_game_scale(), reputation)
		if not report.is_empty():
			Popularity.gain(game, report.popularity, reputation, time)
			_change_reputation(report.reputation_delta)
			_change_opinion(report.opinion_delta)
			var sum := 0.0
			for review: Dictionary in game.reviews:
				sum += review.rating
			game.rating = sum / game.reviews.size()
			reviewed.emit(game, game.reviews.back().rating)
			published += 1


func _withdraw(id: int) -> void:
	products[id].active = false
	ads.lets_play.off_market(id)
	ads.cancel(id)
	ads.shilling.cancel(id)
	ads.screenshots.erase(id)


func on_week(rng: RandomNumberGenerator, player_staff: Array = []) -> void:
	_promotions(ads.press.advance_week(_time, _projects(), _year, _month, reputation, rng))
	var loss_factor := 1.0 + reputation * 0.0004
	for id: int in products:
		var product := products[id]
		if not product.active:
			continue
		var game := product.game
		var key := str(id)
		if game.is_mmo and not mmo.games.has(key):
			_withdraw(id)
			continue
		var multiplier := mmo.sale_multiplier(key) if game.is_mmo else 1.0
		var money := product.on_week(_time, reputation, trends.contribution(game), platforms, multiplier, opinion)
		if game.is_mmo:
			mmo.purchase(key, product.last_sales)
		if money != 0:
			income.emit(money, "game_projects")
		sale.emit(key, money, product.last_sales)
		if _time < game.release_date + 40 and game.rating - game.real_rating > 1.25 and product.last_sales > 0:
			_change_reputation(-product.last_sales * 0.1 * loss_factor)
			_change_opinion(maxf(-100.0, -product.last_sales * 0.0001))
			if not game.get("review_suspicion", false):
				game.review_suspicion = true
				popup_requested.emit("Players Suspicious of Reviews")
		if not product.active:
			_withdraw(id)
	mmo.on_week(rng)
	rivals.on_week(_time, reputation, rng, {"themes": trends.themes, "genres": trends.genres}, player_staff)
	reputation = rivals.player.reputation


func on_month(rng: RandomNumberGenerator) -> void:
	var games: Array[Dictionary] = []
	# 原版按平台各计一次，getMonths(当前时间, 发行时间) 对已发行游戏非正。
	for platform: Dictionary in platforms.active.values():
		games.append_array(platform.get("trend_catalog", []))
	for game: Dictionary in platforms.games:
		for id: String in game.ids:
			if platforms.active.has(id):
				games.append(game)
	trends.on_month(games, rivals.companies.size(), rng)
	rivals.on_month(_time, rng)
	var ledger := mmo.on_month()
	for category: String in ledger:
		var amount := roundi(ledger[category])
		if amount != 0:
			income.emit(amount, category)


func snapshot() -> Dictionary:
	var saved := {}
	for id: int in products:
		saved[id] = products[id].snapshot()
	return {
		"year": _year, "month": _month, "time": _time, "reputation": reputation,
		"opinion": opinion, "sale_multiplier": sale_multiplier, "products": saved,
		"platforms": platforms.snapshot(), "ads": ads.snapshot(), "rivals": rivals.snapshot(),
		"mmo": mmo.snapshot(), "trends": trends.snapshot(),
	}


func restore(data: Dictionary) -> void:
	_initialize()
	_year = data.year
	_month = data.month
	_time = data.time
	reputation = data.reputation
	opinion = data.opinion
	sale_multiplier = data.sale_multiplier
	platforms.restore(data.platforms)
	ads.restore(data.ads)
	rivals.restore(data.rivals)
	mmo.restore(data.mmo)
	trends.restore(data.trends)
	for id: int in data.products:
		var product := Sales.new()
		product.restore(data.products[id])
		products[id] = product
	for product: Sales in products.values():
		var game := product.game
		if game.has("base_game_sales"):
			game.base_game_sales = products[game.sequel_to].by_platform
