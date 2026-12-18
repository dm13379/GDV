extends RefCounted

const PARTS := preload("res://sim/market/platforms/player/parts.gd").DATA
const TYPES := ["CPU", "GPU", "MEMORY", "STORAGE", "CONTROLLER"]
const SPECIALISTS := {"":0, "specialist_1":110000, "specialist_2":100000, "specialist_3":130000}

signal incident(id: String)
signal reputation_change(amount: float)

var state: Dictionary = {}

func configure(id: String, title: String, parts: Array, year: int, months: int, price: int, license: int, specialist: String = "", month: int = 1) -> bool:
	if not state.is_empty() or parts.size() != TYPES.size() or not SPECIALISTS.has(specialist):
		return false
	if months < 6 or months > 36 or price < 0 or price > 1000 or license < 0 or license > 130000:
		return false
	var work := 0
	var cost := 0
	var dev_cost := 100000 + int(SPECIALISTS[specialist])
	var scale := 0.0
	var difficulty := 0.0
	var appeal := 0.0
	for i: int in parts.size():
		if not PARTS.has(parts[i]):
			return false
		var part: Dictionary = PARTS[parts[i]]
		if part.type != TYPES[i]:
			return false
		work += int(part.devTime)
		cost += int(part.price)
		dev_cost += roundi(part.price * part.devCostMult * 400)
		appeal += float(part.attractiveness)
		difficulty += float(part.devDifficulty)
		var level: float = part.gameScale
		for row: Array in part.progression:
			if row[0] * 12 + row[1] <= year * 12 + month:
				level = row[2]
		scale += level
	state = {
		"id":id, "title":title, "parts":parts.duplicate(), "genre":PARTS[parts[4]].genre,
		"specialist":specialist, "required":months * 20, "minimum":work, "progress":0, "elapsed":0,
		"stage":1, "price":price, "license":license, "cost":cost, "dev_cost":dev_cost,
		"scale":snappedf(scale, 0.1), "difficulty":difficulty, "attractiveness":appeal, "base":appeal,
		"released":false, "discontinued":false, "cut":0.3, "sales":0, "lost":0, "week_sales":0,
		"support":1, "production":1, "prepaid":{"support":1,"production":1}, "repairs":0,
		"happiness":1.0, "life":96.0, "impression":1.0, "interest":0.0, "ad_weeks":0,
		"boost":0.0, "decay":0.0, "net":0.0, "stop_day":-1, "multiplier":1.0,
		"outage":0.0, "shortage":0, "memory_cost":0, "crack":false, "cracks":0,
		"buyout":false, "buyouts":0, "cooldown":{}, "developers":0, "projects":[], "games":[],
		"search_day":-1, "review_day":-1, "penalty_day":-1, "buffered":[]
	}
	return true

func snapshot() -> Dictionary:
	return state.duplicate(true)

func restore(data: Dictionary) -> void:
	state = data.duplicate(true)

func release(launch_games: int = 0) -> bool:
	if state.stage != 3 or state.released or state.discontinued:
		return false
	var penalty := maxf(0.0, state.price * 100.0 - state.interest) / 50000.0
	if launch_games + state.games.size() < state.attractiveness / 12.0:
		penalty += 0.7
	state.impression = maxf(0.1, 1.0 - penalty)
	state.launch_price = state.price
	state.last_price = state.price
	state.released = true
	return true

func search_developers(day: int) -> bool:
	if state.search_day >= 0 or state.released or state.discontinued:
		return false
	state.search_day = day + 5
	return true

func change_price(price: int, day: int) -> bool:
	if price < 0 or price > 1000 or state.discontinued:
		return false
	state.price = price
	if state.released and state.review_day < 0:
		state.review_day = day + 5
	return true

func _evaluate() -> void:
	var old: int = state.last_price
	var launch: int = state.launch_price
	var price: int = state.price
	var change := 0.0
	if old < launch and old < price:
		change -= (mini(price, launch) - old) / 3000.0
	if price > old and price > launch:
		change -= (price - old) / 1000.0
	elif price < old:
		change += (old - price) / 3000.0
	state.impression = maxf(0.1, state.impression + change)
	state.last_price = price
	state.review_day = -1
	incident.emit("platform_cost_evaluation")

func advertise(weeks: int, funds: float) -> int:
	var cost := weeks * 500000
	if weeks < 2 or weeks > 24 or cost > funds or state.discontinued:
		return 0
	state.ad_weeks += weeks
	state.net -= cost
	return -cost

func change_capacity(kind: String, amount: int, funds: float) -> int:
	if not state.prepaid.has(kind) or state.discontinued or amount * 20000 > funds:
		return 0
	amount = maxi(amount, (0 if state.released else 1) - state[kind])
	var fee := maxi(amount, -maxi(0, state.prepaid[kind])) * 20000
	state[kind] += amount
	state.prepaid[kind] += amount
	return -fee

func announce_shutdown(day: int) -> void:
	if state.stop_day < 0 and state.released:
		state.stop_day = day

func discontinue(day: int) -> int:
	state.discontinued = true
	state.projects.clear()
	var remaining := 80 if state.stop_day < 0 else maxi(0, state.stop_day + 80 - day)
	state.penalty_day = day + 5
	state.penalty = 0.4 * remaining / 80.0
	if state.life >= 48:
		state.penalty = maxf(0.1, state.penalty * 2.0)
	return remaining

func advance_day(day: int, users: int, reputation: float, rng: RandomNumberGenerator, max_scale: float = 0.0) -> float:
	if state.discontinued:
		if state.penalty_day == day:
			state.penalty_day = -1
			reputation_change.emit(-minf(reputation * 0.95, state.penalty * state.sales))
		return 0.0
	if day == state.review_day:
		_evaluate()
	if day == state.search_day:
		var count := _base_developers()
		state.developers += count
		for i: int in count:
			_start_project(1, rng)
		incident.emit("platform_dev_search")
	var delta := 0.0
	if state.stage < 3:
		state.progress += 1
		state.elapsed += 1
		if state.elapsed % 20 == 0:
			delta -= float(state.dev_cost)
		if state.progress >= state.required * 0.2:
			state.stage = 2
		if state.progress >= state.required:
			state.stage = 3
			match state.specialist:
				"specialist_1":
					state.scale = snappedf(state.scale * 1.25, 0.1)
					state.attractiveness *= 1.1
				"specialist_2":
					state.difficulty *= 0.65
				"specialist_3":
					state.cost *= 0.85
	if day % 5 == 0:
		_progress_games(reputation, rng, max_scale)
		_promote(reputation, rng)
		_events(day, rng)
		if state.released:
			delta += _sell(users, reputation, rng)
			delta += _games()
	if day % 20 == 0 and state.released:
		delta += _month(rng)
	state.net += delta
	return delta

func _interest(gain: float, reputation: float) -> void:
	var limit := reputation + 25000.0
	var excess: float = state.interest + gain - limit
	if excess > 0.0:
		state.interest = maxf(limit, state.interest)
		gain /= 1.0 + pow(excess, log(10.0) / log(20000.0))
	state.interest += gain

func _promote(reputation: float, rng: RandomNumberGenerator) -> void:
	if state.ad_weeks > 0:
		var gain := rng.randi_range(7000, 10500)
		_interest(snappedf(gain, 10.0), reputation)
		state.boost = minf(600.0, state.boost + remap(gain, 7000.0, 10500.0, 50.0, 80.0))
		state.decay = 0.0
		state.ad_weeks -= 1
	elif state.boost > 0.0:
		state.boost = maxf(0.0, state.boost - state.decay)
		state.decay += 2.0

func _base_developers() -> int:
	var price_loss := pow(maxf(0.0, state.price - state.attractiveness * 2.0) / 8.0, 1.6)
	return maxi(0, ceili(state.attractiveness / 10.0 + maxf(0.0, 0.7 - state.difficulty) / 8.0) - floori(price_loss / 20.0))

func _month(rng: RandomNumberGenerator) -> float:
	state.life -= pow(1.0 + minf(1.0, state.impression - 1.0 + state.boost / 400.0) * 2.0, 2.0)
	var balance := 0.0
	for kind: String in state.prepaid:
		if state[kind] > 0:
			balance -= (state[kind] - state.prepaid[kind]) * 20000.0
			state.prepaid[kind] = 0
	var price_loss := pow(maxf(0.0, state.price - state.attractiveness * 2.0) / 8.0, 1.6)
	var appeal := maxf(0.0, 50.0 - state.difficulty * 50.0 + state.attractiveness * 1.5 - pow(state.license, log(200.0) / log(80000.0)) - price_loss)
	var limit := _base_developers() + 5 + ceili(appeal / 15.0)
	if state.buyout:
		limit = floori(limit * 0.5)
	if state.stop_day >= 0:
		limit = ceili(limit * 0.5)
	var remaining: int = limit - state.developers
	if remaining > 0 and rng.randi_range(1, 100) <= 15 + remaining * remaining:
		var count := maxi(1, roundi((remaining + 5) / 6.0))
		state.developers += count
		balance += roundf(count * state.license * 0.75)
		for i: int in count:
			_start_project(1, rng)
	if state.happiness > 0.85:
		reputation_change.emit(500.0 * (0.5 + (state.happiness - 0.85) / 0.3) * rng.randf_range(0.85, 1.05))
	elif state.happiness < 0.5:
		reputation_change.emit((state.happiness - 0.5) * 1000.0)
	return balance

func _sell(users: int, reputation: float, rng: RandomNumberGenerator) -> float:
	var best: float = state.base * 2.0
	var premium: float = state.price - best
	var demand: float = (state.attractiveness + state.boost) * 2.0 + state.interest * 0.5 * (1.0 - state.outage)
	demand *= state.impression * state.happiness
	if premium > 0.0:
		premium *= maxf(1.0, (state.price - 20.0) / best)
		demand /= 1.0 + pow(premium / 50.0, 1.5)
	else:
		demand *= 4.0
	if state.sales > 0.1 * users and reputation > 0.0:
		var extended := pow(reputation, log(10000.0) / log(100000.0 + state.price * 500.0)) * users / 20000.0
		demand /= pow(state.sales - 0.1 * users, log(10.0) / log(extended))
	var orders := floori(demand)
	var sold := mini(orders, state.production * 5000)
	state.sales += sold
	state.week_sales = sold
	state.lost = orders - sold
	var cost: float = state.cost + state.memory_cost
	var revenue: float = sold * (state.price * 0.75 * state.multiplier - cost)
	var requested := ceili((floori(state.sales * 0.2) - state.repairs) * rng.randf_range(0.3, 0.35))
	var fixed := mini(requested, state.support * 10000)
	if fixed > 0:
		revenue -= fixed * cost * rng.randf_range(0.4, 0.85)
		state.repairs += fixed
	state.happiness = clampf(state.happiness + 0.005 - (requested - fixed) * 0.00001, 0.05, 1.0)
	state.interest = maxf(0.0, state.interest - orders * 0.5)
	if state.stop_day >= 0:
		state.multiplier = maxf(0.1, state.multiplier - 0.025)
	return revenue

func _start_project(number: int, rng: RandomNumberGenerator) -> void:
	var longest: float = 6.0 + 15.0 * state.scale
	var days := rng.randi_range(6, floori(longest))
	var delay := rng.randi_range(60, 120) if number > 1 else 0
	state.projects.append({"days":days + delay, "number":number, "scale":days / longest * state.scale})

func _rating(rng: RandomNumberGenerator) -> int:
	const RANGES := [[10000,5,2,1,3],[15000,10,6,4,5],[1,20,15,6,7],[25000,10,15,8,8],[30000,6,9,9,9],[50000,2,4,10,10]]
	var weights: Array[int] = []
	var sum := 0
	for row: Array in RANGES:
		var ratio := minf(1.0, float(state.license) / row[0])
		var value := lerpf(row[1], row[2], ratio)
		sum += floori(value) if row[1] > row[2] else ceili(value)
		weights.append(sum)
	var roll := rng.randi_range(1, sum)
	var index := weights.bsearch(roll)
	return rng.randi_range(RANGES[index][3], RANGES[index][4])

func _progress_games(reputation: float, rng: RandomNumberGenerator, max_scale: float) -> void:
	max_scale = maxf(state.scale, max_scale)
	if state.released:
		for number: int in state.buffered:
			_start_project(number, rng)
		state.buffered.clear()
	for project: Dictionary in state.projects.duplicate():
		project.days -= 5
		if project.days > 0:
			continue
		state.projects.erase(project)
		if project.number + 1 < (2 if state.buyout else 4):
			if state.released:
				_start_project(project.number + 1, rng)
			else:
				state.buffered.append(project.number + 1)
		var rating := _rating(rng)
		var price := 4.99
		for i: int in range(2, 13):
			if i * 5 - 0.01 < project.scale / max_scale * 59.99:
				price = i * 5 - 0.01
		var weeks := 16.0 + 16.0 * (rating - 1) / 9.0
		state.games.append({"rating":rating,"price":price,"left":weeks,"weeks":weeks,"sales":0})
		state.attractiveness += rating
		_interest(rating * rating / 20.25 * 1000.0, reputation)

func _games() -> float:
	var gross := 0.0
	var demand: float = (state.sales + state.interest) * state.happiness * state.multiplier * 0.35
	if state.crack:
		demand *= 0.8
	for game: Dictionary in state.games.duplicate():
		var sold: int = state.sales - game.sales
		if game.rating > 1:
			sold = mini(sold, floori(demand / pow(game.rating - 1, 1.25) * game.left / game.weeks))
		gross += sold * game.price
		game.sales += sold
		game.left -= 1
		if game.left <= 0:
			state.attractiveness -= game.rating
			state.games.erase(game)
	return gross * 0.3 * 0.8

func firmware_update(day: int) -> void:
	if state.crack:
		state.crack = false
		state.cooldown.firmware_crack = day + 180

func resolve_buyout(day: int, funds: float) -> int:
	var cost := roundi((10000000 + (state.buyouts - 1) * 5000000) * 0.6)
	if not state.buyout or funds < cost:
		return 0
	state.buyout = false
	state.cooldown.rival_dev_buyout = day + 120
	state.net -= cost
	return -cost

func _events(day: int, rng: RandomNumberGenerator) -> void:
	if state.stage == 1:
		return
	if state.stage == 2:
		if state.progress >= state.required * 0.4 and rng.randf() <= 0.004:
			var loss := ceili(state.required * rng.randf_range(0.2, 0.4))
			state.progress = maxi(ceili(state.required * 0.2), state.progress - loss)
			incident.emit("architecture_problems")
		return
	if state.outage > 0.0:
		state.outage = maxf(0.0, state.outage - 0.03)
		if state.outage == 0.0:
			state.cooldown.power_outage = day + 120
	if state.shortage > 0:
		state.shortage -= 1
		if state.shortage == 0:
			state.memory_cost = 0
			state.cooldown.memory_shortage = day + 180
	const IDS := ["power_outage", "firmware_crack", "memory_shortage", "rival_dev_buyout"]
	var id: String = IDS[rng.randi_range(0, 3)]
	if day < state.cooldown.get(id, 0):
		return
	match id:
		"power_outage":
			if not state.released or state.outage > 0.0 or rng.randf() > 0.002:
				return
			state.outage = rng.randf_range(0.3, 0.7)
		"firmware_crack":
			if not state.released or state.crack or rng.randf() * 100.0 > 0.9 / (1 + 2 * state.cracks):
				return
			state.crack = true
			state.cracks += 1
		"memory_shortage":
			if state.shortage > 0 or rng.randf() > 0.01:
				return
			state.memory_cost = roundi(PARTS[state.parts[2]].price * snappedf(rng.randf_range(0.2, 0.4), 0.1))
			state.shortage = rng.randi_range(8, 32)
		"rival_dev_buyout":
			if not state.released or state.buyout or state.net < 10000000 + state.buyouts * 5000000:
				return
			if rng.randf() * 100.0 > 2.0 + 0.1 * state.buyouts:
				return
			state.buyout = true
			state.buyouts += 1
	incident.emit(id)
