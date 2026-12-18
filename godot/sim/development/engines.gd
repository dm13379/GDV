extends RefCounted

const catalog: Dictionary = preload("res://sim/development/engines/catalog.gd").FEATURES
const Licensing = preload("res://sim/development/engines/licensing.gd")

var licensing := Licensing.new()
var owned: Dictionary = {}
var projects: Dictionary[int, Dictionary] = {}
var _team: int = 1
var active: Dictionary:
	get:
		return projects.get(_team, {})
var revisions: Dictionary = {}

signal completed(title: String, mode: String)


func select_team(team: int) -> void:
	_team = team


func _selection_valid(title: String, features: Array, mode: String, team: int) -> bool:
	if projects.has(team) or title.strip_edges().is_empty():
		return false
	for project: Dictionary in projects.values():
		if project.title == title:
			return false
	if mode == "new_engine":
		if owned.has(title):
			return false
	elif mode in ["engine_update", "engine_revamp"]:
		if not owned.has(title) or owned[title].get("licensed", false):
			return false
		if mode == "engine_revamp":
			return not owned[title].features.is_empty()
	else:
		return false
	var existing: Array = owned.get(title, {}).get("features", [])
	var options: Array[String] = []
	for id: String in features:
		if not catalog.has(id) or id in existing or features.count(id) > 1:
			return false
		var data: Dictionary = catalog[id]
		if data.has("optionCategory"):
			if data.optionCategory in options:
				return false
			options.append(data.optionCategory)
		for requirement: String in data.get("requirements", {}):
			if requirement not in features and requirement not in existing:
				return false
	return not features.is_empty()


func can_begin(title: String, features: Array, mode: String, year: int, month: int,
		researched: Array, employees: Array, platforms: Array, team: int = 1) -> bool:
	if employees.is_empty() or not _selection_valid(title, features, mode, team):
		return false
	if mode == "engine_revamp":
		return true
	var highest := 0
	for employee: Dictionary in employees:
		highest = maxi(highest, employee.software)
	for id: String in features:
		var data: Dictionary = catalog[id]
		var date: Dictionary = data.get("releaseDate", {})
		if year * 12 + month < int(date.get("year", 0)) * 12 + int(date.get("month", 1)):
			return false
		if data.get("requiresResearch", false) and id not in researched:
			return false
		if data.has("platformID") and data.platformID not in platforms:
			return false
		if highest < int(data.get("minimumLevel", 0)):
			return false
	return true


func cost(title: String, features: Array, mode: String = "new_engine", team: int = 1) -> int:
	if not _selection_valid(title, features, mode, team):
		return -1
	var total := 0
	if mode != "engine_revamp":
		for id: String in features:
			total += roundi(catalog[id].get("cost", 0))
	return total


func begin(title: String, features: Array, mode: String = "new_engine", team: int = 1) -> bool:
	if not _selection_valid(title, features, mode, team):
		return false
	var base: Dictionary = owned.get(title, {})
	var revamp := mode == "engine_revamp"
	var tasks: Array = base.features if revamp else features
	var required := 0
	for id: String in tasks:
		required += ceili(catalog[id].workAmount * (0.3 if revamp else 1.0))
	select_team(team)
	projects[team] = {
		"team": team,
		"title": title, "mode": mode, "features": tasks.duplicate(),
		"work": 0.0, "required": required, "integrity": base.get("integrity", 1.0)
	}
	return true


func cancel() -> void:
	projects.erase(_team)


func advance(points: float, employees: Array, rng: RandomNumberGenerator) -> bool:
	if active.is_empty() or employees.is_empty() or points <= 0.0:
		return false
	active.work += points * active.integrity
	return finish(employees, rng)


func finish(employees: Array, rng: RandomNumberGenerator, team: int = _team) -> bool:
	select_team(team)
	if active.is_empty() or employees.is_empty() or active.work < active.required:
		return false
	var title: String = active.title
	var mode: String = active.mode
	var engine: Dictionary = owned.get(title, {
		"features": [], "performance": 0.0, "ease_of_use": 0.0, "integrity": 1.0,
		"revision": 0, "licenses_sold": 0, "money_made": 0, "licensed": false
	}).duplicate(true)
	engine.revision += 1
	if mode != "engine_revamp":
		for id: String in active.features:
			var data: Dictionary = catalog[id]
			if data.has("optionCategory"):
				for previous: String in engine.features:
					if catalog[previous].get("optionCategory") == data.optionCategory:
						engine.features.erase(previous)
						break
			engine.features.append(id)
	# 原版 engine_task 查询 statAffector.statID，任务表只定义 id，未触发额外扣分。
	engine.speed = 1.0
	for id: String in engine.features:
		engine.speed += catalog[id].get("devSpeedMultiplier", 0.0)
	if mode == "engine_update":
		var average := 0.0
		for employee: Dictionary in employees:
			average += employee.software
		average /= employees.size() * 100.0
		if active.features.size() > 1 and average < engine.integrity:
			var delta: float = (engine.integrity - average) * 0.2
			var loss := ceilf(ceilf(active.features.size() * 0.2) * delta) / 100.0
			engine.integrity = maxf(0.1, engine.integrity - loss)
	else:
		var gain := 0.0
		for employee: Dictionary in employees:
			var level: float = employee.software
			var software := level / minf(employee.get("software_max", 100), 100.0)
			var vision: float = employee.vision
			var intelligence: float = employee.intelligence
			var ease := 0.15 * vision + 0.05 * intelligence + 0.8 * software
			var integrity := 0.1 * (vision + intelligence) + 0.8 * software
			engine.ease_of_use = clampf(maxf(engine.ease_of_use, ease), 0.1, 1.0)
			engine.integrity = clampf(maxf(engine.integrity, integrity), 0.1, 1.0)
			var mult := 0.2 + 0.6 * level / 100.0 if mode == "engine_revamp" else 1.0
			gain = maxf(gain, rng.randi_range(int(10 + level / 10.0), 100) / 100.0 * mult)
		engine.performance = minf(engine.performance + gain, 1.0)
	engine.attractiveness = Licensing.attractiveness(engine)
	if not revisions.has(title):
		revisions[title] = []
	revisions[title].append(engine.duplicate(true))
	owned[title] = engine
	projects.erase(team)
	completed.emit(title, mode)
	return true


func snapshot() -> Dictionary:
	return {
		"owned": owned.duplicate(true), "projects": projects.duplicate(true), "team": _team,
		"revisions": revisions.duplicate(true), "licensing": licensing.snapshot()
	}


func restore(data: Dictionary) -> void:
	owned = data.owned.duplicate(true)
	projects.assign(data.projects.duplicate(true))
	select_team(data.team)
	revisions = data.revisions.duplicate(true)
	licensing.restore(data.licensing)
