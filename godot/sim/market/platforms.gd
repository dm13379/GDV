extends RefCounted

signal popup_requested(title: String)
signal reputation_change(amount: float)

const Player := preload("res://sim/market/platforms/player.gd")
const GENRES := ["action","adventure","horror","fighting","simulation","strategy","rpg","sandbox","racing"]
const THEMES := ["military","government","undercover","medieval","scifi","fantasy","hospital","wilderness","postapoc","urban","worldwar","gamedev","cyberpunk","steampunk","ancient","bizarre","casino"]
const FIELDS := ["active","licenses","total_users","platform_users","makers","advertising","advertisement_draws","advertised","games","background","year","elapsed","week","month"]

var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sim/market/platforms/catalog.json"))
var manufacturers: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sim/market/platforms/manufacturers.json"))
var active: Dictionary = {}
var licenses: Dictionary = {}
var player_platforms: Dictionary = {}
var makers: Dictionary = {}
var total_users := 0
var platform_users := 0
var advertising := true
var advertisement_draws: Array = []
var advertised := false
var games: Array = []
var background: Array = []
var year := 1988
var elapsed := 0.0
var week := 0
var month := 0

func reset(start_year: int, start_month: int, rng: RandomNumberGenerator, allow_ads: bool = true, starting_users: int = -1) -> void:
	for id: String in player_platforms:
		catalog.erase(id)
	player_platforms.clear()
	active.clear()
	makers.clear()
	licenses = {"pc": true}
	advertising = allow_ads
	advertised = false
	advertisement_draws.clear()
	games.clear()
	background.clear()
	year = start_year
	elapsed = (year - 1988) * 240 + (start_month - 1) * 20
	month = 0
	week = 0
	total_users = starting_users if starting_users >= 0 else 200000 + (year - 1988) * (year - 1988) * 125000
	platform_users = 0
	for maker: String in manufacturers:
		makers[maker] = {"hp":100.0,"health":0,"target":"","boost":0.0,"until":0.0,"cooldown":0.0}
	_release_due(rng)

func _date(date: Dictionary) -> int:
	return (int(date.year) - 1988) * 240 + (int(date.get("month", 1)) - 1) * 20

func _release_due(rng: RandomNumberGenerator) -> void:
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

func _entry(data: Dictionary) -> Dictionary:
	return {"users":0,"power":0.0,"difficulty":data.developmentTimeAffector,"attractiveness":0.0,
		"expired":false,"revenue":0.0,"appeal":0.0}

func _background_game(rng: RandomNumberGenerator, target: String = "") -> void:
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
	for id: String in ids:
		active[id].appeal += rating
	background.append({"ids":ids,"rating":rating,"genre":genre,"theme":theme,"time":elapsed})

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
		cash += platform.advance_day(ceili(elapsed),total_users,reputation,rng,max_game_scale())
		if active.has(id):
			_change_users(id, platform.state.sales - previous)
			active[id].attractiveness = platform.state.attractiveness
	var attraction := 0.0
	for id: String in active:
		var item: Dictionary = active[id]
		_power(item,item.users * 0.005)
		if player_platforms.has(id):
			continue
		var data: Dictionary = catalog[id]
		var maker: Dictionary = makers[data.manufacturer]
		var appeal: float = data.defaultAttractiveness + item.appeal
		if item.expired:
			appeal *= 0.25 * 0.3
		if maker.target == id and elapsed < maker.until:
			appeal *= maker.boost
		item.attractiveness = appeal
		attraction += appeal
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
	var current_week := ceili(fmod(elapsed,20.0) / 5.0)
	if current_week != week:
		week = current_week
		_weekly(attraction,rng)
	if current_month != month:
		month = current_month
		_monthly(rng)
	return cash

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
		var roll := rng.randi_range(1,100) if advertisement_draws.is_empty() else int(advertisement_draws.pop_front())
		if roll > 15:
			continue
		var boost := rng.randf_range(1.5,4.0) if advertisement_draws.is_empty() else float(advertisement_draws.pop_front())
		var duration := rng.randi_range(20,40) if advertisement_draws.is_empty() else int(advertisement_draws.pop_front())
		maker.target = latest
		maker.boost = snappedf(boost,0.1)
		maker.until = elapsed + duration
		maker.cooldown = maker.until + 120 + maker.boost * 5
		if not advertised:
			advertised = true
			popup_requested.emit("Platform Popularity Boost")

func _remove(id: String) -> void:
	platform_users -= int(active[id].users)
	active.erase(id)

func _monthly(rng: RandomNumberGenerator) -> void:
	for id: String in active.keys():
		var data: Dictionary = catalog[id]
		if data.has("expiryDate") and elapsed >= _date(data.expiryDate):
			if active[id].expired and elapsed >= _date(data.expiryDate) + data.postExpireOnMarketTime:
				_remove(id)
			else:
				active[id].expired = true
	_release_due(rng)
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
				active[id].appeal -= old.rating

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
	var value := rating * (5.0 if player else 2.0)
	games.append({"ids":ids.duplicate(),"genre":genre,"theme":theme,"rating":value,"time":elapsed})
	for id: String in ids:
		if active.has(id):
			active[id].appeal += value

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
	var data := {"players":{},"custom":{}}
	for key: String in FIELDS:
		data[key] = get(key)
	for id: String in player_platforms:
		data.players[id] = player_platforms[id].snapshot()
		if catalog.has(id):
			data.custom[id] = catalog[id]
	return data.duplicate(true)

func restore(data: Dictionary) -> void:
	for id: String in player_platforms:
		catalog.erase(id)
	player_platforms.clear()
	var saved := data.duplicate(true)
	for key: String in FIELDS:
		set(key,saved[key])
	for id: String in saved.players:
		var platform := Player.new()
		platform.restore(saved.players[id])
		register_platform(platform)
	catalog.merge(saved.custom)
