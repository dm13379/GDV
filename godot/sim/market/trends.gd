extends RefCounted

signal popup_requested(title: String)
signal trend_changed(category: String, id: String, started: bool)

# 随机下标按原始注册顺序选取，内容目录按名称排序。
const THEME_ORDER := [
	"military", "government", "undercover", "medieval", "scifi", "fantasy",
	"hospital", "wilderness", "postapoc", "urban", "worldwar", "gamedev",
	"cyberpunk", "steampunk", "ancient", "bizarre", "casino",
]
const GENRE_ORDER := [
	"action", "adventure", "horror", "fighting", "simulation", "strategy",
	"rpg", "sandbox", "racing",
]

var themes: Dictionary[String, int] = {}
var genres: Dictionary[String, int] = {}
var first_trend_shown := false
var locked := false
var draw: Callable


func on_month(games: Array[Dictionary], rival_count: int, rng: RandomNumberGenerator) -> void:
	if locked:
		return
	var limit := 2 * (rival_count + 1)
	var theme_options := _advance("theme", themes, THEME_ORDER, games, limit)
	var genre_options := _advance("genre", genres, GENRE_ORDER, games, limit)
	if not _start("theme", themes, theme_options, rng):
		_start("genre", genres, genre_options, rng)


func _advance(category: String, active: Dictionary[String, int], order: Array,
		games: Array[Dictionary], limit: int) -> Array[String]:
	var options: Array[String] = []
	var counts: Dictionary[String, int] = {}
	for game: Dictionary in games:
		var id: String = game[category]
		counts[id] = counts.get(id, 0) + 1
	# 本月到期的趋势须等到下个月才能再次入选。
	for id: String in order:
		if not active.has(id) and counts.get(id, 0) < limit:
			options.append(id)
	for id: String in active.keys():
		active[id] -= 1
		if active[id] <= 0:
			active.erase(id)
			trend_changed.emit(category, id, false)
	return options


func _roll(rng: RandomNumberGenerator, low: int, high: int) -> int:
	var generated := rng.randi_range(low, high)
	return draw.call(low, high, generated) if draw.is_valid() else generated


func _start(category: String, active: Dictionary[String, int], options: Array[String],
		rng: RandomNumberGenerator) -> bool:
	if options.is_empty() or active.size() >= 2 or _roll(rng, 1, 100) > 30:
		return false
	var id := options[_roll(rng, 1, options.size()) - 1]
	active[id] = _roll(rng, 15, 36)
	if not first_trend_shown:
		first_trend_shown = true
		popup_requested.emit("New Trend")
	trend_changed.emit(category, id, true)
	return true


func contribution(game: Dictionary) -> float:
	var bonus := 1.0 + maxf(0.0, game.rating - 7.0) / 3.0 * 0.25
	return (bonus if themes.has(game.theme) else 1.0) * (bonus if genres.has(game.genre) else 1.0)


func snapshot() -> Dictionary:
	return {"themes": themes.duplicate(), "genres": genres.duplicate(),
		"first_trend_shown": first_trend_shown, "locked": locked}


func restore(data: Dictionary) -> void:
	themes.assign(data.themes)
	genres.assign(data.genres)
	first_trend_shown = data.first_trend_shown
	locked = data.locked
