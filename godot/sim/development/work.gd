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
	var engine: bool = dev.engines.active.get("team") == person.team
	var group: Array = dev.staff.team_members(person.team)
	var management := 1.0 - clampf((60.0 - person.drive) / 40.0, 0.0, 1.0) * 0.4
	for manager: Employee in group:
		if manager.role != "manager" or not dev.staff.available(manager.id):
			continue
		var level := float(manager.skills.management)
		var capacity := ceili(3.0 + level * 0.6)
		var attribute_boost: float = (manager.attributes.vision + manager.attributes.charisma) * 0.025
		var boost := minf(1.0, level / 100.0) * 2.25 * 0.2 + attribute_boost * 0.1
		management = maxf(1.0, 1.0 + boost - maxi(0, group.size() - capacity) * 0.02)
		break
	var speed := person.efficiency(skill, "engine" if engine else "game", dev.staff.room_size(person.id))
	return delta * speed * dev.dev_speed_multiplier * dev.staff.team_efficiency(person.team) * management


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


func _advance_project(dev: RefCounted, project: Dictionary, engine: bool, delta: float, levels: Array[int]) -> void:
	if engine and not project.has("tasks"):
		_engine_tasks(dev, project)
	var members: Array = dev.staff.team_members(project.team)
	var assigned := _assign(dev, project, members, levels)
	var ready: bool = project.get("ready", false)
	for person: Employee in members:
		if not assigned.has(person.id):
			continue
		var task: Dictionary = assigned[person.id]
		var skill: String = task.data.workField
		if task.delay <= delta:
			_train(dev, task, person, delta, members.size())
		var points := work_points(dev, person, skill, delta)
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
		dev.engines.finish(engine_staff(dev, project.team), dev.rng)
	elif not engine and not ready and project.ready:
		dev.ready_to_release.emit(project)


func advance(dev: RefCounted, delta: float) -> void:
	if delta <= 0.0 or (dev.active.is_empty() and dev.engines.active.is_empty()):
		return
	var levels: Array[int] = dev.staff.desk_levels()
	if not dev.engines.active.is_empty():
		_advance_project(dev, dev.engines.active, true, delta, levels)
	if not dev.active.is_empty() and not dev.active.finished:
		_advance_project(dev, dev.active, false, delta, levels)
