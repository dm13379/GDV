extends RefCounted

const FEATURES = preload("res://sim/development/engines/catalog.gd").FEATURES
const TEMPLATE_NAMES = ["Pro", "Maker", "Conveyor", "Foundation", "Bootleg", "Jam"]
const NAMES = [
	"LOVE2D", "Burn Engine", "Benzine Engine", "BLUE Engine", "YOAI Engine",
	"EPTA Engine", "YOBA Engine", "Origin Engine", "Unbelievable Engine",
	"Matte Engine", "Aggro", "Forge", "Kokos3D Engine", "Light Engine",
	"Inertia Engine", "Blast Engine"
]

var market: Dictionary = {}
var active_platforms: Array = []
var selling: String = ""
var best: String = ""
var mentioned: Dictionary = {}
var quiet_notifications: bool = false

signal released(title: String, sequel: bool, notable_feature: String)
signal purchased(title: String)
signal sold(title: String, count: int, income: int)


func snapshot() -> Dictionary:
	return {
		"market": market.duplicate(true), "selling": selling, "best": best,
		"mentioned": mentioned.duplicate(), "active_platforms": active_platforms.duplicate()
	}


func restore(data: Dictionary) -> void:
	market = data.market.duplicate(true)
	selling = data.selling
	best = data.best
	mentioned = data.mentioned.duplicate()
	active_platforms = data.active_platforms.duplicate()


func purchase(title: String, funds: int, owned: Dictionary) -> int:
	if not market.has(title) or owned.has(title) or funds < market[title].cost:
		return -1
	owned[title] = market[title].duplicate(true)
	purchased.emit(title)
	return market[title].cost


func offer(title: String, price: int, owned: Dictionary) -> bool:
	if not title.is_empty():
		if price < 1 or price > 60000 or not owned.has(title) or owned[title].get("licensed", false):
			return false
		owned[title].cost = price
	selling = title
	return true


static func _stat_score(engine: Dictionary) -> float:
	return roundf(engine.performance * 1000.0) / 100.0 + roundf(engine.ease_of_use * 2000.0) / 100.0


static func attractiveness(engine: Dictionary) -> float:
	var total := _stat_score(engine)
	for id: String in engine.features:
		total += float(FEATURES[id].get("licensingAttractiveness", 1.0))
	return total


static func _cost(engine: Dictionary, minimal: bool, rng: RandomNumberGenerator) -> int:
	var stats := _stat_score(engine)
	var premium := attractiveness(engine) - stats - float(engine.get("feature_count", engine.features.size()))
	var value := rng.randi_range(5000, 10000) + maxf(0.0, stats - 15.0) * 200.0
	value += premium * 1000.0 * (1.0 if minimal else rng.randf_range(0.9, 1.3))
	if not minimal and rng.randi_range(1, 100) <= 20:
		value *= rng.randf_range(0.2, 0.3)
	return roundi(value / 100.0) * 100


func _rank(rng: RandomNumberGenerator) -> void:
	var paid := ""
	var free := ""
	for title: String in market:
		if market[title].cost > 0:
			if paid.is_empty() or market[title].attractiveness > market[paid].attractiveness:
				paid = title
		elif free.is_empty() or market[title].attractiveness > market[free].attractiveness:
			free = title
	best = paid if not paid.is_empty() else free
	if paid.is_empty() and not free.is_empty():
		market[free].ideal_price = _cost(market[free], true, rng) * 0.5


func monthly_income(owned: Dictionary, rng: RandomNumberGenerator) -> int:
	if selling.is_empty():
		return 0
	var engine: Dictionary = owned[selling]
	var competitor: Dictionary = market.get(best, engine)
	if best.is_empty():
		if not engine.has("ideal_price"):
			engine.ideal_price = _cost(engine, true, rng) * 0.5
	else:
		engine.erase("ideal_price")
	var reference: float = competitor.ideal_price if best.is_empty() or competitor.cost == 0 else competitor.cost
	var ratio := attractiveness(engine) / attractiveness(competitor)
	var chance := lerpf(5.0, 60.0, clampf((ratio - 0.33) / 0.67, 0.0, 1.0))
	var ideal := maxf(1000.0, reference + 10000.0 * (ratio - 1.0))
	var excess := maxf(0.0, engine.cost - ideal)
	var cap := maxi(1, 4 - floori(excess / (ideal * 0.2)))
	chance = maxf(5.0, chance - excess / 2000.0 * 15.0)
	if rng.randi_range(1, 100) > chance:
		return 0
	var sales := rng.randi_range(1, cap)
	var money := roundi(engine.cost * sales * 0.75)
	engine.licenses_sold += sales
	engine.money_made += money
	sold.emit(selling, sales, money)
	return money


func starting_engine(name: String, year: int, month: int, owned: Dictionary, rng: RandomNumberGenerator) -> void:
	var engine := _generate_engine(year, month, 0.9, rng)
	engine.attractiveness = attractiveness(engine)
	owned[name] = engine


func generate(count: int, year: int, month: int, day: float, rng: RandomNumberGenerator) -> void:
	for i in count:
		_release(year, month, day, rng)
	_rank(rng)


func monthly_release(year: int, month: int, day: float, rng: RandomNumberGenerator) -> String:
	if rng.randi_range(1, 100) > 20:
		return ""
	var title := _release(year, month, day, rng)
	if title.is_empty():
		return ""
	_rank(rng)
	var sequel: bool = market[title].version > 1
	var notable := ""
	if sequel and not quiet_notifications:
		var age := 61
		for id: String in market[title].features:
			if FEATURES[id].has("releaseDate"):
				var delta := (year * 12 + month - _month(id)) * 20
				if delta < age:
					age = delta
					notable = id
		if mentioned.has(notable):
			notable = ""
		elif not notable.is_empty():
			mentioned[notable] = true
	released.emit(title, sequel, notable)
	return title


func _release(year: int, month: int, day: float, rng: RandomNumberGenerator) -> String:
	var templates: Array = []
	for suffix: String in TEMPLATE_NAMES:
		templates.append("Game%s Engine" % suffix)
	var names := NAMES.duplicate()
	var eligible: Array[String] = []
	for title: String in market:
		templates.erase(market[title].series)
		names.erase(market[title].series)
		if day - market[title].day >= 120.0:
			eligible.append(title)
	var series := ""
	if not templates.is_empty() and rng.randi_range(1, 100) <= 50:
		series = templates[rng.randi_range(0, templates.size() - 1)]
	elif not names.is_empty():
		series = names[rng.randi_range(0, names.size() - 1)]
	var version := 1
	var free := false
	if rng.randi_range(1, 100) <= 20:
		if not eligible.is_empty():
			var previous := eligible[rng.randi_range(0, eligible.size() - 1)]
			var old: Dictionary = market[previous]
			market.erase(previous)
			series = old.series
			version = old.version + 1
			free = rng.randi_range(1, 100) <= 10 if old.cost > 0 else old.always_free
	elif not series.is_empty():
		free = rng.randi_range(1, 100) <= 15
	if series.is_empty():
		return ""
	var fraction: float
	if free and (version > 1 or rng.randi_range(1, 100) <= 50):
		fraction = 0.5
	elif rng.randi_range(1, 100) <= 15:
		fraction = rng.randf_range(0.7, 0.85)
	else:
		fraction = rng.randf_range(0.5, 0.7)
	var engine := _generate_engine(year, month, fraction, rng)
	engine.series = series
	engine.version = version
	engine.day = day
	engine.always_free = free and version > 1
	engine.licensed = true
	if rng.randi_range(1, 100) <= (15 if free else 35):
		for stat: String in ["performance", "integrity", "ease_of_use"]:
			engine[stat] = minf(1.0, roundf(engine[stat] * rng.randf_range(1.0, 1.4) * 100.0) / 100.0)
	engine.attractiveness = attractiveness(engine)
	engine.cost = 0 if free else _cost(engine, false, rng)
	var title := "%s v%d.0" % [series, version]
	market[title] = engine
	return title


func _generate_engine(year: int, month: int, fraction: float, rng: RandomNumberGenerator) -> Dictionary:
	var engine := {
		"licensed": false, "licenses_sold": 0, "money_made": 0, "revision": 1,
		"features": [], "feature_count": 0, "speed": 1.0
	}
	_fill(engine, year * 12 + month, fraction, rng)
	engine.performance = rng.randi_range(50, 85) / 100.0
	engine.integrity = rng.randi_range(30, 90) / 100.0
	engine.ease_of_use = rng.randi_range(40, 90) / 100.0
	return engine


static func _month(id: String) -> int:
	var date: Dictionary = FEATURES[id].releaseDate
	return date.year * 12 + date.get("month", 1)


func _fill(engine: Dictionary, current: int, fraction: float, rng: RandomNumberGenerator) -> void:
	var dated: Array[String] = []
	var undated: Array[String] = []
	var available := 0
	for id: String in FEATURES:
		var data: Dictionary = FEATURES[id]
		if data.has("platformID") and not active_platforms.has(data.platformID):
			continue
		if data.has("releaseDate") and _month(id) > current:
			continue
		available += 1
		# canHaveFeature 要求前置已加入，但 canMeetRequirements 排除已加入的前置。
		if not data.get("requirements", {}).is_empty():
			continue
		if data.has("releaseDate"):
			dated.append(id)
		else:
			undated.append(id)
	dated.sort_custom(func(a: String, b: String) -> bool: return _month(a) < _month(b))
	var target := ceili(available * fraction)
	var options := {}
	while engine.feature_count < target and (not dated.is_empty() or not undated.is_empty()):
		var selected: Array[String] = []
		if not dated.is_empty():
			var age := (current - _month(dated[0])) * 20
			var chance := 50.0 - age / 60.0 * 30.0 if age < 60 else 50.0 + age - 60.0
			var second := rng.randi_range(1, 100) > chance and dated.size() > 1
			selected.append(dated.pop_at(1 if second else 0))
		if not undated.is_empty():
			selected.append(undated.pop_at(rng.randi_range(0, undated.size() - 1)))
		for id in selected:
			var option: String = FEATURES[id].get("optionCategory", "")
			if not option.is_empty():
				if options.has(option):
					engine.features.erase(options[option])
				options[option] = id
			engine.features.append(id)
			engine.feature_count += 1
	for id: String in engine.features:
		engine.speed += FEATURES[id].get("devSpeedMultiplier", 0.0)
