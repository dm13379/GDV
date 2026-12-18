extends RefCounted

# Ordered by repair priority. Values come from project/issues_types.lua.
const ISSUES := {
	"p0": {"generate": 12, "discover": 40, "min_time": 1.0, "max_time": 2.0},
	"p1": {"generate": 10, "discover": 35, "min_time": 0.5, "max_time": 1.0},
	"p2": {"generate": 15, "discover": 30, "min_time": 0.1, "max_time": 0.5},
}
const COUNTS := {"p0": 0, "p1": 0, "p2": 0}


func start(game: Dictionary, tasks: Array) -> void:
	game.stage = 1
	game.ready = false
	game.finished = false
	game.required_work = 0
	game.finished_work = 0
	game.tasks = []
	game.issues = COUNTS.duplicate()
	game.hidden_issues = COUNTS.duplicate()
	game.quality_by_tasks = {}
	game.knowledge_quality = {}
	game.content_points = {}
	game.get_or_add("quality", {})
	game.get_or_add("features", {})
	game.get_or_add("employee_quality", {})
	game.get_or_add("feature_quality", {})
	for data: Dictionary in tasks:
		var priority := float(game.get("priorities", {}).get(data.category, 1.0))
		var base := float(data.workAmount) * float(game.scale) * priority
		var difficulty := 0.5 + float(game.get("platform_difficulty", 0.0))
		var extra := ceili(base * difficulty * float(data.get("platformWorkAffector", 1.0)))
		var required := ceili((base + extra) * (1.15 if game.get("subgenre") else 1.0))
		var stage := int(data.get("stage", 1))
		game.quality_by_tasks[data.id] = {"employee": {}, "feature": {}}
		_append_task(game, data, stage, required, extra, priority)
		if stage == 2:
			var polish := ceili(required * 0.6)
			_append_task(game, data, 3, polish, polish, priority)
	_update_stage(game)


func _append_task(game: Dictionary, data: Dictionary, stage: int, required: int, extra: int, priority: float) -> void:
	game.required_work += required
	game.tasks.append({
		"data": data, "stage": stage, "required": required, "done": 0,
		"platform_factor": 1.0 + float(extra) / required, "priority": priority,
		"knowledge": 0.0, "remaining": 0.0, "delay": 0.0, "assignee": null,
		"hidden": COUNTS.duplicate(), "known": COUNTS.duplicate(),
		"discovered": COUNTS.duplicate(), "fixing": "", "complete": false,
	})


func _update_stage(game: Dictionary) -> void:
	var first := 4
	game.ready = true
	for task: Dictionary in game.tasks:
		if not task.complete:
			first = mini(first, task.stage)
			if task.stage <= 2 and task.done < task.required:
				game.ready = false
	game.stage = mini(first, 3)
	game.finished = first == 4


func _assignment(game: Dictionary, worker: Dictionary) -> Dictionary:
	var available: Dictionary = {}
	for task: Dictionary in game.tasks:
		if task.stage != game.stage or task.complete:
			continue
		if task.assignee == worker.get("id", 0):
			return task
		if not available.is_empty() or task.assignee != null:
			continue
		var data: Dictionary = task.data
		if worker.skills.get(data.workField, 0) >= data.get("minimumLevel", 0):
			available = task
	return available


func current_skill(game: Dictionary, worker: Dictionary) -> String:
	var task := _assignment(game, worker)
	return "" if task.is_empty() else task.data.workField


func work(game: Dictionary, worker: Dictionary, amount: float, rng: RandomNumberGenerator) -> void:
	var task := _assignment(game, worker)
	if task.is_empty():
		return
	if task.assignee == null:
		task.assignee = worker.get("id", 0)
		task.delay = 0.33
	task.delay -= worker.get("delta", 0.33)
	if task.delay > 0.0:
		return
	var data: Dictionary = task.data
	var speed := 1.0 + (float(game.get("ease_of_use", 40)) - 40.0) * 0.005
	speed *= float(game.get("development_speed", 1.0))
	if data.has("specBoost") and data.specBoost.id == worker.get("specialization"):
		speed *= float(data.specBoost.boost)
	var points := amount * speed
	if data.get("multipleEmployees", false):
		points += amount * float(worker.get("team_skill_boost", 0.0))
	var before := int(task.done)
	# The first quantum costs zero on a newly assigned task. Subsequent ones cost one.
	while points > 0.0:
		if points < task.remaining:
			task.remaining -= points
			break
		points -= task.remaining
		task.remaining = 1.0
		if task.done < task.required:
			task.done += 1
			game.finished_work += 1
		elif not _repair(game, task, rng):
			break
	var gained := int(task.done) - before
	if gained > 0:
		_contribute(game, task, worker, gained)
		if task.stage != 3 and not data.get("noIssues", false) and data.has("issues"):
			_generate_and_detect(game, task, worker, gained, rng)
	if task.done == task.required:
		if _first_known(task).is_empty():
			task.complete = true
			if task.stage != 3:
				game.features[data.id] = true
				var scaler := float(game.scale) * float(task.priority)
				for id: String in data.get("gameQuality", {}):
					add_quality_point(game, id, data.gameQuality[id] * scaler, false, data.id)
				for id: String in data.get("contentPoints", {}):
					_add(game.content_points, id, data.contentPoints[id] * scaler)
		_update_stage(game)


func _add(values: Dictionary, key: String, amount: float) -> void:
	values[key] = values.get(key, 0.0) + amount


func add_quality_point(game: Dictionary, id: String, amount: float, from_employee: bool, task_id: String = "") -> void:
	_add(game.get_or_add("quality", {}), id, amount)
	var employee: Dictionary = game.get_or_add("employee_quality", {})
	var feature: Dictionary = game.get_or_add("feature_quality", {})
	_add(employee if from_employee else feature, id, amount)
	if not task_id.is_empty():
		var tasks: Dictionary = game.get_or_add("quality_by_tasks", {})
		var task: Dictionary = tasks.get_or_add(task_id, {"employee": {}, "feature": {}})
		_add(task.employee if from_employee else task.feature, id, amount)


func _contribute(game: Dictionary, task: Dictionary, worker: Dictionary, gained: int) -> void:
	var data: Dictionary = task.data
	if not data.has("qualityContribution"):
		return
	var id: String = data.qualityContribution
	var knowledge: Dictionary = worker.get("team_knowledge", {})
	var totals: Dictionary = game.knowledge_quality.get_or_add(id, {})
	var previous := float(task.knowledge)
	if data.has("directKnowledgeContribution"):
		var direct: Dictionary = data.directKnowledgeContribution
		var bonus := float(knowledge.get(direct.knowledge, 0)) * float(direct.multiplier)
		_add(totals, direct.knowledge, bonus)
		task.knowledge = minf(50.0 * game.scale, previous + bonus)
	# game/task.lua records genre knowledge separately from the capped direct bonus.
	var genres: Dictionary = data.get("knowledgeContribution", {})
	var themes: Dictionary = genres.get(game.get("genre"), {})
	for item: Dictionary in themes.get(game.get("theme"), []):
		_add(totals, item.id, knowledge.get(item.id, 0) * item.amount)
	var skill := float(worker.skills.get(data.workField, 0))
	var increase := skill * 0.003 / float(task.platform_factor) + (float(task.knowledge) - previous)
	add_quality_point(game, id, gained * increase, true, data.id)


func _generate_and_detect(game: Dictionary, task: Dictionary, worker: Dictionary, gained: int, rng: RandomNumberGenerator) -> void:
	var kinds: Array = task.data.issues
	for i in gained:
		var kind: String = kinds[rng.randi_range(0, kinds.size() - 1)]
		if rng.randf_range(1.0, 100.0) <= ISSUES[kind].generate * worker.get("issue_generation", 1.0):
			task.hidden[kind] += 1
			game.issues[kind] += 1
			game.hidden_issues[kind] += 1
	# issues:attemptDetectIssue returns after the first attempt for the whole batch.
	var possible: Array[String] = []
	for kind: String in ISSUES:
		if task.hidden[kind] > 0:
			possible.append(kind)
	if possible.is_empty():
		return
	var candidate := possible[rng.randi_range(0, possible.size() - 1)]
	var chance := float(ISSUES[candidate].discover) * float(worker.get("issue_detection", 1.0))
	var excess := int(task.discovered[candidate]) - roundi(10.0 * game.scale)
	if excess > 0:
		chance = maxf(chance - pow(excess, 1.0 + 0.005 * excess) * 0.5, 3.0)
	if rng.randi_range(1, 100) <= chance:
		task.hidden[candidate] -= 1
		game.hidden_issues[candidate] -= 1
		task.known[candidate] += 1
		task.discovered[candidate] += 1


func _first_known(task: Dictionary) -> String:
	for kind: String in ISSUES:
		if task.known[kind] > 0:
			return kind
	return ""


func _repair(game: Dictionary, task: Dictionary, rng: RandomNumberGenerator) -> bool:
	if task.fixing != "":
		task.known[task.fixing] -= 1
		game.issues[task.fixing] -= 1
	task.fixing = _first_known(task)
	if task.fixing == "":
		return false
	var rule: Dictionary = ISSUES[task.fixing]
	task.remaining = rng.randf_range(rule.min_time, rule.max_time)
	return true
