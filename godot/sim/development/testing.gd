extends RefCounted

const Progress = preload("res://sim/development/progress.gd")
const Popularity = preload("res://sim/market/ads/popularity.gd")
const Calendar = preload("res://sim/calendar.gd")
const Release = preload("res://sim/development/release.gd")

signal completed(game: Dictionary, kind: String)
var jobs: Dictionary = {}
var day := 0


func snapshot() -> Dictionary:
	return {"jobs": jobs.duplicate(true), "day": day}


func restore(data: Dictionary) -> void:
	jobs = data.jobs.duplicate(true)
	day = data.day


func occupied(id: int) -> bool:
	for group: Dictionary in jobs.values():
		for job: Dictionary in group.values():
			if job.workers.has(id):
				return true
	return false


func cost(game: Dictionary) -> int:
	var duration := 4.0 + 3.0 * float(game.scale)
	return 500 * roundi((3000.0 + 1000.0 * duration) * (1.0 + 0.5 * (game.scale - 1.0)) / 500.0)


func start(dev, game: Dictionary, kind: String, team: int = 0) -> bool:
	if game.is_empty() or not game.has("tasks") or game.get("off_market", false):
		return false
	var group: Dictionary = jobs.get(game.id, {})
	if group.has(kind) and kind != "test":
		return false
	var job: Dictionary = group.get(kind, {"kind": kind, "work": 0.0, "required": 0.0,
		"fixed": 0, "workers": {}, "counts": Progress.COUNTS.duplicate()})
	var released: bool = dev.released.has(game.id)
	if team == 0 or (kind == "test" and not released):
		team = game.team
	match kind:
		"qa":
			if released:
				return false
			var fee := cost(game)
			if game.get("contractor") or game.get("publisher"):
				game.contractor_funding = game.get("contractor_funding", 0) + fee
			else:
				if dev.finance.funds < fee:
					return false
				dev.finance.post(-fee, "game_projects")
			game.cost += fee
			game.qa_sessions = game.get("qa_sessions", 0) + 1
			job.required = 4.0 + 3.0 * game.scale
			job.end_time = dev.clock.time + job.required
		"patch", "test":
			job.indices = []
			job.pending = {}
			for index in game.tasks.size():
				var task: Dictionary = game.tasks[index]
				if task.stage != 2:
					continue
				job.indices.append(index)
				job.pending[index] = Progress.COUNTS.duplicate()
				if kind == "patch":
					for issue: String in Progress.ISSUES:
						job.required += task.known[issue]
			if job.indices.is_empty():
				return false
			if kind == "patch" and (job.required == 0 or (not released and team == game.team)):
				return false
		"demo":
			if game.dev_type != "new_game" or not game.announced or game.stage != 3 or game.has("demo_rating") or released:
				return false
			job.required = 150.0 + 50.0 * game.scale
		_:
			return false
	if kind != "qa":
		var before: int = job.workers.size()
		var best := -1
		var engineer := -1
		for person in dev.staff.employees.values():
			if not dev.staff.can_research(person.id) or occupied(person.id) or dev.research.active.has(person.id):
				continue
			if kind == "demo":
				var level := int(person.skills.get("software", 0))
				if level > best:
					best = level
					engineer = person.id
			elif person.team == team:
				if kind == "test":
					job.workers[person.id] = {"remaining": dev.rng.randf_range(0.5, 0.75), "sessions": 60}
					job.required += 60
				else:
					job.workers[person.id] = {"remaining": 0.0, "index": -1}
		if engineer >= 0:
			job.workers[engineer] = {"remaining": 0.0}
		if job.workers.size() == before:
			return false
	group[kind] = job
	jobs[game.id] = group
	return true


func cancel(game: Dictionary, kind: String = "") -> void:
	if not jobs.has(game.id):
		return
	jobs[game.id].erase(kind)
	if kind.is_empty() or jobs[game.id].is_empty():
		jobs.erase(game.id)


func _discover(game: Dictionary, task: Dictionary, job: Dictionary, rng: RandomNumberGenerator, detection: float) -> void:
	var possible: Array[String] = []
	var total := 0
	for kind: String in Progress.ISSUES:
		if task.hidden[kind] > 0:
			total += task.hidden[kind]
			possible.append(kind)
	if total == 0:
		return
	var issue := possible[rng.randi_range(0, possible.size() - 1)]
	var chance := clampf(total / 100.0, 10.0, 85.0)
	if job.kind == "test":
		chance = Progress.ISSUES[issue].discover * detection
		var excess := int(task.discovered[issue]) - roundi(10.0 * game.scale)
		if excess > 0:
			chance = maxf(chance - pow(excess, 1.0 + 0.005 * excess) * 0.5, 3.0)
	if rng.randi_range(1, 100) <= chance:
		task.hidden[issue] -= 1
		game.hidden_issues[issue] -= 1
		task.known[issue] += 1
		task.discovered[issue] += 1
		job.counts[issue] += 1


func _qa(game: Dictionary, job: Dictionary, rng: RandomNumberGenerator, now: float) -> void:
	var attempts := rng.randi_range(20, 30)
	for task: Dictionary in game.tasks:
		if task.stage <= 2 and not task.data.get("noIssues", false):
			for i in attempts:
				_discover(game, task, job, rng, 1.0)
	job.work = job.required - job.end_time + now
	if now >= job.end_time:
		game.qa_result = job.counts
		cancel(game, "qa")
		completed.emit(game, "qa")


func _repair_target(game: Dictionary, job: Dictionary, worker: Dictionary, person) -> String:
	for index: int in job.indices:
		if worker.index >= 0 and worker.index != index:
			continue
		var task: Dictionary = game.tasks[index]
		if person.skills.get(task.data.workField, 0) < task.data.get("minimumLevel", 0):
			continue
		var assigned := false
		for other: Dictionary in job.workers.values():
			if not is_same(worker, other) and other.index == index:
				assigned = true
				break
		if assigned:
			continue
		for issue: String in Progress.ISSUES:
			if task.known[issue] > job.pending[index][issue]:
				worker.index = index
				return issue
	return ""


func _patch(dev, game: Dictionary, job: Dictionary, worker: Dictionary, person, delta: float) -> void:
	var issue := _repair_target(game, job, worker, person)
	if issue.is_empty():
		worker.index = -1
		return
	var field: String = game.tasks[worker.index].data.workField
	var points: float = dev.work_points(person, field, delta)
	while points > 0.0:
		var rule: Dictionary = Progress.ISSUES[issue]
		if worker.remaining == 0.0:
			worker.remaining = dev.rng.randf_range(rule.min_time, rule.max_time)
		if worker.remaining > points:
			worker.remaining -= points
			return
		points -= worker.remaining
		worker.remaining = 0.0
		job.pending[worker.index][issue] += 1
		job.counts[issue] += 1
		job.fixed += 1
		job.work += 1
		issue = _repair_target(game, job, worker, person)
		if issue.is_empty():
			worker.index = -1
			return


func release_patch(dev, game: Dictionary) -> bool:
	var job: Dictionary = jobs.get(game.id, {}).get("patch", {})
	if job.get("kind") != "patch" or job.fixed == 0:
		return false
	for index: int in job.indices:
		for issue: String in Progress.ISSUES:
			var amount: int = job.pending[index][issue]
			game.tasks[index].known[issue] -= amount
			game.issues[issue] -= amount
	var gain: float = job.counts.p0 * 0.37 + job.counts.p1 * 0.2 + job.counts.p2 * 0.06
	dev.market.opinion = clampf(dev.market.opinion + gain, 1.0, 1000.0)
	if dev.released.has(game.id):
		game.get_or_add("patches", []).append(job.counts)
		game.verdict = dev.reviews.evaluate(game)
		game.real_rating = game.verdict.score * 10.0
		game.issue_factor = Release.issue_factor(game.issues)
	cancel(game, "patch")
	completed.emit(game, "patch")
	return true


func _evaluate_demo(game: Dictionary, reputation: float) -> void:
	var difference := float(game.demo_rating) - 5.0
	if difference > 0:
		var amount := pow(difference, log(4000.0) / log(5.0)) * (1.0 + reputation / 10000.0)
		Popularity.gain(game, amount, reputation, day)
	elif difference < 0:
		var loss := pow(-difference, log(8000.0) / log(4.0)) * (1.0 + reputation / 7000.0)
		game.popularity = maxf(0.0, game.get("popularity", 0.0) - ceilf(loss * 0.25))
		game.moment_popularity = maxf(0.0, game.get("moment_popularity", 0.0) - loss)
	game.erase("demo_due")
	completed.emit(game, "demo_evaluation")


func tick(dev, delta: float, day_changed: bool) -> void:
	day = floori(dev.clock.time)
	if jobs.is_empty() and not day_changed:
		return
	var games: Array = dev.released.values()
	games.append_array(dev.games.values())
	for game: Dictionary in games:
		if day_changed and game.has("demo_due") and day >= game.demo_due:
			_evaluate_demo(game, dev.market.reputation)
		var group: Dictionary = jobs.get(game.id, {})
		if group.has("qa") and day_changed:
			_qa(game, group.qa, dev.rng, dev.clock.time)
		for job: Dictionary in group.values():
			if job.kind != "qa":
				_advance_team(dev, game, job, delta)


func _advance_team(dev, game: Dictionary, job: Dictionary, delta: float) -> void:
	for id: int in job.workers.keys():
		var worker: Dictionary = job.workers[id]
		if not dev.staff.employees.has(id):
			job.workers.erase(id)
			if job.kind == "test":
				job.required -= worker.sessions
			continue
		if not dev.staff.available(id) or dev.staff.paths.has(id):
			continue
		var person = dev.staff.employees[id]
		if person.desk < 0:
			continue
		if job.kind == "patch":
			_patch(dev, game, job, worker, person, delta)
			continue
		var skill := "testing" if job.kind == "test" else "software"
		var points: float = dev.work_points(person, skill, delta)
		if points <= 0.0:
			continue
		worker.remaining -= points
		while worker.remaining <= 0.0 and job.work < job.required:
			job.work += 1
			if job.kind == "test":
				var index: int = job.indices[dev.rng.randi_range(0, job.indices.size() - 1)]
				_discover(game, game.tasks[index], job, dev.rng, person.issue_discovery())
				worker.sessions -= 1
				if worker.sessions == 0:
					job.workers.erase(id)
					break
				worker.remaining += dev.rng.randf_range(0.5, 0.75)
			else:
				worker.remaining += 0.5
	if job.kind == "patch":
		job.required = 0
		for index: int in job.indices:
			for issue: String in Progress.ISSUES:
				job.required += game.tasks[index].known[issue]
		if job.work >= job.required:
			release_patch(dev, game)
	elif job.work >= job.required:
		if job.kind == "demo":
			game.demo_due = day + Calendar.DAYS_IN_WEEK
			game.demo_rating = dev.reviews.evaluate(game).rating
		else:
			game.test_result = job.counts
		cancel(game, job.kind)
		completed.emit(game, job.kind)
	if job.workers.is_empty():
		cancel(game, job.kind)
