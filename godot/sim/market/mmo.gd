extends RefCounted

signal incident(id: String, kind: String)
signal shutdown_penalty(id: String, loss_before_reputation_cap: float)
signal opinion_changed(amount: float)

const CAPACITIES := {
	199609: 200000, 199706: 220000, 199807: 250000, 199905: 300000,
	200106: 370000, 200502: 430000, 200904: 500000, 201210: 600000, 201603: 750000
}
const MONTHLY_RENT := 20000
const LIFETIME := 2400.0

class Subscription:
	var rating: float
	var complexity: float
	var attractiveness: float
	var content: float
	var peak: float
	var expansion: float
	var fee: float
	var accepted: float
	var previous_fee: float
	var evaluation_day := -1.0
	var highest_fee: float
	var happiness := 1.0
	var target := 1.0
	var decay := 0.0
	var price_penalty := 0.0
	var purchases: int
	var subscribers: float
	var peak_subscribers: float
	var life := LIFETIME
	var announced := false
	var extra_load: float
	var attack_weeks: int
	var attack_cooldown: int
	var corruption_count: int
	var corruption_until := -1.0
	var rush: float
	var rush_peak: float
	var rush_weeks: int
	var revenue: float
	var expenses: float
	var history: Array[float] = []

	func load_units() -> float:
		return subscribers * complexity + extra_load

	func renewal_delta() -> float:
		if announced:
			return 3.0
		var appeal := rating * attractiveness / 10.0
		if fee < 14.99:
			appeal *= 1.0 + (14.99 - fee) / 5.0 * 0.1
		else:
			appeal /= 1.0 + pow((fee - 14.99) / 16.0, 2)
		return 0.66 - content / peak * appeal * happiness

	func renew() -> void:
		var delta := renewal_delta()
		if delta > 0 and subscribers > 0:
			var loss := subscribers * ((delta + minf(16, delta * delta)) * 0.05)
			if not announced:
				loss *= subscribers / purchases
			subscribers -= minf(subscribers, floorf(loss))
		elif delta < 0:
			var rate := minf(0.07, -delta / (1.0 - 0.66) * 0.07 * attractiveness)
			rate *= clampf(life / LIFETIME / 0.5, 0.01, 1.0)
			subscribers += minf(purchases - subscribers, purchases * rate)
		history.append(subscribers)

var games: Dictionary[String, Subscription] = {}
var day: float
var servers: int
var support: int
var owned_capacity: int
var unit_capacity: int
var warned := false
var _pending_servers: int
var _pending_support: int
var _penalties: Dictionary = {}

func set_day(value: float) -> void:
	day = value
	var date := (1988 + floori(day / 240.0)) * 100 + floori(day / 20.0) % 12 + 1
	unit_capacity = 0
	for start: int in CAPACITIES:
		if date >= start:
			unit_capacity = CAPACITIES[start]
	for id: String in _penalties.keys():
		var penalty: Dictionary = _penalties[id]
		if day >= penalty.due:
			_penalties.erase(id)
			shutdown_penalty.emit(id, penalty.loss)
	for id: String in games:
		var game := games[id]
		if game.evaluation_day >= 0 and day >= game.evaluation_day:
			var delta := game.fee - game.previous_fee
			game.happiness = clampf(game.happiness - delta * (0.01 if delta < 0 else 0.02), 0.1, 1.0)
			game.evaluation_day = -1.0

func capacity() -> int:
	return owned_capacity + servers * unit_capacity

func rental(is_support: bool, change: int, funds: float) -> float:
	var count := support if is_support else servers
	if change > 0 and funds < MONTHLY_RENT * change:
		return 0
	if change > 0 and not is_support and not warned:
		warned = true
		return 0
	change = maxi(-count, change)
	var pending := _pending_support if is_support else _pending_servers
	var refund := maxi(0, mini(pending, -change))
	if is_support:
		support += change
		_pending_support += change
	else:
		servers += change
		_pending_servers += change
	_update_targets()
	return MONTHLY_RENT * (refund if change <= 0 else -change)

func monthly_rent() -> int:
	if not games.is_empty():
		return 0
	var units := 0
	if servers > 0:
		units += maxi(0, servers - _pending_servers)
		_pending_servers = 0
	if support > 0:
		units += maxi(0, support - _pending_support)
		_pending_support = 0
	return MONTHLY_RENT * units

static func scaled_content(content: float, scale: float) -> float:
	return content * ((1.0 + pow(scale - 1.0, log(3.0) / log(19.0))) * 0.45)

func launch(id: String, rating: float, complexity: float, attractiveness: float,
		content: float, fee: float, scale := 1.0, max_platform_scale := 1.0) -> void:
	var game := Subscription.new()
	game.rating = rating
	game.complexity = complexity
	game.attractiveness = attractiveness
	game.content = scaled_content(content, scale)
	game.peak = game.content
	game.fee = fee
	game.accepted = fee
	game.highest_fee = maxf(4.99, minf(complexity + 5.49, scale / (max_platform_scale * 0.75) * 14.99))
	games[id] = game
	_update_targets()

func expand(id: String, content: float, scale: float) -> bool:
	var game := games[id]
	var increase := scaled_content(content, scale)
	game.content = maxf(0, game.content) + increase
	game.peak = maxf(game.peak, game.content)
	var cooldown := game.expansion >= game.peak * 0.5
	game.expansion += increase
	return cooldown

func set_fee(id: String, fee: float) -> void:
	var game := games[id]
	if game.fee != fee and game.evaluation_day < 0:
		game.previous_fee = game.fee
		game.evaluation_day = floorf(day + 5)
	game.fee = fee
	_update_targets()

func sale_multiplier(id: String) -> float:
	var game := games[id]
	var excess := game.fee - game.highest_fee
	var price := maxf(0.1, 1.0 / sqrt(excess)) if excess > 0 else 1.0
	var age := game.life / LIFETIME
	var longevity := 1.0 - (1.0 - game.happiness) * 0.7
	if age <= 0.4:
		longevity *= (1.0 - age / 0.4) * 0.1
	return price * longevity * 0.5 * minf(1, game.attractiveness)

func purchase(id: String, quantity: int) -> void:
	var game := games[id]
	game.purchases += quantity
	game.subscribers += quantity
	game.peak_subscribers = maxf(game.peak_subscribers, game.subscribers)
	_update_targets()

func announce_shutdown(id: String) -> void:
	games[id].announced = true

func shutdown(id: String) -> void:
	var game := games[id]
	var cutoff := 10000 if game.announced else 2000
	var rate := 1.0 / 12 if game.announced else 1.0 / 6
	var early := game.life / LIFETIME >= 0.9
	var loss := game.subscribers * rate * 2 + 3000 if early else (game.subscribers - cutoff) * rate
	if loss > 0:
		_penalties[id] = {"loss": loss, "due": floorf(day + 5)}
	games.erase(id)
	_update_targets()

func _update_targets() -> int:
	var used := 0.0
	var demand := 0.0
	for game: Subscription in games.values():
		used += game.load_units()
		demand += game.subscribers + game.rush
	var shortage := demand - support * 25000
	for game: Subscription in games.values():
		game.price_penalty = 0
		if capacity() == 0:
			game.target = 0.1
			game.decay = 0.1
			continue
		game.decay = 0
		var difference := game.fee - (14.99 + maxf(0, game.rating - 7.5) * 1.2)
		if difference <= 2.5 or game.fee <= game.accepted:
			game.accepted = game.fee
		else:
			game.price_penalty = pow(difference / 12.0, 2)
			game.decay += pow(difference / 45.0, 2)
		var excess := maxf(0, used / capacity() - 1.1)
		game.target = (1.0 - game.price_penalty) * (1.0 - pow(excess * 2.0, 2))
		game.decay += excess * 0.1
		if support == 0:
			game.target -= 1
			game.decay += 0.1
		elif shortage > 0:
			var factor := 1.0 + shortage / game.subscribers if game.subscribers > 0 else INF
			game.decay += minf(15, pow(factor, log(10.0) / log(1.7))) / 100
			game.target -= (2 + pow(factor, log(30.0) / log(1.4))) / 100
		game.target = maxf(0.1, game.target)
		if game.decay == 0:
			game.decay = 0.02
	return int(used > capacity()) + int(shortage > 0)

func on_week(rng: RandomNumberGenerator) -> void:
	var overload := _update_targets()
	for id: String in games:
		var game := games[id]
		if game.happiness < game.target:
			game.happiness = minf(game.target, game.happiness + 0.02)
			opinion_changed.emit(0.1)
		elif game.happiness > game.target:
			game.happiness = maxf(game.target, game.happiness - game.decay)
			opinion_changed.emit(-overload)
		if game.attack_weeks > 0:
			game.attack_weeks -= 1
			if game.attack_weeks == 0:
				game.extra_load = 0
				incident.emit(id, "ddos_end")
		if game.attack_weeks == 0 and game.subscribers >= 200000:
			if game.attack_cooldown > 0:
				game.attack_cooldown -= 1
			elif rng.randf_range(1, 200) <= 2 + maxf(0, game.rating - 5) * 0.75:
				game.attack_weeks = rng.randi_range(12, 16)
				game.attack_cooldown = game.attack_weeks + 36
				game.extra_load = game.subscribers * snappedf(rng.randf_range(6, 9), 0.1)
				incident.emit(id, "ddos")
		if game.rush > 0:
			game.rush = maxf(0, floorf(game.rush - game.rush_peak * 0.01 * game.rush_weeks))
			game.rush_weeks += 1
			if game.rush == 0:
				incident.emit(id, "support_rush_end")
		if game.subscribers >= 300000 and game.rush == 0 and day > game.corruption_until:
			var chance := minf(2, 0.5 + 0.125 * game.complexity) / (1 + game.corruption_count * 4)
			if rng.randf() * 100 <= chance:
				var loss := rng.randf_range(0.15, 0.25)
				game.rush = floorf(1.5 + (loss - 0.15) / 0.1 * game.subscribers)
				game.rush_peak = game.rush
				game.rush_weeks = 0
				game.subscribers -= roundf(game.subscribers * loss)
				game.happiness = maxf(0.1, game.happiness - snappedf(1.25 * loss, 0.01))
				game.corruption_until = day + 120
				game.corruption_count += 1
				incident.emit(id, "database_corruption")

func on_month() -> Dictionary:
	var fees := 0.0
	var costs := 0.0
	for game: Subscription in games.values():
		# 服务器按续订前负载收费，月费按续订后人数结算。
		var cost := 20000 + game.load_units() * 0.9
		game.renew()
		var earned := game.fee * 0.8 * game.subscribers
		game.expenses += cost
		game.revenue += earned
		costs += cost
		fees += earned
		game.content -= 20
		game.expansion = maxf(0, game.expansion - 20)
		var speed := 4 if game.announced else 1
		game.life = maxf(0, game.life - 20 * maxf(1, 1 / game.attractiveness) * speed * (1 + game.price_penalty))
	_update_targets()
	return {"server_expenses": -costs, "game_projects": fees}

func snapshot() -> Dictionary:
	var projects := {}
	for id: String in games:
		var state := {}
		for field: Dictionary in games[id].get_property_list():
			if field.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				state[field.name] = games[id].get(field.name)
		projects[id] = state
	return {
		"games": projects, "day": day, "servers": servers, "support": support,
		"owned_capacity": owned_capacity, "warned": warned, "pending_servers": _pending_servers,
		"pending_support": _pending_support, "penalties": _penalties
	}.duplicate(true)

func restore(data: Dictionary) -> void:
	games.clear()
	for id: String in data.games:
		var game := Subscription.new()
		var state: Dictionary = data.games[id].duplicate(true)
		for key: StringName in state:
			game.set(key, state[key])
		games[id] = game
	servers = data.servers
	support = data.support
	owned_capacity = data.owned_capacity
	warned = data.warned
	_pending_servers = data.pending_servers
	_pending_support = data.pending_support
	_penalties = data.penalties.duplicate(true)
	set_day(data.day)
