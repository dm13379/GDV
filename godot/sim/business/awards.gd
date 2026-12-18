extends RefCounted

const Names = preload("res://sim/business/award_names.gd")
const GENRES = ["action", "adventure", "horror", "fighting", "simulation", "strategy", "rpg", "sandbox", "racing"]
const DEFAULT_SPEECH = [
	"Thank you for having me here, it is a great pleasure.",
	"I would like to thank every person that worked on the game, without them this would not be possible.",
	"You can expect even more great games from us, as we're just getting started!"
]
const LIMITS = [100, 120, 100]

var year: int
var month: int
var nominees: Array[Dictionary] = []
var player_game: Dictionary = {}
var last_speech: Array = []
var history: Array[Dictionary] = []
var participation: int
var _generated: int
var _max_scale: float
var _rng := RandomNumberGenerator.new()


func can_register() -> bool:
	return year >= 1998 and month >= 9 and month < 11 and player_game.is_empty()


func register(game: Dictionary, speech: Array = DEFAULT_SPEECH) -> bool:
	if not can_register() or game.year != year or game.review_rating < 8 or speech.size() != 3:
		return false
	for index in LIMITS.size():
		var line: String = speech[index]
		if line.strip_edges().is_empty() or line.length() > LIMITS[index]:
			return false
	last_speech = speech.duplicate()
	participation += 1
	player_game = game.duplicate()
	player_game.player = true
	nominees.append(player_game)
	_fill_category(game.genre)
	return true


func on_month(new_year: int, new_month: int, max_scale: float, rival_games: Array = []) -> Dictionary:
	if year == new_year and month == new_month:
		return {}
	year = new_year
	month = new_month
	_max_scale = max_scale
	if year < 1998:
		return {}
	if month == 9:
		_fill_ballot()
	if month != 12:
		return {}
	var latest: Dictionary[String, Dictionary] = {}
	for game: Dictionary in rival_games:
		if game.year == year:
			latest[game.company] = game
	for game: Dictionary in latest.values():
		nominees.append(game.duplicate())
	_fill_ballot()
	var result := _judge()
	history.append(result.duplicate(true))
	player_game = {}
	nominees.clear()
	return result


func _fill_ballot() -> void:
	_rng.seed = _generated
	var available := GENRES.duplicate()
	var categories: Array[String] = []
	for game in nominees:
		if game.genre not in categories:
			categories.append(game.genre)
			available.erase(game.genre)
	while categories.size() < 3:
		categories.append(available.pop_at(_rng.randi_range(0, available.size() - 1)))
	var prior := nominees.size()
	for genre in categories:
		_fill_category(genre)
	_generated += nominees.size() - prior


func _fill_category(genre: String) -> void:
	var companies := Names.RIVAL_RANDOM_NAME.duplicate()
	var prefixes := Names.GAME_NAME_GEN_FIRST.duplicate()
	var count := 0
	for game in nominees:
		if game.genre == genre:
			count += 1
		companies.erase(game.company)
		if game.has("prefix"):
			prefixes.erase(game.prefix)
	for slot in range(count, 3):
		var rating := _roll([15, 30, 20, 10, 5], [8, 8.6, 9.1, 9.5, 9.8, 10])
		var prefix: String = prefixes.pop_at(_rng.randi_range(0, prefixes.size() - 1))
		var suffix: String = Names.GAME_NAME_GEN_SECOND[_rng.randi_range(0, Names.GAME_NAME_GEN_SECOND.size() - 1)]
		var company: String = companies.pop_at(_rng.randi_range(0, companies.size() - 1))
		var scale := _roll([30, 20, 15, 10, 5], [0.5, 0.7, 0.8, 0.85, 0.9, 1])
		nominees.append({"name": prefix + " " + suffix, "prefix": prefix, "company": company,
			"genre": genre, "rating": rating, "scale": scale * _max_scale, "generated": true})


func _roll(weights: Array, bounds: Array) -> float:
	# 原版每个权重区间两端都包含，实际概率分子是 weight + 1。
	var index := 0
	var ticket := _rng.randi_range(1, 85)
	while ticket > weights[index] + 1:
		ticket -= weights[index] + 1
		index += 1
	return roundf(_rng.randf_range(bounds[index], bounds[index + 1]) * 100.0) / 100.0


static func goty_reputation(score: float) -> float:
	if score < 8.5:
		return -lerpf(1500.0, 500.0, clampf((8.5 - score) / 0.5, 0.0, 1.0))
	return lerpf(1000.0, 3000.0, clampf((score - 8.5) / 1.5, 0.0, 1.0))


func _judge() -> Dictionary:
	var best: Dictionary = {}
	var categories: Dictionary[String, Dictionary] = {}
	for game in nominees:
		game.score = game.rating * game.scale
		if best.is_empty() or game.score > best.score:
			best = game
		if not categories.has(game.genre) or game.score > categories[game.genre].score:
			categories[game.genre] = game
	var result := {"year": year, "goty": best, "categories": categories,
		"player_game": player_game, "player_reputation": 0.0, "rival_reputation": {},
		"outrage": best.get("player", false) and best.rating < 8.5}
	_credit(result, best, goty_reputation(best.score))
	for winner: Dictionary in categories.values():
		_credit(result, winner, lerpf(200.0, 1000.0, clampf((winner.score - 8.0) / 2.0, 0.0, 1.0)))
	if not player_game.is_empty():
		var order := categories.keys()
		order.erase(player_game.genre)
		for i in clampi(order.size() - 2, 1, 3):
			order.remove_at(_rng.randi_range(0, order.size() - 1))
		order.append(player_game.genre)
		result.announced_categories = order
		if best.get("player", false):
			result.speech = last_speech.duplicate()
			result.quote = last_speech[_rng.randi_range(1, 2)]
	return result


func _credit(result: Dictionary, winner: Dictionary, change: float) -> void:
	if winner.get("generated", false):
		return
	if winner.get("player", false):
		result.player_reputation += change
	else:
		var ledger: Dictionary = result.rival_reputation
		ledger[winner.company] = ledger.get(winner.company, 0.0) + change


func snapshot() -> Dictionary:
	return {"year": year, "month": month, "scale": _max_scale, "nominees": nominees,
		"game": player_game, "speech": last_speech, "history": history, "participation": participation,
		"generated": _generated, "rng": _rng.state}.duplicate(true)


func restore(data: Dictionary) -> void:
	var saved := data.duplicate(true)
	year = saved.year
	month = saved.month
	_max_scale = saved.scale
	nominees.assign(saved.nominees)
	player_game = saved.game
	last_speech = saved.speech
	history.assign(saved.history)
	participation = saved.participation
	_generated = saved.generated
	_rng.state = saved.rng
