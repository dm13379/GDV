extends RefCounted

const Employee = preload("res://sim/staff/employee.gd")

var pending: Dictionary[int, String] = {}
var reasons: Dictionary[int, String] = {}
var auto_raise: bool = false
var auto_vacation: bool = false
var _history: Dictionary[int, Dictionary] = {}
var _day: int = 0
var _departures: int = 0
var _owner: WeakRef
var _rng: RandomNumberGenerator

func bind(staff: RefCounted, rng: RandomNumberGenerator) -> void:
	_owner = weakref(staff)
	_rng = rng

func join(person: Employee, day: int) -> void:
	if person.player:
		return
	_history[person.id] = {
		"joined": day, "next_raise": day + 60, "points": _rng.randi_range(90, 200),
		"skills": _total(person), "recovery": 1.0, "leave_at": -1.0,
		"vacation_at": -1, "next_vacation": 0, "denied_vacations": 0, "frustration": 0.0
	}

func remove(id: int) -> void:
	_history.erase(id)
	pending.erase(id)
	reasons.erase(id)

func _total(person: Employee) -> int:
	var total := 0
	for level: int in person.skills.values():
		total += level
	return total

func recovery(id: int) -> float:
	return _history[id].recovery if _history.has(id) else 1.0

func before_day(day: int) -> void:
	if floori(day / 20.0) != floori(_day / 20.0):
		_departures = 0
	_day = day
	var staff: RefCounted = _owner.get_ref()
	for id: int in _history:
		var record := _history[id]
		var total := _total(staff.employees[id])
		record.points -= 5 * maxi(0, total - int(record.skills))
		record.skills = total
		if not pending.has(id) and day > record.next_raise and record.points <= 0 and _rng.randi_range(1, 100) <= 40:
			pending[id] = "raise"
			if auto_raise:
				respond(id, true)

func update(person: Employee, frustration: float) -> void:
	if person.player:
		return
	var id := person.id
	var record := _history[id]
	record.recovery = minf(1.0, record.recovery + 0.1)
	if person.desk >= 0:
		record.frustration = maxf(0.0, record.frustration + frustration)
	if record.vacation_at >= 0 and _day >= record.vacation_at:
		if _owner.get_ref().leave(id, 10):
			record.vacation_at = -1
			record.recovery = 1.0
			person.days_without_vacation = 0
		return
	if pending.has(id):
		return
	if record.leave_at >= 0 and _day >= record.leave_at:
		record.leave_at = -1.0
		_depart(id, "drive")
	elif frustration > 0 and record.frustration >= 60 and _departures < 2:
		_departures += 1
		_depart(id, "frustration")
	elif record.vacation_at < 0 and _day > record.next_vacation and person.days_without_vacation > 20 and person.drive < 35:
		if _rng.randi_range(1, 100) <= 20 + 2 * (35 - person.drive):
			pending[id] = "vacation"
			if auto_vacation:
				respond(id, true)

func _depart(id: int, reason: String) -> void:
	pending[id] = "leave"
	reasons[id] = reason

func unpaid(id: int) -> void:
	if _history.has(id):
		_depart(id, "unpaid")

func _raise(person: Employee) -> void:
	var record := _history[person.id]
	record.recovery = 1.0
	record.leave_at = -1.0
	record.points = _rng.randi_range(90, 200)
	record.skills = _total(person)
	person.denied_raises = 0
	person.unfinalized_salary = person.calculate_salary()
	person.salary = person.finalize_salary(person.unfinalized_salary)
	person.add_drive(25.0)

func offer_raise(id: int) -> bool:
	if not _history.has(id):
		return false
	var person: Employee = _owner.get_ref().employees[id]
	if pending.get(id) == "leave":
		if reasons[id] != "drive":
			return false
		pending.erase(id)
		reasons.erase(id)
		if _rng.randi_range(1, 100) > 60:
			_owner.get_ref().fire(id)
			return false
	elif person.salary >= person.new_salary():
		return false
	if pending.get(id) == "raise":
		pending.erase(id)
	_raise(person)
	return true

func offer_vacation(id: int) -> bool:
	if not _history.has(id) or _history[id].vacation_at >= 0:
		return false
	if pending.get(id) == "vacation":
		pending.erase(id)
	_history[id].denied_vacations = 0
	_history[id].vacation_at = _day + 10
	return true

func respond(id: int, approve: bool, always: bool = false) -> bool:
	if not pending.has(id):
		return false
	var staff: RefCounted = _owner.get_ref()
	var person: Employee = staff.employees[id]
	var record := _history[id]
	var kind := pending[id]
	pending.erase(id)
	match kind:
		"raise":
			if approve:
				auto_raise = auto_raise or always
				_raise(person)
			else:
				person.denied_raises += 1
				record.recovery = 0.0
				person.add_drive(-10.0 * person.denied_raises)
				if person.drive <= 25 and record.leave_at < 0 and _rng.randi_range(1, 100) <= 25 + 20 * (person.denied_raises - 1):
					var months := floori((_day - int(record.joined)) / 20.0)
					record.leave_at = _day + 40 + _rng.randi_range(-3, 10) + minf(100.0, months * 2.5)
				record.next_raise = _day + _rng.randi_range(100, 160)
				record.points = _rng.randi_range(90, 200)
				record.skills = _total(person)
		"vacation":
			if approve:
				auto_vacation = auto_vacation or always
				return offer_vacation(id)
			record.denied_vacations += 1
			record.next_vacation = _day + _rng.randi_range(60, 80)
			person.add_drive(-5.0)
		"leave":
			var reason := reasons[id]
			reasons.erase(id)
			if not approve and reason != "frustration":
				var player: Employee = staff.employees[1]
				var late := reason == "unpaid"
				var chance := float(player.attributes.charisma) * (4 if late else 6)
				chance += float(player.knowledge.get("public_speaking", 0)) * 0.02
				if "silver_tongue" in player.traits:
					chance += 15 if late else 20
				if _rng.randi_range(1, 100) <= minf(chance, 65 if late else 90):
					return true
			return staff.fire(id)
	return true

func inquire(id: int) -> Dictionary:
	if not _history.has(id):
		return {}
	var staff: RefCounted = _owner.get_ref()
	var person: Employee = staff.employees[id]
	var record := _history[id]
	var suggestions: Array[String] = []
	if person.desk >= 0:
		var rooms: Array[Vector3i] = []
		var office: RefCounted = staff._office
		for index: int in office.buildings.size():
			var building: Dictionary = office.buildings[index]
			if not building.owned:
				continue
			for floor_index: int in building.levels.size():
				for obj: Dictionary in building.levels[floor_index].objects:
					if obj.valid and obj["class"] == "workplace":
						rooms.append(Vector3i(index, floor_index, obj.room))
		if person.desk < rooms.size():
			var occupied := 0
			var across := false
			for other: Employee in staff.employees.values():
				if other.desk < 0 or other.desk >= rooms.size():
					continue
				if rooms[other.desk] == rooms[person.desk]:
					occupied += 1
				if other.team == person.team and rooms[other.desk].x != rooms[person.desk].x:
					across = true
			if person.room_efficiency(occupied) < 1:
				suggestions.append("room")
			if across:
				suggestions.append("inter_office")
	if not staff.management.assignments.has(person.team):
		suggestions.append("manager")
	if person.drive <= 30:
		suggestions.append("activity")
	return {
		"manager": person.role == "manager", "technology": person.role == "software_engineer",
		"office": person.desk >= 0, "frustration": record.frustration,
		"vacation": record.denied_vacations > 0, "suggestions": suggestions
	}

func snapshot() -> Dictionary:
	return {
		"history": _history, "day": _day, "departures": _departures,
		"pending": pending, "reasons": reasons, "auto_raise": auto_raise, "auto_vacation": auto_vacation
	}.duplicate(true)

func restore(data: Dictionary) -> void:
	_history.assign(data.history.duplicate(true))
	_day = data.day
	_departures = data.departures
	pending.assign(data.pending)
	reasons.assign(data.reasons)
	auto_raise = data.auto_raise
	auto_vacation = data.auto_vacation
