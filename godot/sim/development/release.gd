extends RefCounted

const Reviews = preload("res://sim/development/reviews.gd")
const Catalog = preload("res://sim/development/catalog.gd")
const Popularity = preload("res://sim/market/ads/popularity.gd")


static func inherit_game(game: Dictionary, released: Dictionary) -> String:
	var expansion: bool = game.dev_type == "new_expansion"
	if not game.has("sequel_to"):
		return "sequel_to" if expansion else ""
	if not released.has(game.sequel_to):
		return "sequel_to"
	var base: Dictionary = released[game.sequel_to]
	if base.dev_type == "new_expansion":
		return "sequel_to"
	game.original_type = base.dev_type
	game.original_features = base.features.keys()
	if base.has("perspective"):
		game.perspective = base.perspective
	if expansion:
		game.engine = base.engine
		game.theme = base.theme
		game.genre = base.genre
		game.platforms = base.platforms.duplicate()
		game.base_features = base.features.duplicate()
	return ""


static func prepare(game: Dictionary, catalog: RefCounted, market: RefCounted,
		reviews: Reviews, rng: RandomNumberGenerator) -> void:
	var max_scale: float = market.platforms.max_game_scale()
	var reputation: float = market.reputation
	game.real_rating = float(game.verdict.score) * 10.0
	game.genre_match = reviews.theme_match(game.theme, game.genre)
	if game.get("subgenre"):
		game.genre_match *= catalog.SUBGENRES[game.genre][game.subgenre]
	game.genre_match -= 1.0
	game.audience_match = catalog.AUDIENCES[game.audience].genreMatching[game.genre]
	game.is_mmo = game.dev_type == "new_mmo"
	game.can_pirate = not game.is_mmo and not (game.dev_type == "new_expansion" and game.original_type == "new_mmo")
	game.drm_value = 0.0
	game.time_until_piracy = 0.0
	if game.features.has("game_drm"):
		game.drm_value = 0.25 + float(game.get("priorities", {}).get("game_drm", 1.0))
		var opinion := minf(800, 150 + (reputation - 5000) / 200)
		var loss := clampf((opinion - float(market.opinion)) * 0.02, 0.0, 200.0)
		var delay := float(game.drm_value) / 0.2 * rng.randf_range(0.9, 1.25) - loss
		game.time_until_piracy = maxf(1, roundf(delay * 10) / 10)
	var lower := 0.05 + clampf(1.0 - reputation / 20000, 0.0, 1.0) * 0.55
	var limit := minf(8.0 if game.dev_type == "new_expansion" else 20.0, max_scale)
	var scaled := clampf(float(game.scale) / (limit * 0.8), lower, 1.0)
	var excess := clampf((reputation - 6000.0 * float(game.scale)) / 40000.0, 0.0, 1.0)
	game.review_multiplier = scaled * lerpf(1, 0.1, excess)
	game.issue_factor = issue_factor(game.issues)
	game.feature_factor = _features(game, max_scale)
	_history(game, market.products)
	if game.is_mmo:
		_subscription(game, max_scale)
	elif game.dev_type == "new_expansion" and game.original_type == "new_mmo":
		game.content = 0.0
		for id: String in game.features:
			game.content += catalog.TASKS[id].mmoContent
		if market.mmo.expand(str(game.sequel_to), game.content, game.scale):
			game.expansion_factor *= 0.2
		var base: Dictionary = market.products[game.sequel_to].game
		base.time_sale_affector = maxf(0, float(base.get("time_sale_affector", 0)) - float(game.content))
		Popularity.gain(base, game.popularity, reputation, game.release_date)


static func issue_factor(issues: Dictionary) -> float:
	var total := 1.0
	const IMPACT := {"p0": 0.05, "p1": 0.02, "p2": 0.0025}
	for id: String in IMPACT:
		var count := int(issues.get(id, 0))
		if count > 0:
			total += maxf(pow(count * float(IMPACT[id]), Reviews.ISSUES[id].power), IMPACT[id])
	return total


static func _features(game: Dictionary, max_scale: float) -> float:
	var work := 0.0
	var engine_count := 0
	for id: String in Reviews.annual_features(game):
		if Catalog.ENGINE_STANDARDS.has(id):
			engine_count += 1
		else:
			var data: Dictionary = Catalog.TASKS[id]
			if not data.get("IMPLEMENTATION_TASK", false):
				work += data.totalWork
	var fraction := float(game.finished_work) / (work * float(game.scale) * 0.9)
	var coverage := float(game.engine_features.size()) * max_scale / (engine_count * float(game.scale))
	var factor := 1.0
	for ratio: float in [fraction, coverage]:
		var max_price := clampi(ceili(ratio * 12), 1, 12) * 5.0 - 0.01
		factor /= 1.0 + maxf(0, float(game.price) - max_price) * 0.125
	return factor


static func _subscription(game: Dictionary, max_scale: float) -> void:
	var quality := 1.0
	var penalty := 1.0
	var content := 0.0
	var complexity := 0.0
	for task: Dictionary in game.tasks:
		if task.stage > 2:
			continue
		var data: Dictionary = task.data
		var weight: float = task.priority
		content += float(data.mmoContent) * weight
		complexity += float(data.get("mmoComplexity", 0)) * weight
		var affinity := float(data.get("mmoMatch", {}).get(game.genre, 1.0))
		quality += maxf(0, affinity - 1.0)
		penalty *= minf(1.0, affinity)
	game.content = content
	game.complexity = roundf(10.0 * complexity * (1.0 + (float(game.scale) - 1.0) / (max_scale - 1.0))) / 10.0
	game.attractiveness = quality * penalty
	game.fee = game.get("fee", 4.99)


static func _history(game: Dictionary, products: Dictionary) -> void:
	var genres := {}
	var themes := {}
	var expansion_content := {"campaign": 0.0, "gameplay": 0.0, "cosmetics": 0.0}
	var expansion_count := 0
	for product: RefCounted in products.values():
		var old: Dictionary = product.game
		if old.dev_type == "new_expansion":
			if old.sequel_to == game.get("sequel_to"):
				expansion_count += 1
				for id: String in expansion_content:
					expansion_content[id] += old.content_points.get(id, 0)
		elif game.release_date - old.release_date <= 2400:
			for genre: Variant in [old.genre, old.get("subgenre")]:
				if genre:
					genres[genre] = int(genres.get(genre, -1)) + 1
			themes[old.theme] = int(themes.get(old.theme, -1)) + 1
	game.repetitiveness = 1.0
	if genres.size() + themes.size() < 8:
		var repeats := int(genres.get(game.genre, 0)) + int(themes.get(game.theme, 0))
		game.repetitiveness += maxi(0, repeats - 6) * 0.2
	game.prequel_factor = 1.0
	game.expansion_factor = 1.0
	game.expansion_divider = 1.0
	if not game.has("sequel_to"):
		return
	var base: Dictionary = products[game.sequel_to].game
	var age := float(game.release_date) - float(base.release_date)
	var cap := maxf(1, 1 + (float(base.rating) + float(game.real_rating) - 2) / 36)
	var time_factor := 0.7 if age < 160 else clampf(pow(age, 1.15) / 1000, 1.0, cap)
	game.prequel_factor = maxf(1, 1 + (float(game.real_rating) - 6) / 20) * time_factor
	if game.dev_type != "new_expansion":
		return
	game.repetitiveness = base.repetitiveness
	game.base_game_sales = products[game.sequel_to].by_platform
	if not base.is_mmo and age > 360:
		game.expansion_divider = minf(4, pow(1 + (age - 360) / 240, 2))
	var points := 0.0
	for id: String in expansion_content:
		var amount := float(game.content_points.get(id, 0))
		points += amount
		expansion_content[id] += amount
	var shortage := float(game.price) / 4.99 * 50 - points
	game.expansion_factor = clampf(1 - shortage * 0.05, 0.1, 1.0)
	if expansion_count > 0:
		var most: float = expansion_content.values().max()
		var least: float = expansion_content.values().min()
		if most - least > 200 and least / most < 0.25:
			game.expansion_factor *= lerpf(1, 0.25, least / most / 0.25)
