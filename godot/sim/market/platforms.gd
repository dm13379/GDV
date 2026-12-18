extends RefCounted

signal popup_requested(title: String)
signal reputation_change(amount: float)
signal dev_stage_set(id: String, stage: int)
signal dev_search_finished(id: String)
signal daily_observed(time: float, id: String, base: float, background_appeal: float, attractiveness: float, users: int)
signal platform_released(id: String)

const Player := preload("res://sim/market/platforms/player.gd")
const GENRES := ["action","adventure","horror","fighting","simulation","strategy","rpg","sandbox","racing"]
const THEMES := ["military","government","undercover","medieval","scifi","fantasy","hospital","wilderness","postapoc","urban","worldwar","gamedev","cyberpunk","steampunk","ancient","bizarre","casino"]
const FIELDS := ["active","licenses","total_users","platform_users","makers","advertising","advertisement_draws","advertisement_mismatch","advertised","games","background","background_draws","background_mismatch","replaying","year","elapsed","week","month","randomized","player_releases"]

var defaults: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sim/market/platforms/catalog.json"))
var catalog: Dictionary = defaults.duplicate(true)
var randomized: Dictionary = {}
var player_releases: Array = []
var manufacturers: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sim/market/platforms/manufacturers.json"))
var active: Dictionary = {}
var licenses: Dictionary = {}
var player_platforms: Dictionary = {}
var makers: Dictionary = {}
var total_users := 0
var platform_users := 0
var advertising := true
var advertisement_draws: Array = []
var advertisement_mismatch: Dictionary = {}
var advertised := false
var release_announced := false
var games: Array = []
var background: Array = []
var background_draws: Array = []
var background_mismatch: Dictionary = {}
var replaying := false
var year := 1988
var elapsed := 0.0
var week := 0
var month := 0

func reset(start_year: int, start_month: int, rng: RandomNumberGenerator, allow_ads: bool = true, starting_users: int = -1, randomize_platforms: bool = false) -> void:
	catalog = defaults.duplicate(true)
	randomized.clear()
	player_releases.clear()
	if randomize_platforms:
		_randomize(rng)
	player_platforms.clear()
	active.clear()
	makers.clear()
	licenses = {"pc": true}
	advertising = allow_ads
	advertised = false
	release_announced = false
	advertisement_draws.clear()
	advertisement_mismatch.clear()
	games.clear()
	background.clear()
	replaying = false
	background_draws.clear()
	background_mismatch.clear()
	year = start_year
	elapsed = (year - 1988) * 240 + (start_month - 1) * 20
	month = start_month
	week = 0
	total_users = starting_users if starting_users >= 0 else 200000 + (year - 1988) * (year - 1988) * 125000
	platform_users = 0
	for maker: String in manufacturers:
		makers[maker] = {"hp":100.0,"health":0,"target":"","boost":0.0,"until":0.0,"cooldown":0.0,
			"evaluate":false,"bonus":false,"hint":false}
	_release_due(rng,true)
	_index_trend_catalog()

func _index_trend_catalog() -> void:
	# 原版按平台汇总初始饱和度。每月新增和过期的虚拟游戏只改变平台内部计数。
	for item: Dictionary in active.values():
		item.trend_catalog = []
	for game: Dictionary in background:
		for id: String in game.ids:
			active[id].trend_catalog.append({"theme": game.theme, "genre": game.genre})

func _randomize(rng: RandomNumberGenerator) -> void:
	var cuts: Array[float] = []
	var prices: Array[float] = []
	var difficulty: Array[float] = []
	for data: Dictionary in catalog.values():
		cuts.append(data.cutPerSale)
		prices.append(data.licenseCost)
		difficulty.append(data.developmentTimeAffector)
	for id: String in catalog:
		var data: Dictionary = catalog[id]
		var sources := GENRES.duplicate()
		var targets := GENRES.duplicate()
		var matches := {}
		while not targets.is_empty():
			var target: String = targets.pop_at(rng.randi_range(0,targets.size()-1))
			var source: String = sources.pop_at(rng.randi_range(0,sources.size()-1))
			matches[target] = data.genreMatching.get(source,1.0)
		data.genreMatching = matches
		if data.licenseCost > 0:
			var normalized: float = data.cutPerSale - cuts.min() - 0.05
			var offset := rng.randi_range(roundi(-normalized / 0.025),roundi((cuts.max() - normalized) / 0.025))
			data.cutPerSale += offset * 0.025
			var base: float = prices.max() - data.licenseCost if offset < 0 else data.licenseCost - prices.min()
			if base != 0:
				data.licenseCost = maxf(1000,data.licenseCost - offset * maxf(500,base * 0.05))
		data.developmentTimeAffector += rng.randi_range(0,roundi((difficulty.max()-difficulty.min()) / 0.05)) * 0.05
		randomized[id] = {"genreMatching":matches,"cutPerSale":data.cutPerSale,"licenseCost":data.licenseCost,
			"developmentTimeAffector":data.developmentTimeAffector}

func _date(date: Dictionary) -> int:
	return (int(date.year) - 1988) * 240 + (int(date.get("month", 1)) - 1) * 20

func _release_due(rng: RandomNumberGenerator, initial: bool = false) -> void:
	var scheduled := catalog.keys()
	scheduled.sort_custom(func(a: String, b: String) -> bool:
		return _date(catalog[a].releaseDate) < _date(catalog[b].releaseDate))
	for id: String in scheduled:
		if active.has(id) or player_platforms.has(id):
			continue
		var data: Dictionary = catalog[id]
		if _date(data.releaseDate) > elapsed or (data.has("expiryDate") and elapsed >= _date(data.expiryDate)):
			continue
		if makers[data.manufacturer].hp <= 0:
			continue
		active[id] = _entry(data)
		_change_users(id, floori(total_users * data.startingSharePercentage))
		for i: int in mini(80, int(data.startingFakeGames)):
			_background_game(rng, id)
		if not initial and data.has("releaseText"):
			if release_announced:
				platform_released.emit(id)
			else:
				release_announced = true
				popup_requested.emit("'%s' Released" % data.display)

func _entry(data: Dictionary) -> Dictionary:
	return {"users":0,"power":0.0,"difficulty":data.developmentTimeAffector,"attractiveness":0.0,
		"expired":false,"revenue":0.0,"appeal":0.0,"game_appeal":0.0}

func _background_game(rng: RandomNumberGenerator, target: String = "") -> void:
	if replaying:
		_replay_game(target)
		return
	var roll := rng.randi_range(1, 53)
	var rating := 10
	for row: Array in [[5,1,3],[15,4,5],[35,6,7],[45,8,8],[51,9,9]]:
		if roll <= row[0]:
			rating = rng.randi_range(row[1],row[2])
			break
	var genre: String = GENRES[rng.randi_range(0, GENRES.size()-1)]
	var theme: String = THEMES[rng.randi_range(0, THEMES.size()-1)]
	var recipients: Array = active.keys().filter(func(id: String) -> bool: return not player_platforms.has(id))
	var ids: Array = [] if target.is_empty() else [target]
	for i: int in ceili(recipients.size() / 3.0):
		var id: String = recipients[rng.randi_range(0, recipients.size()-1)]
		if id not in ids:
			ids.append(id)
	_add_background(ids,rating,genre,theme)

func _add_background(ids: Array, rating: int, genre: String, theme: String) -> void:
	for id: String in ids:
		active[id].appeal += rating
	background.append({"ids":ids,"rating":rating,"genre":genre,"theme":theme,"time":elapsed})

func replay_background(inputs: Array) -> bool:
	if not games.is_empty() or week != 0:
		return false
	background_draws = inputs.duplicate(true)
	background_mismatch.clear()
	background.clear()
	replaying = true
	for id: String in active:
		active[id].appeal = 0.0
	for id: String in active:
		for i: int in mini(80,int(catalog[id].startingFakeGames)):
			_replay_game(id)
			if not background_mismatch.is_empty():
				return false
	_index_trend_catalog()
	return true

func _replay_game(target: String) -> void:
	if not background_mismatch.is_empty():
		return
	var row: Array = [] if background_draws.is_empty() else background_draws.pop_front()
	if row.is_empty() or not is_equal_approx(row[0],elapsed) or (not target.is_empty() and (row[4].size() < 2 or row[4][1] != target)):
		background_mismatch = {"time":elapsed,"target":target,"sample":row}
		return
	var ids: Array = []
	for id: String in row[4]:
		if not active.has(id):
			background_mismatch = {"time":elapsed,"unavailable":id,"sample":row}
			return
		if id not in ids:
			ids.append(id)
	_add_background(ids,int(row[1]),row[3],row[2])

func _change_users(id: String, delta: int) -> void:
	var item: Dictionary = active[id]
	var increase := maxi(-int(item.users),delta)
	item.users += increase
	_power(item, delta)
	platform_users += increase
	total_users = maxi(total_users, platform_users)
	if not player_platforms.has(id):
		makers[catalog[id].manufacturer].health += increase

func _power(item: Dictionary, change: float) -> void:
	item.power = clampf(item.power + change, floorf(item.users * 0.4), item.users)

func on_day(current_year: int, current_month: int, day: int, rng: RandomNumberGenerator, time: float = -1.0, reputation: float = 0.0) -> float:
	year = current_year
	elapsed = time if time >= 0 else (year - 1988) * 240 + (current_month - 1) * 20 + day
	var cash := 0.0
	for id: String in player_platforms:
		var platform: Player = player_platforms[id]
		var previous: int = platform.state.sales
		var stage: int = platform.state.stage
		cash += platform.advance_day(ceili(elapsed),total_users,reputation,rng,max_game_scale())
		if platform.state.stage != stage:
			dev_stage_set.emit(id,platform.state.stage)
		if active.has(id):
			_change_users(id, platform.state.sales - previous)
			active[id].attractiveness = platform.state.attractiveness
	var attraction := recalculate_attractiveness(true)
	_allocate_users(attraction)
	var current_week := ceili(fmod(elapsed,20.0) / 5.0)
	if current_week != week:
		week = current_week
		_weekly(attraction,rng)
	if current_month != month:
		month = current_month
		_monthly(rng)
	return cash

func recalculate_attractiveness(regain: bool = false) -> float:
	var attraction := 0.0
	for id: String in active:
		var item: Dictionary = active[id]
		if regain:
			_power(item,item.users * 0.005)
		if player_platforms.has(id):
			continue
		var data: Dictionary = catalog[id]
		var maker: Dictionary = makers[data.manufacturer]
		var base: float = data.defaultAttractiveness + item.game_appeal
		var appeal: float = base + item.appeal
		if item.expired:
			appeal *= 0.25 * 0.3
		if maker.target == id and elapsed < maker.until:
			appeal *= maker.boost
		item.attractiveness = appeal
		attraction += appeal
		daily_observed.emit(elapsed,id,base,item.appeal,appeal,item.users)
	return attraction

func _allocate_users(attraction: float) -> void:
	var free := total_users - platform_users
	var incoming := mini(2500000000 - total_users, mini(300,ceili(elapsed * 0.5))) + maxi(0,ceili(free * 0.15))
	var pool := free + incoming
	for id: String in active:
		if player_platforms.has(id) or active[id].attractiveness <= 0:
			continue
		var count := mini(pool, roundi(incoming * active[id].attractiveness / attraction))
		if count <= 0:
			break
		_change_users(id,count)
		pool -= count

func _weekly(attraction: float, rng: RandomNumberGenerator) -> void:
	for id: String in active:
		if player_platforms.has(id) or attraction <= 0:
			continue
		for other: String in active:
			var gap: float = (active[id].attractiveness - active[other].attractiveness) / attraction
			if gap >= 0.15:
				var moved := ceili(ceilf(active[other].users * 0.01) * gap)
				_change_users(id,moved)
				_change_users(other,-moved)
	for name: String in makers:
		var maker: Dictionary = makers[name]
		var latest := ""
		for id: String in active:
			if catalog[id].manufacturer == name and (latest.is_empty() or _date(catalog[id].releaseDate) > _date(catalog[latest].releaseDate)):
				latest = id
		if latest.is_empty() or platform_users == 0:
			continue
		var fraction: float = float(maker.health) / platform_users
		if not manufacturers[name].get("noBankruptcy",false):
			var target := roundi(200.0 * clampf((fraction - 0.07) / 0.18,0.0,1.0))
			maker.hp += clampf(target - maker.hp,-1.0,0.5)
			if maker.hp <= 0:
				for id: String in active.keys():
					if catalog[id].manufacturer == name:
						_remove(id)
				continue
		if not advertising or fraction < 0.1 or elapsed <= maker.cooldown:
			continue
		var roll := rng.randi_range(1,100) if advertisement_draws.is_empty() else int(_draw("roll",name))
		if not advertisement_mismatch.is_empty():
			return
		if roll > 15:
			continue
		var boost := rng.randf_range(1.5,4.0) if advertisement_draws.is_empty() else _draw("boost",name)
		if not advertisement_mismatch.is_empty():
			return
		var duration := rng.randi_range(20,40) if advertisement_draws.is_empty() else int(_draw("duration",name))
		if not advertisement_mismatch.is_empty():
			return
		maker.target = latest
		maker.boost = floorf(boost * 10.0 + 0.5) / 10.0
		maker.until = elapsed + duration
		maker.cooldown = maker.until + 120 + maker.boost * 5
		if not advertised:
			advertised = true
			popup_requested.emit("Platform Popularity Boost")

func _draw(kind: String, maker: String) -> float:
	var row: Array = advertisement_draws.pop_front()
	if row[0] != kind and advertisement_mismatch.is_empty():
		advertisement_mismatch = {"time":elapsed,"manufacturer":maker,"expected":row,"requested":kind}
		push_error(str(advertisement_mismatch))
	return row[3]

func _remove(id: String) -> void:
	platform_users -= int(active[id].users)
	active.erase(id)

func _monthly(rng: RandomNumberGenerator) -> void:
	for name: String in makers:
		var maker: Dictionary = makers[name]
		if not maker.evaluate:
			continue
		maker.evaluate = false
		var rules: Dictionary = manufacturers[name]
		var count: int = rules.exclusivityBonusGameCount
		var offset := 0.0
		var qualified := 0
		for game: Dictionary in player_releases.slice(-2 * count - 1):
			if name in game.makers:
				offset += game.rating - rules.exclusivityBonusGameRating
				qualified += int(game.rating >= rules.exclusivityBonusGameRating)
		if offset >= rules.minimumRatingOffsetForBonus and not maker.bonus:
			if qualified >= count:
				maker.bonus = true
				popup_requested.emit("Exclusivity Bonus Available")
			elif qualified == count - 1 and not maker.hint:
				maker.hint = true
				popup_requested.emit("Exclusivity Bonus")
		elif maker.bonus and offset <= rules.ratingOffsetRemoveBonus:
			maker.bonus = false
			popup_requested.emit("Exclusivity Bonus Revoked")
	for id: String in active.keys():
		var data: Dictionary = catalog[id]
		if data.has("expiryDate") and elapsed >= _date(data.expiryDate):
			if active[id].expired and elapsed >= _date(data.expiryDate) + data.postExpireOnMarketTime:
				_remove(id)
				if licenses.has(id):
					popup_requested.emit("Platform Off-market")
			elif not active[id].expired:
				active[id].expired = true
				popup_requested.emit("'%s' No Longer Supported" % data.display)
	_release_due(rng)
	if replaying:
		_replay_game("")
		if not background_draws.is_empty() and is_equal_approx(background_draws[0][0],elapsed):
			_replay_game("")
	else:
		for i: int in rng.randi_range(1,2):
			_background_game(rng)
	for i: int in range(background.size()-1,-1,-1):
		var game: Dictionary = background[i]
		if i >= 80 or game.time + 180 < elapsed:
			for id: String in game.ids:
				if active.has(id):
					active[id].appeal -= game.rating
			background.remove_at(i)
	while not games.is_empty() and elapsed - games[0].time >= 1920:
		var old: Dictionary = games.pop_front()
		for id: String in old.ids:
			if active.has(id):
				active[id].game_appeal -= old.rating

func purchase_license(id: String, budget: float) -> bool:
	if not active.has(id) or active[id].expired or licenses.has(id) or budget < catalog[id].licenseCost:
		return false
	licenses[id] = true
	return true

func max_scale(id: String) -> float:
	var data: Dictionary = catalog[id]
	if not data.has("scaleProgression"):
		return data.maxProjectScale
	var scale: float = data.scaleProgression[0].scale
	for step: Dictionary in data.scaleProgression:
		if year >= step.year:
			scale = maxf(scale,step.scale)
	return scale

func max_game_scale() -> float:
	var largest := 0.0
	for id: String in active:
		largest = maxf(largest,max_scale(id))
	return largest

func cut_per_sale(id: String) -> float:
	# platform.lua:647 的最终定义始终返回基础分成，即使厂商已授予独占奖励。
	return catalog[id].cutPerSale

func genre_match(id: String, genre: String) -> float:
	return catalog[id].genreMatching.get(genre,1.0)

func purchase_ratio(id: String) -> float:
	return active[id].power / active[id].users if active[id].users > 0 else 0.0

func can_pirate(id: String) -> bool:
	return not player_platforms.has(id) or not player_platforms[id].state.crack

func record_sales(id: String, copies: int, revenue: float) -> void:
	_power(active[id],-0.33 * copies - 0.67 * revenue / 59.99)
	active[id].revenue += revenue

func register_game(ids: Array, genre: String, theme: String, rating: float, player: bool = true) -> void:
	if player:
		var companies := {}
		for id: String in ids:
			companies[catalog[id].manufacturer] = true
		player_releases.append({"makers":companies,"rating":rating})
		for id: String in active:
			if not player_platforms.has(id):
				makers[catalog[id].manufacturer].evaluate = true
	var value := rating * (5.0 if player else 2.0)
	games.append({"ids":ids.duplicate(),"genre":genre,"theme":theme,"rating":value,"time":elapsed})
	for id: String in ids:
		if active.has(id):
			active[id].game_appeal += value

func saturation(id: String, genre: String, theme: String) -> float:
	var count := -2
	for game: Dictionary in games + background:
		if id in game.ids and elapsed - game.time <= 1200:
			count += int(game.genre == genre) + int(game.theme == theme)
	if count <= 7:
		return lerpf(1.2,1.0,count / 7.0)
	return lerpf(1.0,0.6,minf(1.0,(count - 7) / 18.0))

func register_platform(platform: Player) -> bool:
	if platform.state.is_empty() or catalog.has(platform.state.id) or player_platforms.has(platform.state.id):
		return false
	player_platforms[platform.state.id] = platform
	platform.reputation_change.connect(reputation_change.emit)
	platform.incident.connect(_platform_incident.bind(platform.state.id))
	return true

func _platform_incident(event: String, id: String) -> void:
	if event == "platform_dev_search":
		dev_search_finished.emit(id)

func cancel_platform(id: String) -> bool:
	if not player_platforms.has(id):
		return false
	var platform: Player = player_platforms[id]
	if platform.state.released or platform.state.discontinued:
		return false
	player_platforms.erase(id)
	popup_requested.emit("Platform Cancelled")
	return true

func release_platform(id: String, launch_games: int = 0) -> bool:
	if not player_platforms.has(id) or not player_platforms[id].release(launch_games):
		return false
	var data: Dictionary = player_platforms[id].state
	catalog[id] = {"manufacturer":"player","display":data.title,"releaseDate":{"year":year,"month":month},
		"maxProjectScale":data.scale,"developmentTimeAffector":data.difficulty,"licenseCost":data.license,
		"cutPerSale":data.cut,"genreMatching":data.genre,"id":id}
	active[id] = _entry(catalog[id])
	licenses[id] = true
	return true

func discontinue_platform(id: String) -> int:
	var platform: Player = player_platforms[id]
	if platform.state.discontinued:
		return 0
	if active.has(id):
		_remove(id)
	return platform.discontinue(ceili(elapsed))

func snapshot() -> Dictionary:
	var data := {"players":{},"custom":{},"release_announced":release_announced}
	for key: String in FIELDS:
		data[key] = get(key)
	for id: String in player_platforms:
		data.players[id] = player_platforms[id].snapshot()
		if catalog.has(id):
			data.custom[id] = catalog[id]
	return data.duplicate(true)

func restore(data: Dictionary) -> void:
	catalog = defaults.duplicate(true)
	player_platforms.clear()
	var saved := data.duplicate(true)
	for key: String in FIELDS:
		set(key,saved[key])
	for id: String in randomized:
		catalog[id].merge(randomized[id],true)
	for id: String in saved.players:
		var platform := Player.new()
		platform.restore(saved.players[id])
		register_platform(platform)
	catalog.merge(saved.custom)
	release_announced = saved.release_announced
	recalculate_attractiveness()
