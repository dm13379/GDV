extends RefCounted

const Platforms = preload("res://sim/market/platforms.gd")
const AUDIENCE := {
	"everyone": {"action":1.0, "adventure":1.05, "horror":0.5, "simulation":0.5, "fighting":0.75, "strategy":0.5, "rpg":0.75, "sandbox":1.15, "racing":1.15},
	"teen": {"action":1.05, "adventure":1.15, "horror":1.0, "simulation":1.15, "fighting":1.15, "strategy":1.15, "rpg":1.0, "sandbox":1.05, "racing":1.05},
	"mature": {"action":1.0, "adventure":1.0, "horror":1.15, "simulation":1.0, "fighting":1.05, "strategy":1.0, "rpg":1.15, "sandbox":1.0, "racing":1.0},
}

var game: Dictionary
var active: bool
var total_sales := 0
var total_income := 0
var last_sales := 0
var last_income := 0
var pirated_copies := 0
var by_platform: Dictionary = {}
var history: Array[int] = []
var _cuts: Dictionary = {}
var _price_factor: float
var _last_time := -1.0
var _initial_sales := -1
var _low_weeks := 0
var _returned := false


func setup(project: Dictionary, platforms: Platforms, player: bool = true) -> void:
	game = project
	platforms.register_game(game.platforms, game.genre, game.theme, game.rating, player)
	_enter_market(platforms)


func return_to_market(platforms: Platforms) -> void:
	_returned = true
	_enter_market(platforms)


func _enter_market(platforms: Platforms) -> void:
	active = true
	_allocate_editions()
	_initial_sales = -1
	_last_time = -1.0
	_low_weeks = 0
	for id: String in game.platforms:
		if platforms.active.has(id):
			_cuts[id] = 0.8 * (1.0 - platforms.cut_per_sale(id))
	var relative_price: float = (game.price - 4.99) / 55.0
	var distance: float = game.scale - relative_price * platforms.max_game_scale() - 1.0
	_price_factor = lerpf(1.0, 0.1, relative_price)
	if distance > 0.0:
		_price_factor *= minf(1.0 + distance * 0.25, 3.0)
	elif distance < -0.7:
		_price_factor *= maxf(0.1, 1.0 / (1.0 + pow(-distance - 0.7, 1.5)))


func _allocate_editions() -> void:
	var editions: Array = game.get("editions", [])
	if editions.is_empty():
		return
	var exponent := log(100.0) / log(game.price + 10.0)
	var total := 0.0
	for edition: Dictionary in editions:
		var drop: float = pow(edition.price - game.price, exponent) - edition.value * 0.07 * edition.desire
		edition.divider = maxf(drop, 1.0) if drop >= 0.0 else -0.5 / drop
		total += edition.divider
		if not edition.has("free_buffer"):
			edition.free_buffer = 10000 if edition.produce_cost > 0 else 0
	for edition: Dictionary in editions:
		edition.fraction = (1.0 - edition.divider / total) / (editions.size() - 1) if editions.size() > 1 else 1.0
	var regular: Dictionary = editions[0]
	# All ten collectible items contribute their value less production cost to the maximum.
	game.edition_boost = 1.0 + minf(0.4, sqrt(regular.value / 116.5 * regular.desire))


func _sale_price(units: int) -> float:
	var editions: Array = game.get("editions", [])
	if editions.is_empty():
		return game.price
	var price := 0.0
	for edition: Dictionary in editions:
		var copies := ceili(units * edition.fraction)
		var prepaid := mini(copies, edition.free_buffer)
		edition.free_buffer -= prepaid
		edition.sales = edition.get("sales", 0) + copies
		price += edition.price
		if copies > prepaid:
			price -= edition.produce_cost * (copies - prepaid) / float(copies)
	# The original uses the mean of edition prices, independent of the sales split.
	return price / editions.size()


func _piracy(reputation: float, opinion: float, rating: float) -> float:
	var excess := reputation - 5000.0
	var rate := lerpf(0.01, 0.04, clampf(excess / 5000.0, 0.0, 1.0))
	rate += pow(maxf(0.0, 9.0 - rating) * 2.0, 1.5) / 200.0
	if excess > 0.0:
		var deficit := minf(200.0, minf(800.0, 150.0 + excess / 200.0) - opinion)
		if deficit > 0.0:
			rate *= 1.0 + (150.0 - pow(201.0 - deficit, log(150.0) / log(200.0))) / 100.0
	return minf(0.9, rate)


func _popularity_factor(rating: float) -> float:
	if rating < 3.0:
		return lerpf(0.01, 0.1, rating / 3.0)
	if rating < 6.0:
		return lerpf(0.1, 0.4, (rating - 3.0) / 3.0)
	return lerpf(0.4, 1.0, (rating - 6.0) / 4.0)


func on_week(time: float, reputation: float, trend: float, platforms: Platforms, mmo_mult: float, opinion: float = 0.0) -> int:
	if not active:
		return 0
	var age: float = game.get("time_sale_affector", 0.0)
	if _last_time >= 0.0:
		age += (time - _last_time) * 0.25
	game.time_sale_affector = age
	_last_time = time
	var count: int = game.platforms.size()
	var popularity: float = game.popularity / (1.0 + age / 21.0) / count
	var moment: float = game.get("moment_popularity", 0.0)
	var hype := moment / (1.0 + (count - 1) * 0.5)
	var real_rating: float = game.get("real_rating", game.rating)
	var average: float = (real_rating + game.rating) * 0.5
	var score := clampf(pow(average, log(9.5) / log(10.0)) * 0.5, 1.0, minf(5.0, 1.0 + popularity / 7500.0))
	var decay := 1.0 + pow(maxf(0.0, age - 10.0), 1.15) * 0.15
	var repeat_penalty: float = game.get("repetitiveness", 1.0)
	var audience := 1.0
	if game.has("audience_match"):
		audience = game.audience_match
	elif game.audience:
		audience = AUDIENCE[game.audience][game.genre]
	var multiplier := maxf(0.1, score / decay) / (1.0 + age / 7.0) * trend * audience * _price_factor * 0.13 * mmo_mult / repeat_penalty
	multiplier *= game.get("prequel_factor", 1.0) * game.get("expansion_factor", 1.0) * game.get("feature_factor", 1.0) / game.get("expansion_divider", 1.0)
	multiplier *= game.get("sale_multiplier", 1.0)
	var demand := 12000.0 + float(game.get("genre_match", 1.0)) * hype * 0.5 / repeat_penalty
	demand += (0.5 * reputation + hype + popularity + minf(hype * 0.2 + popularity * 0.8, reputation) * 0.33) * _popularity_factor(average if game.rating > 0 else real_rating) * game.get("edition_boost", 1.0)
	var delay: float = game.get("time_until_piracy", 0.0)
	var piracy := _piracy(reputation, opinion, real_rating)
	last_sales = 0
	last_income = 0
	for id: String in game.platforms:
		if not platforms.active.has(id):
			continue
		var users: int = platforms.active[id].users
		if game.has("base_game_sales"):
			users = mini(users, game.base_game_sales.get(id, 0))
		var sold: int = by_platform.get(id, 0)
		var remaining := users - sold
		if remaining <= 0:
			continue
		var potential := demand * multiplier * platforms.saturation(id, game.genre, game.theme) * platforms.purchase_ratio(id) * platforms.genre_match(id, game.genre) / float(game.get("issue_factor", 1.0))
		var copies := maxf(0.0, minf(roundf(potential), minf(remaining, users * 0.3)))
		# project.lua:5973 checks the method object self.canPirate, which is always truthy.
		if delay <= 0.0 and platforms.can_pirate(id):
			var stolen := floori(copies * piracy)
			pirated_copies += stolen
			copies -= stolen
		if not game.has("base_game_sales"):
			copies *= 1.0 - sold * (1.0 - average / 20.0) / remaining
		var units := roundi(copies)
		if units <= 0:
			continue
		var revenue := roundi(units * _cuts[id] * _sale_price(units))
		last_sales += units
		last_income += revenue
		by_platform[id] = sold + units
		platforms.record_sales(id, units, revenue)
	if delay > 0.0:
		game.time_until_piracy = delay - 1.0
	game.moment_popularity = floori(moment / (1.0 + age / 14.0) * average / 10.0)
	total_sales += last_sales
	total_income += last_income
	history.append(last_sales)
	if _initial_sales < 0:
		_initial_sales = last_sales
	var cutoff := 0.125 if _returned else 0.025
	_low_weeks = _low_weeks + 1 if last_sales <= 5 or last_sales <= _initial_sales * cutoff else 0
	if _low_weeks >= 10 and not game.get("advertising", false) and not game.get("is_mmo", false):
		game.moment_popularity = 0
		active = false
		_cuts.clear()
	return last_income


func snapshot() -> Dictionary:
	return {
		"game": game.duplicate(true), "active": active, "total_sales": total_sales,
		"total_income": total_income, "last_sales": last_sales, "last_income": last_income,
		"pirated_copies": pirated_copies, "by_platform": by_platform.duplicate(),
		"history": history.duplicate(), "cuts": _cuts.duplicate(), "price_factor": _price_factor,
		"last_time": _last_time, "initial_sales": _initial_sales, "low_weeks": _low_weeks,
		"returned": _returned,
	}


func restore(data: Dictionary) -> void:
	game = data.game.duplicate(true)
	active = data.active
	total_sales = data.total_sales
	total_income = data.total_income
	last_sales = data.last_sales
	last_income = data.last_income
	pirated_copies = data.pirated_copies
	by_platform = data.by_platform.duplicate()
	history.assign(data.history)
	_cuts = data.cuts.duplicate()
	_price_factor = data.price_factor
	_last_time = data.last_time
	_initial_sales = data.initial_sales
	_low_weeks = data.low_weeks
	_returned = data.returned
