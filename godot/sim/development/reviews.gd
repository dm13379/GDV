extends RefCounted

const Catalog = preload("res://sim/development/catalog/registered.gd")
const Engines = preload("res://sim/development/engines/catalog.gd")
const ASPECTS := ["graphics", "sound", "gameplay", "story", "dialogue", "world_design"]
const ISSUES := {
	"p0": {"chance": 0.4, "impact": 0.1, "power": 2.0, "loss": 0.5},
	"p1": {"chance": 0.35, "impact": 0.05, "power": 1.5, "loss": 0.3},
	"p2": {"chance": 0.3, "impact": 0.01, "power": 1.1, "loss": 0.1},
}
const MEDIA := {
	"legit_reviews": {"name": "Legit Reviews", "popularity": 0.3},
	"reviewer_2": {"name": "GamesBomb", "popularity": 2.0},
	"reviewer_3": {"name": "IGM", "popularity": 1.3},
	"reviewer_4": {"name": "Gaming Nexus", "popularity": 0.7},
}

var _highest: Dictionary = {}
var _adaptive: Dictionary = {}
var _features: Dictionary = {}
var _matches: Dictionary = {}
var _impacts: Dictionary = {}


func setup(settings: Dictionary, rng: RandomNumberGenerator) -> void:
	_matches.clear()
	_impacts.clear()
	if settings.get("randomize_genre_theme", false):
		for theme: String in Catalog.THEMES:
			_matches[theme] = _permutation(Catalog.THEMES[theme].match, rng)
	if settings.get("randomize_genre_quality", false):
		for genre: String in Catalog.GENRES:
			_impacts[genre] = _permutation(Catalog.GENRES[genre].scoreImpact, rng)


static func _permutation(table: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var keys := table.keys()
	var values := table.values()
	var result := {}
	while not keys.is_empty():
		var key: String = keys.pop_at(rng.randi_range(0, keys.size() - 1))
		result[key] = values.pop_at(rng.randi_range(0, values.size() - 1))
	return result


func theme_match(theme: String, genre: String) -> float:
	return _matches.get(theme, Catalog.THEMES[theme].match)[genre]


func impact(genre: String) -> Dictionary:
	return _impacts.get(genre, Catalog.GENRES[genre].scoreImpact)


func snapshot() -> Dictionary:
	return {"highest": _highest, "adaptive": _adaptive, "features": _features,
		"matches": _matches, "impacts": _impacts}.duplicate(true)


func restore(data: Dictionary) -> void:
	_highest = data.highest.duplicate(true)
	_adaptive = data.adaptive.duplicate(true)
	_features = data.features.duplicate(true)
	_matches = data.matches.duplicate(true)
	_impacts = data.impacts.duplicate(true)


func record_release(game: Dictionary) -> void:
	var new_record := false
	var standard: Dictionary = game.verdict.standard
	var scale: float = game.scale
	for aspect: String in ASPECTS:
		var contribution := float(game.employee_quality.get(aspect, 0)) + float(game.feature_quality.get(aspect, 0))
		var level := float(game.quality.get(aspect, 0)) - contribution + contribution / scale
		if level > _highest.get(aspect, 0):
			_highest[aspect] = level
			if level > standard.get(aspect, 0):
				new_record = true
	for aspect: String in ASPECTS:
		var base := float(standard.get(aspect, 0))
		var current := float(_adaptive.get(aspect, 0))
		var best := float(_highest.get(aspect, 0))
		if new_record:
			var start := maxf(base, current)
			var increase := minf(0.6 * (best - start), 10.0 * scale)
			_adaptive[aspect] = maxf(base, start + increase) if best > base else best
		else:
			_adaptive[aspect] = maxf(base, current - minf(absf(best - current), 20.0 * scale))
	if new_record:
		_features.clear()
	for id: String in game.features:
		if not game.quality_by_tasks.has(id):
			continue
		var task: Dictionary = game.quality_by_tasks[id]
		var levels: Dictionary = _features.get_or_add(id, {})
		for aspect: String in ASPECTS:
			if task.employee.has(aspect) or task.feature.has(aspect):
				var value := (float(task.employee.get(aspect, 0)) + float(task.feature.get(aspect, 0))) / scale
				levels[aspect] = move_toward(levels.get(aspect, value), value, 4.0)


static func annual_features(game: Dictionary) -> Array:
	var latest: int = Catalog.STANDARDS.keys().min()
	for year: int in Catalog.STANDARDS:
		if year <= game.year and year > latest:
			latest = year
	return Catalog.STANDARDS[latest][game.dev_type]


func _standard(game: Dictionary, included: Dictionary) -> Dictionary:
	var categories := {}
	for id: String in included:
		var data: Dictionary = Catalog.TASKS.get(id, Engines.FEATURES.get(id, {}))
		if data.has("optionCategory"):
			categories[data.optionCategory] = true
	var standard := {}
	var fraction := clampf((float(game.year) - 1993.0 + float(game.get("day_of_year", 0)) / 240.0) / 13.0, 0.0, 1.0)
	for id: String in annual_features(game):
		var data: Dictionary = Catalog.TASKS.get(id, Engines.FEATURES.get(id))
		var metadata: Dictionary = Catalog.ENGINE_STANDARDS.get(id, data)
		if metadata.get("optionalForStandard", true) and not included.has(id):
			if not categories.has(data.get("optionCategory")):
				continue
		var quality: Dictionary = data.get("gameQuality", {})
		if id == "game_global_illumination" and game.year <= 2018:
			quality = {"graphics": 10}
		for aspect: String in quality:
			var amount := float(quality[aspect]) * float(metadata.get("standardQualityMultiplier", 1.0))
			var level := float(_features.get(id, {}).get(aspect, 0))
			standard[aspect] = float(standard.get(aspect, 0)) + maxf(amount, level)
		var knowledge: Dictionary = data.get("knowledgeContribution", {})
		for entry: Dictionary in knowledge.get(game.genre, {}).get(game.theme, []):
			var aspect: String = data.qualityContribution
			var points := float(entry.amount) * float(data.workAmount) * 300.0 * fraction
			standard[aspect] = float(standard.get(aspect, 0)) + points
	return standard


static func _penalty(game: Dictionary, included: Dictionary) -> float:
	var amount := 0.0
	if game.dev_type != "new_expansion":
		if game.scale > 10 and not included.has("mocap"):
			amount += 0.1
		if game.dev_type != "new_mmo":
			if game.scale > 5 and not included.has("save_game"):
				amount += 0.1
			if game.scale > 6 and game.year >= 1989 and not included.has("selectable_difficulty"):
				if game.genre in ["strategy", "rpg", "action", "sandbox"]:
					amount += 0.015
	for id: String in ["joystick", "racing_wheel"]:
		var input: Dictionary = Engines.FEATURES[id]
		if included.has(id) or not input.applicableGenrePenalty.get(game.genre, {}).get(game.theme, false):
			continue
		if id == "joystick":
			if game.year >= input.penaltyYear:
				amount += input.penalty
		elif game.year >= input.penaltyYear[game.genre][game.theme]:
			amount += input.penaltySize[game.genre][game.theme]
	return amount


func evaluate(game: Dictionary, issue_multiplier: float = 1.0) -> Dictionary:
	var included: Dictionary = game.features.duplicate()
	included.merge(game.engine_features)
	var standard := _standard(game, included)
	var weights := impact(game.genre)
	var aspects := {}
	var score := 0.0
	var divisor := 0.0
	var worst := INF
	var best := -INF
	var worst_weight := 0.0
	var distance := -INF
	for id: String in ASPECTS:
		var desired := float(standard.get(id, 0)) * float(game.scale)
		if desired <= 0.0 or not game.quality.has(id):
			continue
		var weight: float = weights[id]
		var ratio := minf(1.1, float(game.quality[id]) / desired)
		var points := ratio * weight
		distance = maxf(distance, 1.0 - ratio)
		aspects[id] = points
		score += points
		divisor += weight
		if points < worst:
			worst = points
			worst_weight = weight
		best = maxf(best, points)
	score = score / divisor if divisor > 0 else 0.0
	if best - worst > 0.15:
		score = lerpf(score, worst, 0.15 * pow(worst_weight, 1.5 if worst_weight > 1 else 1.0))
	var issues := 1.0
	var opinion_loss := 0.0
	for id: String in ISSUES:
		var rule: Dictionary = ISSUES[id]
		var hidden := int(game.hidden_issues.get(id, 0))
		var count := int(game.issues.get(id, 0)) - hidden + roundi(hidden * float(rule.chance))
		if count > 0:
			issues += maxf(pow(count * float(rule.impact), rule.power), rule.impact)
			opinion_loss += count * float(rule.loss)
	score /= maxf(1.0, issues * issue_multiplier)
	# 原版对负数插值，不将系数截断到 [0, 1]。
	var performance := -5 + roundi(float(game.performance) * 10.0)
	if performance < 0:
		score *= lerpf(1.0, 0.5, performance / 5.0)
	included.merge(game.get("base_features", {}))
	score -= _penalty(game, included)
	score = minf(10.0, score + float(Catalog.THEMES[game.theme].reviewAffector[game.genre]))
	return {
		"score": score, "rating": clampf(score * 10.0, 1.0, 10.0), "standard": standard,
		"distance": distance, "below": distance > 0, "opinion_loss": opinion_loss, "aspects": aspects,
		"weights": weights, "theme_match": theme_match(game.theme, game.genre),
	}


static func individual(verdict: Dictionary, rng: RandomNumberGenerator, bribe_boost: float = 0.0) -> float:
	var rating := (float(verdict.score) + bribe_boost) * 10.0
	var spread := -3.0 * maxf(0.0, 1.0 - rating / 10.0) + maxf(0.0, rating - 10.0)
	var rolled := ceilf(rng.randf() * spread / 0.2) * 0.2
	var final_rating := roundf(clampf(rating + rolled, 1.0, 10.0) * 10.0) / 10.0
	return minf(9.0, final_rating) if verdict.distance >= 0.15 and verdict.below else final_rating


static func _remarks(game: Dictionary) -> Array[String]:
	var result: Array[String] = []
	var weakest := ""
	var threshold := 0.4
	for aspect: String in game.verdict.aspects:
		if game.verdict.weights[aspect] > 1 and game.verdict.aspects[aspect] < threshold:
			threshold = game.verdict.aspects[aspect]
			weakest = aspect
	if not weakest.is_empty():
		result.append(String(TranslationServer.translate("LOW_CONTRIBUTING_ASPECT_3")).replace("ASPECT", weakest.replace("_", " ")))
	var affinity: float = game.verdict.theme_match
	var key := "BAD_THEME_GENRE_MATCH_1"
	if affinity >= 1.25:
		key = "GREAT_THEME_GENRE_MATCH_1"
	elif affinity >= 1.1:
		key = "GOOD_THEME_GENRE_MATCH_1"
	elif affinity == 1.0:
		key = "AVERAGE_THEME_GENRE_MATCH_1"
	result.append(String(TranslationServer.translate(key)).replace("GENRE", Catalog.GENRES[game.genre].display).replace("THEME", Catalog.THEMES[game.theme].display))
	return result


static func _opinion(game: Dictionary, rating: float, reputation: float) -> float:
	var reduction := clampf((reputation - 10000.0) / 40000.0, 0.0, 1.0)
	var gain := 20.0 - 10.0 * reduction
	var quality := lerpf(game.real_rating, rating, 0.25)
	var drm_mult := 1.0
	if quality <= 1:
		gain = -10.0 * (1.0 + reduction)
	elif quality <= 5:
		var loss := (5.0 - quality) / 4.0
		gain = -10.0 * loss
		drm_mult += 2.0 * loss
	elif quality <= 8:
		var fraction := (quality - 5.0) / 3.0
		gain *= fraction
		drm_mult += 2.0 * (1.0 - fraction)
	return floorf(gain * 10.0 + 0.5) / 10.0 - 3.0 * float(game.drm_value) * drm_mult


static func publish(game: Dictionary, rng: RandomNumberGenerator, max_scale: float, reputation: float = 0.0) -> Dictionary:
	var reports: Array = game.get_or_add("reviews", [])
	var available := MEDIA.keys()
	for report: Dictionary in reports:
		available.erase(report.reviewer)
	if available.is_empty():
		return {}
	var id: String = available[rng.randi_range(0, available.size() - 1)]
	var rating := individual(game.verdict, rng, game.get("bribe_boosts", {}).get(id, 0.0))
	var gain := pow(rating * 5.0, 2.0) * (0.55 + float(game.scale) / max_scale * 0.45)
	var report := {"reviewer": id, "rating": rating, "popularity": gain * (1.0 + float(MEDIA[id].popularity))}
	var delta := (float(game.real_rating) + rating) * 0.5 - 3.0
	var change := 0.0
	if delta != 0:
		var normalized := delta / (7.0 if delta > 0 else 3.0)
		change = (normalized + rng.randf_range(-0.16, 0.16)) * 1500.0
		if game.get("contractor"):
			change *= 0.1
	report.reputation_delta = floorf(change + 0.5) * float(game.review_multiplier)
	report.opinion_delta = _opinion(game, rating, reputation)
	report.remarks = _remarks(game)
	reports.append(report)
	return report
