extends RefCounted

const Catalog = preload("res://sim/development/catalog.gd")
const Engines = preload("res://sim/development/engines/catalog.gd")
const Calendar = preload("res://sim/calendar.gd")
const Employee = preload("res://sim/staff/employee.gd")
const ENGINE_CATEGORIES := ["projection", "visual_features", "audio", "input", "development", "platform_support"]

signal unlocked(kind: String, id: String, employee_id: int)

var researched: Array[String] = []
var genres: Array[String] = []
var themes: Array[String] = []
var active: Dictionary = {}
var practice_roll: Callable
var _cooldown: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func setup(year: int, month: int, randomize_starting: bool, rng: RandomNumberGenerator,
		unlock_tech: bool = true) -> void:
	_rng.seed = rng.randi()
	active.clear()
	_cooldown.clear()
	researched.clear()
	genres.assign(["action", "adventure", "strategy"])
	themes.assign(["scifi", "fantasy"])
	if unlock_tech:
		researched.assign(available(year, month))
	if not randomize_starting:
		return
	var pool: Array = Catalog.GENRES.keys()
	for i in genres.size():
		genres[i] = pool.pop_at(_rng.randi_range(0, pool.size() - 1))
	themes.clear()
	for positive: bool in [true, false]:
		var genre: String = genres[_rng.randi_range(0, genres.size() - 1)]
		var options: Array[String] = []
		for id: String in Catalog.THEMES:
			var score: float = Catalog.THEMES[id]["match"][genre]
			if id not in themes and (score > 1.0 if positive else score < 1.0):
				options.append(id)
		if not options.is_empty():
			themes.append(options[_rng.randi_range(0, options.size() - 1)])


func feature(id: String) -> Dictionary:
	for table: Dictionary in [Catalog.TASKS, Engines.FEATURES, Catalog.GENRES, Catalog.THEMES]:
		if table.has(id):
			return table[id]
	return {}


static func _released(data: Dictionary, year: int, month: int) -> bool:
	var date: Dictionary = data.get("releaseDate", {})
	return date.is_empty() or year * 12 + month >= int(date.year) * 12 + int(date.get("month", 1))


func facts(year: int, month: int) -> Array[String]:
	var result: Array[String] = []
	for task: Dictionary in Catalog.TASKS.values():
		if task.has("factRequirement") and _released(task, year, month):
			result.append(task.factRequirement)
	return result


func _busy(id: String) -> bool:
	for task: Dictionary in active.values():
		if task.id == id:
			return true
	return false


func available(year: int, month: int) -> Array[String]:
	var result: Array[String] = []
	for table: Dictionary in [Catalog.TASKS, Engines.FEATURES]:
		for id: String in table:
			var data: Dictionary = table[id]
			if data.get("requiresResearch", false) and _released(data, year, month):
				if id not in researched and not _busy(id):
					result.append(id)
	return result


func can_begin(id: String, employee: Dictionary, year: int, month: int) -> bool:
	if active.has(employee.id) or not employee.get("workplace", true) or id not in available(year, month):
		return false
	var data := feature(id)
	var field: String = data.get("researchWorkField", data.workField)
	return employee.skills.get(field, 0) >= data.get("minimumLevel", 0)


func begin(id: String, employee: Dictionary, year: int, month: int) -> bool:
	if not can_begin(id, employee, year, month):
		return false
	var data := feature(id)
	var field: String = data.get("researchWorkField", data.workField)
	_assign(employee.id, id, "tech", field, ceili(data.workAmount * 0.75), 0.5)
	return true


func begin_auto(employee: Dictionary, year: int, month: int) -> bool:
	if active.has(employee.id) or not employee.get("workplace", true):
		return false
	var pending := available(year, month)
	var queue: Array[String] = []
	for category: String in Catalog.NEW_CATEGORIES + ENGINE_CATEGORIES:
		var order: Array = Engines.FEATURES.keys() if category in ENGINE_CATEGORIES else Catalog.TASK_ORDER
		for i in range(order.size() - 1, -1, -1):
			var id: String = order[i]
			if id in pending and feature(id).category == category:
				queue.append(id)
	for id: String in queue:
		if begin(id, employee, year, month):
			active[employee.id].auto = true
			active[employee.id].queue = queue
			return true
	return false


func _continue_auto(task: Dictionary, employee: Dictionary, year: int, month: int) -> void:
	for id: String in task.queue:
		if not can_begin(id, employee, year, month):
			continue
		var data := feature(id)
		var field: String = data.get("researchWorkField", data.workField)
		if not task.practice.has(field):
			task.practice[field] = _roll(field, "interval", 1, 2)
		task.id = id
		task.field = field
		task.required = ceili(data.workAmount * 0.75)
		task.work = 0
		task.elapsed = 0.0
		active[employee.id] = task
		return


func begin_design(kind: String, employee: Dictionary, day: float) -> bool:
	if kind not in ["genre", "theme"] or employee.get("role") != "designer" or active.has(employee.id):
		return false
	var options: Array[String] = []
	var table: Dictionary = Catalog.GENRES if kind == "genre" else Catalog.THEMES
	for id: String in table:
		if id not in (genres if kind == "genre" else themes) and not _busy(id):
			options.append(id)
	if options.is_empty():
		return false
	var interval := 0.75 * (4.5 if day < _cooldown.get(employee.id, 0.0) else 1.0)
	_assign(employee.id, options[_rng.randi_range(0, options.size() - 1)], kind, "concept", 100, interval)
	return true


func _assign(worker: int, id: String, kind: String, field: String, required: int, interval: float) -> void:
	var practice := {"development": _roll("development", "interval", 1, 2)}
	if kind == "tech":
		practice[field] = _roll(field, "interval", 1, 2)
	active[worker] = {"id": id, "kind": kind, "field": field, "required": required, "work": 0, "auto": false,
			"progress_time": 0.0, "elapsed": 0.0, "interval": interval, "practice": practice}


func cancel(employee_id: int) -> bool:
	return active.erase(employee_id)


func _roll(skill: String, kind: String, low: float, high: float) -> float:
	if practice_roll.is_valid():
		return practice_roll.call(skill, kind, low, high)
	if kind == "experience":
		return _rng.randi_range(int(low), int(high))
	return _rng.randf_range(low, high)


func _practice(person: Employee, practice: Dictionary, delta: float, books: Dictionary) -> void:
	for skill: String in practice:
		var dev := skill == "development"
		var residue: float = practice[skill] - delta
		practice[skill] = residue
		# The original infinite session adds the expired timer before its first reroll.
		while residue <= 0.0:
			var gain := _roll(skill, "experience", 15 if dev else 5, 20 if dev else 10)
			gain += minf(person.skills[skill], person.max_skill_level(skill) * 0.8)
			if person.skills[skill] < person.max_skill_level(skill):
				var boost: float = books.get(skill, 1.0)
				# developer:setBookExperienceGainModifier adds the trait's 1.1 to a base of 1.
				if boost > 1.0 and "bookworm" in person.traits:
					boost *= 2.1
				gain *= boost
			person.increase_skill(skill, gain, 1, "research_task")
			residue += practice[skill]
			if residue > 0.0:
				practice[skill] = residue
			else:
				practice[skill] = _roll(skill, "interval", 1.5 if dev else 1, 2 if dev else 1)


func work(employee: Dictionary, delta: float, year: int, month: int) -> bool:
	if delta <= 0.0 or not active.has(employee.id) or not employee.get("workplace", true):
		return false
	var task: Dictionary = active[employee.id]
	task.elapsed += delta
	var speed: float = employee.efficiency
	if employee.has("person"):
		var person: Employee = employee.person
		var before := person.skill_boost("development") * person.skill_boost(task.field)
		_practice(person, task.practice, delta, employee.get("book_boosts", {}))
		speed *= person.skill_boost("development") * person.skill_boost(task.field) / before
	var progress_now: bool = task.kind == "tech" or task.progress_time <= 0.0
	task.progress_time -= delta * speed
	while progress_now and task.progress_time <= 0.0 and task.work < task.required:
		task.work += 1
		task.progress_time += task.interval
	if task.work < task.required:
		return false
	active.erase(employee.id)
	if task.kind == "tech":
		researched.append(task.id)
	else:
		var unlocked_ids := genres if task.kind == "genre" else themes
		unlocked_ids.append(task.id)
		_cooldown[employee.id] = employee.day + Calendar.DAYS_IN_MONTH * 6
	var completed_id: String = task.id
	if task.auto:
		_continue_auto(task, employee, year, month)
	unlocked.emit(task.kind, completed_id, employee.id)
	return true


func snapshot() -> Dictionary:
	return {"researched": researched, "genres": genres, "themes": themes,
			"active": active, "cooldown": _cooldown, "rng": _rng.state}.duplicate(true)


func restore(data: Dictionary) -> void:
	researched.assign(data.researched)
	genres.assign(data.genres)
	themes.assign(data.themes)
	active = data.active.duplicate(true)
	_cooldown = data.cooldown.duplicate()
	_rng.state = data.rng
