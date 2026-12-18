extends RefCounted

signal overloaded(manager_id: int)
signal assigned(team: int, manager_id: int)

const Employee = preload("res://sim/staff/employee.gd")

var assignments: Dictionary[int, int] = {}
var tasks: Dictionary[int, String] = {}
var _days_managed: Dictionary[int, int] = {}

func assign(staff: RefCounted, team: int, manager_id: int) -> bool:
	if not staff.teams.has(team):
		return false
	if manager_id == 0:
		return assignments.erase(team)
	var manager: Employee = staff.employees.get(manager_id)
	if not manager or manager.role != "manager":
		return false
	assignments[team] = manager_id
	_days_managed[manager_id] = 0
	assigned.emit(team, manager_id)
	return true

func on_hired(staff: RefCounted, id: int) -> void:
	var manager: Employee = staff.employees[id]
	if manager.role != "manager":
		return
	var smallest := capacity(staff, id)
	var chosen := 0
	for team: int in staff.teams:
		if assignments.has(team):
			continue
		var count: int = staff.team_members(team).size()
		if count > 0 and count < smallest:
			smallest = count
			chosen = team
	if chosen != 0:
		assign(staff, chosen, id)

func on_left(id: int) -> void:
	for team: int in assignments.keys():
		if assignments[team] == id:
			assignments.erase(team)
	_days_managed.erase(id)
	tasks.erase(id)

func load_count(staff: RefCounted, id: int) -> int:
	var total := 0
	for team: int in assignments:
		if assignments[team] == id:
			# developer:getManagedMemberCount subtracts one per assigned team.
			total += staff.team_members(team).size() - 1
	return total

func capacity(staff: RefCounted, id: int) -> int:
	var manager: Employee = staff.employees[id]
	var base := 3.0 + float(manager.skills.management) * 0.6
	var room_size: int = staff.room_size(id)
	return ceili(base * (1.5 if room_size > 0 and room_size <= 3 else 1.0))

func boost(staff: RefCounted, team: int) -> float:
	var id: int = assignments.get(team, 0)
	if not staff.available(id):
		return 1.0
	var manager: Employee = staff.employees[id]
	var skill := minf(1.0, manager.skills.management / 100.0) * 2.25
	var attributes := (mini(10, manager.attributes.vision) + mini(10, manager.attributes.charisma)) * 0.025
	var excess := maxi(0, load_count(staff, id) - capacity(staff, id))
	return maxf(1.0, 1.0 + skill * 0.2 + attributes * 0.1 - excess * 0.02)

func on_day(staff: RefCounted, day: int) -> void:
	for id: int in _days_managed:
		var count := load_count(staff, id)
		if count > 0:
			var manager: Employee = staff.employees[id]
			manager.progress_skill("management", 10.0 + count * pow(6.0, 1.1))
			_days_managed[id] += 1
		if day % 5 == 0 and _days_managed[id] > 0:
			if count > capacity(staff, id):
				overloaded.emit(id)
			_days_managed[id] = 0

func reserve(staff: RefCounted, id: int, task: String) -> bool:
	if not staff.available(id) or task.is_empty() or staff.training.has(id):
		return false
	var manager: Employee = staff.employees[id]
	if manager.role != "manager" or manager.desk < 0 or tasks.has(id):
		return false
	tasks[id] = task
	return true

func release(id: int, task: String) -> bool:
	return tasks.get(id) == task and tasks.erase(id)

func work_rate(staff: RefCounted, id: int) -> float:
	if not staff.available(id) or staff.paths.has(id):
		return 0.0
	var manager: Employee = staff.employees[id]
	if manager.desk < 0:
		return 0.0
	var multiplier: float = staff.team_efficiency(manager.team)
	if not staff.available(assignments.get(manager.team, 0)) and "autonomous" not in manager.traits:
		multiplier *= 1.0 - clampf((60.0 - manager.drive) / 40.0, 0.0, 1.0) * 0.4
	return manager.efficiency("management", "", staff.room_size(id)) * multiplier

func snapshot() -> Dictionary:
	return {"assignments": assignments.duplicate(), "tasks": tasks.duplicate(), "days": _days_managed.duplicate()}

func restore(data: Dictionary) -> void:
	assignments.assign(data.assignments)
	tasks.assign(data.tasks)
	_days_managed.assign(data.days)
