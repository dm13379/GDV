extends RefCounted

const Progress = preload("res://sim/development/progress.gd")
const Popularity = preload("res://sim/market/ads/popularity.gd")
const Calendar = preload("res://sim/calendar.gd")

signal completed(game: Dictionary, kind: String)
var jobs: Dictionary = {}
var day := 0


func snapshot() -> Dictionary:
	return {"jobs": jobs.duplicate(true), "day": day}


func restore(data: Dictionary) -> void:
	jobs = data.jobs.duplicate(true)
	day = data.day


func occupied(id: int) -> bool:
	for job: Dictionary in jobs.values():
		if job.employee == id:
			return true
	return false


func cost(game: Dictionary) -> int:
	var duration := 4.0 + 3.0 * float(game.scale)
	return 500 * roundi((3000.0 + 1000.0 * duration) * (1.0 + 0.5 * (game.scale - 1.0)) / 500.0)


func start(dev, game: Dictionary, kind: String) -> bool:
	if game.is_empty() or jobs.has(game.name) or not game.has("tasks"):
		return false
	var job := {"kind": kind, "work": 0.0, "required": 0.0, "fixed": 0, "employee": -1,
		"remaining": 0.0, "counts": Progress.COUNTS.duplicate()}
	match kind:
		"qa":
			if game.get("release_date", -1.0) >= 0.0:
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
				for issue: String in Progress.ISSUES:
					job.required += task.known[issue]
			if job.indices.is_empty():
				return false
			if kind == "test":
				job.required = 60
				job.remaining = dev.rng.randf_range(0.5, 0.75)
			elif job.required == 0:
				return false
		"demo":
			if not game.announced or game.stage != 3 or game.has("demo_rating") or game.get("release_date", -1.0) >= 0.0:
				return false
			job.required = 150.0 + 50.0 * game.scale
		_:
			return false
	if kind != "qa":
		job.skill = "testing" if kind == "test" else "software"
		var best := -1
		for person in dev.staff.employees.values():
			if not dev.staff.can_research(person.id) or occupied(person.id) or dev.research.active.has(person.id):
				continue
			var level := int(person.skills.get(job.skill, 0))
			if level > best:
				best = level
				job.employee = person.id
		if job.employee < 0:
			return false
	job.project_id = game.id
	jobs[game.name] = job
	return true


func cancel(game: Dictionary) -> void:
	jobs.erase(game.name)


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
		jobs.erase(game.name)
		completed.emit(game, "qa")


func _patch(game: Dictionary, job: Dictionary, points: float, rng: RandomNumberGenerator) -> void:
	for index: int in job.indices:
		var task: Dictionary = game.tasks[index]
		for issue: String in Progress.ISSUES:
			var rule: Dictionary = Progress.ISSUES[issue]
			while task.known[issue] > job.pending[index][issue]:
				if job.remaining == 0.0:
					job.remaining = rng.randf_range(rule.min_time, rule.max_time)
				if job.remaining > points:
					job.remaining -= points
					return
				points -= job.remaining
				job.remaining = 0.0
				job.pending[index][issue] += 1
				job.counts[issue] += 1
				job.fixed += 1
				job.work += 1
	release_patch(game)


func release_patch(game: Dictionary) -> bool:
	var job: Dictionary = jobs.get(game.name, {})
	if job.get("kind") != "patch" or job.fixed == 0:
		return false
	for index: int in job.indices:
		for issue: String in Progress.ISSUES:
			var amount: int = job.pending[index][issue]
			game.tasks[index].known[issue] -= amount
			game.issues[issue] -= amount
	game.get_or_add("patches", []).append(job.counts)
	jobs.erase(game.name)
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
	if not dev.active.is_empty():
		games.append(dev.active)
	for game: Dictionary in games:
		if day_changed and game.has("demo_due") and day >= game.demo_due:
			_evaluate_demo(game, dev.market.reputation)
		var job: Dictionary = jobs.get(game.name, {})
		if job.is_empty() or job.project_id != game.id:
			continue
		if job.kind == "qa":
			if day_changed:
				_qa(game, job, dev.rng, dev.clock.time)
			continue
		if not dev.staff.employees.has(job.employee):
			cancel(game)
			continue
		if not dev.staff.available(job.employee):
			continue
		var person = dev.staff.employees[job.employee]
		var points: float = dev.work_points(person, job.skill, delta)
		if points <= 0.0:
			continue
		if job.kind == "patch":
			_patch(game, job, points, dev.rng)
			continue
		job.remaining -= points
		while job.remaining <= 0.0 and job.work < job.required:
			if job.kind == "test":
				var index: int = job.indices[dev.rng.randi_range(0, job.indices.size() - 1)]
				_discover(game, game.tasks[index], job, dev.rng, person.issue_discovery())
				job.remaining += dev.rng.randf_range(0.5, 0.75)
			else:
				job.remaining += 0.5
			job.work += 1
		if job.work >= job.required:
			if job.kind == "demo":
				game.demo_due = day + Calendar.DAYS_IN_WEEK
				game.demo_rating = dev.reviews.evaluate(game).rating
			else:
				game.test_result = job.counts
			jobs.erase(game.name)
			completed.emit(game, job.kind)
