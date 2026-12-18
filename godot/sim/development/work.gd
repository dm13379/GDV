extends RefCounted

const Employee = preload("res://sim/staff/employee.gd")
const MAIN = preload("res://sim/staff/recruitment.gd").MAIN_SKILL


func engine_staff(dev: RefCounted, team: int) -> Array[Dictionary]:
	var people: Array[Dictionary] = []
	for person: Employee in dev.staff.team_members(team):
		people.append({
			"software": person.skills.software, "software_max": person.max_skill_level("software"),
			"vision": person.attributes.vision / 10.0, "intelligence": person.attributes.intelligence / 10.0
		})
	return people


func worker(dev: RefCounted, person: Employee, delta: float) -> Dictionary:
	var knowledge: Dictionary = {}
	var members: int = dev.staff.team_members(person.team).size()
	for colleague: Employee in dev.staff.employees.values():
		var weight: float = 0.25 / dev.staff.employees.size()
		if colleague.team == person.team:
			weight += 0.75 / members
		for field: String in colleague.knowledge:
			knowledge[field] = knowledge.get(field, 0.0) + colleague.knowledge[field] * weight
	return {
		"id": person.id, "person": person, "skills": person.skills, "delta": delta,
		"team_knowledge": knowledge, "issue_generation": person.issue_generation(),
		"issue_detection": person.issue_discovery()
	}


func work_points(dev: RefCounted, person: Employee, skill: String, delta: float) -> float:
	var engine: bool = dev.engines.projects.has(person.team)
	var manager: int = dev.staff.management.assignments.get(person.team, 0)
	var management := 1.0
	if not dev.staff.available(manager) and "autonomous" not in person.traits:
		management -= clampf((60.0 - person.drive) / 40.0, 0.0, 1.0) * 0.4
	var speed := person.efficiency(skill, "engine" if engine else "game", dev.staff.room_size(person.id))
	return delta * speed * dev.dev_speed_multiplier * dev.staff.team_efficiency(person.team) * management


func _office_efficiency(staff: RefCounted, members: Array, desks: Array[int]) -> float:
	var offices: Dictionary = {}
	var reduction := 0.0
	var divider := 1.0
	for person: Employee in members:
		if person.desk >= 0 and person.desk < desks.size():
			offices[desks[person.desk]] = true
		if person.role == "manager":
			reduction += staff.management.capacity(staff, person.id) * 0.6
			if "workaholic" in person.traits:
				divider += 0.2
	if offices.size() <= 1:
		return 1.0
	var distance := (0.05 + (offices.size() - 2) * 0.02) / divider
	var count := float(members.size())
	if reduction > 0.0:
		count = maxf(0.0, count - 1.0 - reduction)
	return maxf(0.6, 1.0 - distance - count * 0.007)


func _familiarity(project: Dictionary, members: Array, now: float) -> Dictionary:
	var history: Dictionary = project.get_or_add("familiarity", {})
	var work := int(project.get("finished_work", project.get("work", 0)))
	var current: Dictionary = {}
	for person: Employee in members:
		var record: Dictionary = history.get_or_add(person.id, {
			"factor": 0.8 if work == 0 else 0.3, "time": now, "work": work, "active": true
		})
		if not record.active:
			var absence := maxf(0.0, now - 10.0 - record.time) * 0.7 / 240.0
			record.factor = maxf(0.3, record.factor - (work - record.work) * 0.00023333333333333333 - absence)
		elif ceili(now) > ceili(record.time):
			record.factor = minf(1.0, record.factor + 0.02)
		record.time = now
		record.work = work
		current[person.id] = record.factor
	for id: int in history:
		history[id].active = current.has(id)
	return current


func _train(dev: RefCounted, task: Dictionary, person: Employee, delta: float, count: int) -> void:
	var timers: Dictionary = task.get_or_add("training", {})
	var fields: Array = [task.data.workField, "development"]
	if task.data.has("issues") and not task.data.get("noIssues", false):
		fields.append("testing")
	for field: String in fields:
		if not timers.has(field):
			timers[field] = dev.rng.randf_range(1.5, 2.0)
		timers[field] -= delta
		if timers[field] <= 0.0:
			var base: int = dev.rng.randi_range(30, 40) if field == "development" else dev.rng.randi_range(15, 20)
			var bonus := minf(person.skills[field], person.max_skill_level(field) * 0.8)
			person.increase_skill(field, (base + bonus) / 2.0, count, task.data.get("taskID", "game_task"))
			timers[field] = dev.rng.randf_range(1.5, 2.0)


func _engine_tasks(dev: RefCounted, project: Dictionary) -> void:
	project.tasks = []
	project.stage = 1
	for id: String in project.features:
		var data: Dictionary = dev.engines.catalog[id]
		var required := ceili(data.workAmount * (0.3 if project.mode == "engine_revamp" else 1.0))
		project.tasks.append({"data": data, "required": required, "done": 0, "remaining": 0.0,
			"complete": false, "assignee": null, "delay": 0.0, "stage": 1})


func _assign(dev: RefCounted, project: Dictionary, members: Array, levels: Array[int]) -> Dictionary:
	var available: Dictionary = {}
	var unrestricted := true
	for person: Employee in members:
		var id := person.id
		if not MAIN.has(person.role):
			unrestricted = false
		if person.desk < 0 or person.desk >= levels.size() or dev.staff.paths.has(id):
			continue
		if dev.staff.can_research(id) and not dev.research.active.has(id) and not dev.testing.occupied(id):
			available[id] = person
	var assigned: Dictionary = {}
	for task: Dictionary in project.tasks:
		if task.complete or task.stage != project.stage:
			continue
		var skill: String = task.data.workField
		var level := int(task.data.get("minimumLevel", 0))
		var hardware := int(task.data.get("computerLevelRequirement", 0))
		if project.get("mode") == "engine_revamp":
			level = 0
			hardware = 0
		var best: Employee = available.get(task.assignee)
		if best and levels[best.desk] < hardware:
			best = null
		for candidate: Employee in available.values():
			if not unrestricted and MAIN.get(candidate.role, skill) != skill:
				continue
			if candidate.skills[skill] < level or levels[candidate.desk] < hardware:
				continue
			if not best or candidate.skills[skill] > best.skills[skill]:
				best = candidate
		if not best:
			task.assignee = null
			continue
		if best.id != task.assignee:
			task.assignee = best.id
			task.delay = 0.33
		assigned[best.id] = task
		available.erase(best.id)
	return assigned


func _advance_project(dev: RefCounted, project: Dictionary, engine: bool, delta: float, levels: Array[int], desks: Array[int]) -> void:
	if engine and not project.has("tasks"):
		_engine_tasks(dev, project)
	var members: Array = dev.staff.team_members(project.team)
	var familiarity := _familiarity(project, members, dev.clock.time)
	var offices := _office_efficiency(dev.staff, members, desks)
	var assigned := _assign(dev, project, members, levels)
	var ready: bool = project.get("ready", false)
	var finished: bool = project.get("finished", false)
	for person: Employee in members:
		if not assigned.has(person.id):
			continue
		var task: Dictionary = assigned[person.id]
		var skill: String = task.data.workField
		if task.delay <= delta:
			_train(dev, task, person, delta, members.size())
		var points: float = work_points(dev, person, skill, delta) * familiarity[person.id] * offices
		if engine:
			task.delay -= delta
			if task.delay > 0.0:
				continue
			task.remaining -= points * project.integrity
			while task.remaining < 0.0 and task.done < task.required:
				task.remaining += 1.0
				task.done += 1
				project.work += 1
			task.complete = task.done == task.required
		else:
			var input := worker(dev, person, delta)
			if task.data.get("multipleEmployees", false):
				var extra := 0.0
				for colleague: Employee in members:
					if not assigned.has(colleague.id) and dev.staff.available(colleague.id):
						extra += colleague.skill_boost(skill) - 1.0
				if extra > 7.0:
					extra = 7.0 + pow(extra - 7.0, 0.6) * 0.8
				input.team_skill_boost = extra * delta / points
			dev.flow.work(project, input, points, dev.rng)
	if engine and project.work == project.required:
		dev.engines.finish(engine_staff(dev, project.team), dev.rng, project.team)
	elif not engine and not ready and project.ready:
		dev.ready_to_release.emit(project)
	if not engine and not finished and project.finished:
		dev.initial_finish.emit(project)


func advance(dev: RefCounted, delta: float) -> void:
	if delta <= 0.0 or (dev.games.is_empty() and dev.engines.projects.is_empty()):
		return
	var levels: Array[int] = dev.staff.desk_levels()
	var desks: Array[int] = dev.staff.desk_offices()
	for team: int in dev.engines.projects.keys():
		_advance_project(dev, dev.engines.projects[team], true, delta, levels, desks)
	for game: Dictionary in dev.games.values():
		if not game.finished:
			_advance_project(dev, game, false, delta, levels, desks)
