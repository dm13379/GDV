extends RefCounted

const Catalog = preload("res://sim/development/catalog/registered.gd")
const Popularity = preload("res://sim/market/ads/popularity.gd")
const REACH := {"legit_reviews": 0.3, "reviewer_2": 2.0, "reviewer_3": 1.3, "reviewer_4": 0.7}
const DEMOS := [
	["试玩的效果并不令人满意。", ["还在制作中", "感谢反馈", "你是不是讨厌游戏？"], [10, 20, -30]],
	["目前还有些粗糙，希望正式版能有所改善。", ["当然会改善", "我们觉得这就是最终版", "无可奉告"], [10, -20, 0]],
	["即使尚未完工，游戏也很出色。", ["感谢反馈", "我们还没做完呢！"], [0, 10]]
]

var _active: Dictionary = {}
var _facts: Dictionary = {}
var _held := 0
var _demo_unlocked := false


func snapshot() -> Dictionary:
	return {"active": _active.duplicate(true), "facts": _facts.duplicate(true), "held": _held, "demo_unlocked": _demo_unlocked}


func restore(data: Dictionary) -> void:
	_active = data.active.duplicate(true)
	_facts = data.facts.duplicate(true)
	_held = data.held
	_demo_unlocked = data.demo_unlocked


func _question(id: String, description: String, answers: Array, scores: Array, fact: String = "") -> Dictionary:
	return {"topic": id, "description": description, "answers": answers, "scores": scores, "fact": fact}


func _focus(impact: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var aspects := impact.keys()
	aspects.sort_custom(func(a: String, b: String) -> bool: return impact[a] > impact[b])
	aspects.resize(3)
	var peak: float = impact[aspects[0]]
	var answers: Array[String] = []
	var scores: Array[float] = []
	while not aspects.is_empty():
		var aspect: String = aspects.pop_at(rng.randi_range(0, aspects.size() - 1))
		answers.append(aspect)
		scores.append(15.0 * maxf(0.0, (impact[aspect] - 1.0) / (peak - 1.0)))
	return _question("main_focus_question", "这款游戏最侧重哪个方面？", answers, scores)


func _sequel_options(project: Dictionary, previous: Dictionary, impact: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var aspects := impact.keys()
	aspects.sort_custom(func(a: String, b: String) -> bool: return impact[a] > impact[b])
	var groups: Dictionary = {}
	for aspect: String in aspects:
		if aspect == aspects.front() or impact[aspect] == 1 or aspect == aspects.back():
			groups[float(impact[aspect])] = aspect
	var available: Dictionary = {}
	var released: float = previous.release_date
	for feature: String in project.get("features", []):
		var task: Dictionary = Catalog.TASKS.get(feature, {})
		if not task.has("releaseDate") or task.get("taskID") != "game_task":
			continue
		if 1988 + floori(released / 240) >= task.releaseDate.year or ceili(fmod(released, 240) / 20) >= task.releaseDate.get("month", 1):
			continue
		for weight: float in groups:
			if groups[weight] in task.get("gameQuality", {}) or task.get("qualityContribution") == groups[weight]:
				if not available.has(weight):
					available[weight] = []
				available[weight].append(task.display)
				break
	if available.size() < 2:
		return {}
	var answers: Array[String] = []
	var scores: Array[float] = []
	for weight: float in groups:
		if available.has(weight):
			var options: Array = available[weight]
			answers.append(options[rng.randi_range(0, options.size() - 1)])
			scores.append(10.0 * weight)
	return _question("new_sequel_features_question", "续作将采用哪些新技术？", answers, scores)


func begin(project: Dictionary, reviewer: String, rng: RandomNumberGenerator, day: float = 0.0, projects: Dictionary = {}) -> Dictionary:
	var key := "%d:%s" % [project.id, reviewer]
	if key in _active:
		return current(project.id, reviewer)
	var candidates: Array[Dictionary] = []
	var price: float = project.get("price", 0)
	if price >= 24 and price >= _facts.get("highest_price", 0):
		candidates.append(_question("high_price", "为什么定价为 $%s？" % price, ["我们手头紧", "我们雇了更多人", "这是个大项目"], [-30, 0, 10], "highest_price"))
	if project.get("release_date", -1) < 0 and not _facts.has("dev_time"):
		candidates.append(_question("estimated_dev_time", "游戏什么时候发行？", ["还不清楚", "做完就发", "很快就知道了"], [-10, 0, 10], "dev_time"))
	var features: Array[String] = []
	for feature: String in project.get("engine_features", []):
		var task: Dictionary = Catalog.TASKS.get(feature, {})
		if task.get("canAskAbout", false) and task.has("releaseDate") and not _facts.has("feature:" + feature):
			var age: float = day - ((task.releaseDate.year - 1988) * 240 + (task.releaseDate.get("month", 1) - 1) * 20)
			if age >= 0 and age < 120:
				features.append(feature)
	if not features.is_empty():
		var feature := features[rng.randi_range(0, features.size() - 1)]
		candidates.append(_question("new_engine_feature_question", "首次采用 %s 有挑战吗？" % Catalog.TASKS[feature].display, ["我们能搞定", "当然", "完全没有"], [10, -10, 0], "feature:" + feature))
	var genre: String = project.genre
	var old_games: Array[Dictionary] = []
	var fresh := not _facts.has("genre:" + genre)
	for game: Dictionary in projects.values():
		if game.get("release_date", -1) < 0:
			continue
		if game.genre == genre:
			fresh = false
		var age: float = day - game.release_date
		if age > 1200 and age < 3600 and game.get("dev_type") in ["new_game", "new_mmo"] and not game.get("sequel_made", false):
			if not _facts.has("sequels") or game.id in _facts.sequels:
				old_games.append(game)
	if fresh:
		candidates.append(_question("new_genre_question", "首次开发 %s 游戏感觉如何？" % genre, ["有挑战", "很无聊", "很有趣"], [0, -10, 10], "genre:" + genre))
	if not old_games.is_empty():
		var old := old_games[rng.randi_range(0, old_games.size() - 1)]
		var sequel := _question("new_sequel_question", "还会推出《%s》的续集吗？" % old.name, ["敬请期待", "从未打算做续集", "无可奉告"], [5, 0, -5], "sequels")
		sequel.game = old.id
		candidates.append(sequel)
	var impact: Dictionary = Catalog.GENRES[genre].scoreImpact
	if projects.has(project.get("sequel_to")):
		var tech := _sequel_options(project, projects[project.sequel_to], impact, rng)
		if not tech.is_empty():
			candidates.append(tech)
	candidates.append({"topic": "main_focus_question"})
	var fit: float = Catalog.THEMES[project.theme]["match"][genre]
	candidates.append(_question("genre_theme_match_question", "%s 与 %s 搭配如何？" % [project.theme, genre], ["会非常有趣", "让玩家判断"], [(fit - 1) * 50, 0]))
	var topics: Array[Dictionary] = []
	for i in mini(3, candidates.size()):
		var q: Dictionary = candidates.pop_at(rng.randi_range(0, candidates.size() - 1))
		topics.append(_focus(impact, rng) if q.topic == "main_focus_question" else q)
	if project.get("hype_counter", 0) < 4:
		topics.append(_question("hype_counter_question", "还有什么想对玩家说的？", ["不做虚假承诺", "会是一次精彩的旅程"], [0, 15]))
	_active[key] = {"topics": topics, "score": 0, "multiplier": 1, "demo": false, "start": true}
	return current(project.id, reviewer)


func current(project_id: int, reviewer: String) -> Dictionary:
	var state: Dictionary = _active.get("%d:%s" % [project_id, reviewer], {})
	if state.is_empty():
		return {}
	var q: Dictionary = state.topics[0]
	return {"type": "interview_question", "project_id": project_id, "reviewer": reviewer,
		"topic": q.topic, "description": q.description, "answers": q.answers.duplicate(),
		"can_assign": state.start and not state.demo,
		"can_play": state.start and _demo_unlocked and not state.demo, "reputation_gain": 0.0}


func offer_demo(project_id: int, reviewer: String) -> bool:
	if not current(project_id, reviewer).get("can_play", false):
		return false
	_active["%d:%s" % [project_id, reviewer]].demo = true
	return true


func _hype(project: Dictionary, state: Dictionary, rng: RandomNumberGenerator) -> void:
	if project.get("hype_counter", 0) < 4:
		project.hype_counter = project.get("hype_counter", 0) + 1
		state.multiplier = rng.randi_range(4, 6)


func manager_score(project: Dictionary, reviewer: String, manager: Dictionary) -> float:
	var state: Dictionary = _active["%d:%s" % [project.id, reviewer]]
	var ceiling := 0.0
	for q: Dictionary in state.topics:
		ceiling += maxf(0.0, q.scores.max())
	var score: float = manager.attributes.charisma * 2.5 + manager.skills.management * 0.2
	var days: float = project.get("involvement", {}).get(manager.id, 0)
	if days < 14:
		score -= (14 - days) * 5
	else:
		var duration: float = project.get("days_worked", days)
		var efficiency := 1.0
		if duration > days:
			efficiency = minf(1.0, 0.5 + days / (duration - days) * (1.0 + days / duration))
		score += days * 2 * efficiency
	return maxf(5, minf(score, ceiling))


func assign_manager(project: Dictionary, reviewer: String, manager: Dictionary, reputation: float, day: float, rng: RandomNumberGenerator, bribe_count: int = 0, last_bribe: float = 0.0, always_hype: bool = false) -> Dictionary:
	if manager.role != "manager" or not current(project.id, reviewer).get("can_assign", false):
		return {}
	var state: Dictionary = _active["%d:%s" % [project.id, reviewer]]
	state.score = roundi(manager_score(project, reviewer, manager))
	if always_hype:
		_hype(project, state, rng)
	if _demo_unlocked and project.get("stage") == 3:
		var rating: float = project.get("demo_rating", project.get("rating", project.get("score", 0.0)))
		state.score = roundi(state.score + rating * 15)
	return _finish(project, reviewer, reputation, day, bribe_count, last_bribe, not manager.player, true)


func answer(project: Dictionary, reviewer: String, choice: int, reputation: float, day: float, rng: RandomNumberGenerator, bribe_count: int = 0, last_bribe: float = 0.0, has_employee: bool = false) -> Dictionary:
	var key := "%d:%s" % [project.id, reviewer]
	var state: Dictionary = _active.get(key, {})
	if state.is_empty() or choice < 0 or choice >= state.topics[0].answers.size():
		return {}
	state.start = false
	var q: Dictionary = state.topics.pop_front()
	if q.topic == "hype_counter_question" and choice == 1:
		_hype(project, state, rng)
	state.score = roundi(state.score + q.scores[choice])
	if q.fact == "sequels":
		if not _facts.has("sequels"):
			_facts.sequels = {}
		_facts.sequels[q.game] = true
	elif not q.fact.is_empty():
		_facts[q.fact] = project.price if q.fact == "highest_price" else true
	if state.topics.is_empty() and state.demo:
		state.demo = false
		var rating: float = project.get("demo_rating", project.get("rating", project.get("score", 0.0)))
		state.score = roundi(state.score + rating * 15)
		var demo: Array = DEMOS[clampi(ceili(rating * 0.3) - 1, 0, 2)]
		state.topics.append(_question("hands_on", demo[0], demo[1], demo[2]))
	if not state.topics.is_empty():
		return current(project.id, reviewer)
	return _finish(project, reviewer, reputation, day, bribe_count, last_bribe, has_employee, false)


func _finish(project: Dictionary, reviewer: String, reputation: float, day: float, bribe_count: int, last_bribe: float, has_employee: bool, managed: bool) -> Dictionary:
	var key := "%d:%s" % [project.id, reviewer]
	var state: Dictionary = _active[key]
	_active.erase(key)
	# 原版经理代答在 finishInterview 和 startManagerInterview 各计一次。
	var count := 2 if managed else 1
	_held += count
	project.interviews_held = project.get("interviews_held", 0) + count
	var unlocked := not _demo_unlocked and _held >= 4 and has_employee
	_demo_unlocked = _demo_unlocked or unlocked
	var loss := maxf(0, bribe_count * 30 - (day - last_bribe) * 2)
	var base := ceili(maxf(5, state.score * REACH[reviewer] - loss))
	var gain := Popularity.gain(project, base * 3 * state.multiplier, reputation + base * 0.5, day)
	return {"type": "interview_finished", "project_id": project.id, "reviewer": reviewer,
		"score": state.score, "reputation_gain": base * 0.5, "popularity_gain": gain,
		"demo_unlocked": unlocked, "managed": managed}
