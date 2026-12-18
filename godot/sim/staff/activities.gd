extends RefCounted

const Employee = preload("res://sim/staff/employee.gd")
const CATALOG = preload("res://sim/staff/activities/catalog.gd").DATA

var scheduled: Dictionary = {}
var proposal: String = ""
var result: Dictionary = {}
var discovered: Dictionary = {}
var _next_proposal: float = 120.0
var _decisions: Dictionary = {}
var _history: Dictionary = {}
var _last_visit: Dictionary = {}

func willing(id: String, employees: Dictionary, rng: RandomNumberGenerator) -> Array[int]:
	var participants: Array[int] = []
	var decisions: Dictionary = _decisions.get_or_add(id, {})
	for person: Employee in employees.values():
		if not decisions.has(person.id):
			var accepts: bool = person.player
			if not accepts:
				var refusal: float = person.grumpiness * 100.0 + rng.randi_range(1, 15)
				for modifier: Array in CATALOG[id].refusal:
					if modifier[0] in person.interests:
						if modifier[1] == "add":
							refusal += modifier[2]
						else:
							refusal *= modifier[2]
				accepts = refusal <= rng.randi_range(1, 100)
			decisions[person.id] = accepts
		if decisions[person.id]:
			participants.append(person.id)
	return participants

func schedule(id: String, now: float, employees: Dictionary, rng: RandomNumberGenerator,
		funds: int, auto: bool = false, on_the_house: bool = false) -> int:
	if not scheduled.is_empty() or not CATALOG.has(id):
		return 0
	var participants := willing(id, employees, rng)
	var price: int = participants.size() * CATALOG[id].price
	if price > funds or participants.is_empty():
		return 0
	scheduled = {"id": id, "date": floorf(now) + 1.0, "participants": participants,
		"auto": auto, "on_the_house": on_the_house}
	proposal = ""
	result.clear()
	return price

func remove_employee(id: int) -> int:
	_history.erase(id)
	_last_visit.erase(id)
	for decisions: Dictionary in _decisions.values():
		decisions.erase(id)
	if scheduled.is_empty() or id not in scheduled.participants:
		return 0
	scheduled.participants.erase(id)
	return CATALOG[scheduled.id].price

func new_month(now: float, employees: Dictionary, rng: RandomNumberGenerator,
		auto_approve: bool = false) -> String:
	if now < _next_proposal or employees.size() < 2 or not scheduled.is_empty():
		return ""
	if not auto_approve and rng.randi_range(1, 100) > 66:
		return ""
	var choices: Array[String] = []
	for id: String in CATALOG:
		var count := willing(id, employees, rng).size()
		if count > 0 and count >= CATALOG[id].minimum:
			choices.append(id)
	if choices.is_empty():
		return ""
	proposal = choices[rng.randi_range(0, choices.size() - 1)]
	if not auto_approve:
		_next_proposal = now + 240.0
	return proposal

func new_day(now: float, employees: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	_decisions.clear()
	if scheduled.is_empty() or now <= scheduled.date:
		return {}
	var id: String = scheduled.id
	var activity: Dictionary = CATALOG[id]
	var participants: Array = scheduled.participants
	var enjoyment: Dictionary = {}
	var total: float = 0.0
	var known: Dictionary = discovered.get_or_add(id, {})
	var findings: Array[String] = []
	var missing := maxi(0, activity.minimum - participants.size())
	for uid: int in participants:
		var person: Employee = employees[uid]
		var rating: float = activity.rating * rng.randf_range(activity.low, activity.high)
		rating *= 1.0 - missing * activity.penalty
		for interest: String in person.interests:
			if activity.interests.has(interest):
				rating *= activity.interests[interest]
				if not known.has(interest):
					findings.append(interest)
					known[interest] = true
		var history: Dictionary = _history.get(uid, {})
		if history.has(id):
			var elapsed: float = now - history[id]
			if elapsed < activity.repeat_days:
				rating *= 1.0 - minf(elapsed / activity.repeat_days, activity.reduction)
		if not scheduled.on_the_house:
			rating *= activity.self_pay
		var since_last: float = now - _last_visit.get(uid, 0.0)
		if since_last < 40.0:
			rating *= maxf(0.1, log(since_last) / log(40.0))
		total += rating
		enjoyment[uid] = rating
		for subject: String in activity.knowledge:
			var bounds: Array = activity.knowledge[subject]
			var gain := rng.randi_range(bounds[0], bounds[1])
			person.knowledge[subject] = mini(1000, person.knowledge.get(subject, 0) + gain)
		if activity.teamwork > 0:
			person.increase_skill("teamwork", rating * activity.teamwork)
		var new_interest: String = activity.new_interest
		if not new_interest.is_empty() and new_interest not in person.interests and person.interests.size() < 2:
			if rng.randi_range(1, 100) <= 33 and "pacifism" not in person.interests:
				person.interests.append(new_interest)
		person.add_drive(rating / 2.5)
		person.days_without_vacation = maxf(0.0, person.days_without_vacation - rating * 0.15)
	# The studio records the visit for the entire payroll, including those who declined.
	for uid: int in employees:
		var history: Dictionary = _history.get_or_add(uid, {})
		history[id] = now
		_last_visit[uid] = now
	result = {"id": id, "enjoyment": enjoyment, "auto": scheduled.auto,
		"average_drive": ceili(total / 2.5 / participants.size()), "discoveries": findings}
	scheduled.clear()
	return result

func snapshot() -> Dictionary:
	return {"scheduled": scheduled, "proposal": proposal, "result": result,
		"next": _next_proposal, "decisions": _decisions, "history": _history,
		"last": _last_visit, "known": discovered}.duplicate(true)

func restore(data: Dictionary) -> void:
	var state := data.duplicate(true)
	scheduled = state.scheduled
	proposal = state.proposal
	result = state.result
	_next_proposal = state.next
	_decisions = state.decisions
	_history = state.history
	_last_visit = state.last
	discovered = state.known
