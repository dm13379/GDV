extends RefCounted

const Employee := preload("res://sim/staff/employee.gd")
const Recruitment := preload("res://sim/staff/recruitment.gd")
const LEAK_ANSWERS: Array[String] = [
	"Reassure that the game will be good.",
	"Assert that the game will get even better.",
	"Thank everyone for providing feedback.",
	"Make a public warning directed at whoever leaked the game."
]
const RESPONSE_FACTORS := [[0.2, 0.0, -0.1], [-0.05, 0.5, 0.25], [-0.1, 0.25, 1.0], [0.0, 0.0, 0.0]]
const ODDS := [22222, 142857, 28423, 15000, 10000, 40000, 42128, 194856]
const DEATH_TEXT := [
	["NAME has been found killed. It seems they were beaten to death.", "NAME has died. They fell victim to a robbery.", "NAME was found dead. The exact reason for their death is unknown."],
	["NAME has been struck by lightning and has, unfortunately, passed away.", "NAME has died after being struck by lightning."],
	["In an unfortunate turn of events, NAME got caught up in a housefire and has died."],
	["NAME was hit by a car and, unfortunately, has passed away."],
	["NAME has been combating depression for a very long time, but unfortunately, has succumbed to it and took their own life."],
	["NAME has had health complications as of late, and has decided to leave the studio to take care of their own health."],
	["NAME has fallen down a flight of stairs and died."],
	["A terror attack was carried out nearby recently. NAME was unfortunate enough to be where it happened and has been one of the victims."]
]
const HOSPITAL_TEXT := {
	0: "NAME has been found brutally beaten. They will have to spend a month in the hospital under intensive care.",
	1: "NAME has been struck by lightning, but has survived. They will have to spend a week in the hospital.",
	2: "NAME got caught up in a housefire, but managed to get out in time. They will have to spend a week in a hospital under medical care.",
	3: "NAME was hit by a car, and will have to spend a month in the hospital.",
	7: "A terror attack was carried out nearby recently. NAME was unfortunate enough to be where it happened and has been one of the victims, but has survived."
}

var facts: Dictionary = {}
var cooldowns: Dictionary = {}
var pending: Dictionary = {}

func snapshot() -> Dictionary:
	return {"facts": facts.duplicate(true), "cooldowns": cooldowns.duplicate(), "pending": pending.duplicate()}

func restore(data: Dictionary) -> void:
	facts = data.facts.duplicate(true)
	cooldowns = data.cooldowns.duplicate()
	pending = data.pending.duplicate()

func advance(period: String, context: Dictionary, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var staff: Object = context.get("staff")
	var employees: Array = []
	var coworkers: Array[Dictionary] = []
	if staff:
		for employee: RefCounted in staff.employees.values():
			var profile := {"id": employee.id, "full_name": employee.full_name, "player": employee.player,
				"role": employee.role, "age": employee.age, "funds": employee.funds, "drive": employee.drive,
				"nationality": employee.get("nationality"), "available": staff.available(employee.id)}
			employees.append(profile)
	else:
		employees = context.get("employees", [])
	for person: Dictionary in employees:
		if person.player:
			continue
		coworkers.append(person)
		if not facts.has(person.id):
			facts[person.id] = {
				"parent_death": rng.randi_range(1, 100) <= 20 + maxi(person.age - 20, 0) * 1.75,
				"suicide": rng.randi_range(1, 4000) == 1,
				"health": rng.randi_range(1, 1000) == 1
			}
	var now: float = context.get("time", 0.0)
	if period in ["week", "year"] and not pending.is_empty():
		if coworkers:
			_respond(context, coworkers, rng, result)
		pending.clear()
	match period:
		"day":
			if rng.randi_range(1, 10000) == 1:
				_leave(coworkers, now, false, rng, result)
			if rng.randi_range(1, 1000) == 1:
				_leave(coworkers, now, true, rng, result)
		"month":
			if rng.randi_range(1, 1500) == 1:
				var candidates: Array[Dictionary] = []
				for person: Dictionary in coworkers:
					if not person.get("available", true):
						continue
					var chance: float = 10 + person.funds / 20000.0 if person.funds >= 40000 else 0
					if rng.randi_range(1, 30000) <= chance and not facts[person.id].has("own_goals"):
						candidates.append(person)
				if candidates:
					var worker: Dictionary = candidates[rng.randi_range(0, candidates.size() - 1)]
					facts[worker.id].own_goals = true
					result.append(_departure(worker, true))
		"week":
			if employees:
				var target: Dictionary = employees[rng.randi_range(0, employees.size() - 1)]
				if not target.player:
					_accident(target, rng, result)
					if target.get("dead", false):
						coworkers.erase(target)
			if rng.randi_range(1, 1000) == 1:
				var engineers: Array[Dictionary] = []
				for person: Dictionary in coworkers:
					if person.role == "software_engineer":
						engineers.append(person)
				if engineers:
					var engineer: Dictionary = engineers[rng.randi_range(0, engineers.size() - 1)]
					result.append(_departure(engineer, false))
			if coworkers and now > cooldowns.get("leak", -INF) and rng.randi_range(1, 2000) == 1:
				_leak(context, coworkers, now, rng, result)
			var reputation: float = context.market.reputation if context.get("market") else context.get("reputation", 0)
			if reputation > 100 and now >= cooldowns.get("fan", -INF):
				_fan(context, coworkers, now, rng, result)
	if staff:
		for incident: Dictionary in result:
			if incident.has("days"):
				staff.leave(incident.employee_id, incident.days)
			if incident.has("learning_speed"):
				staff.employees[incident.employee_id].learning_modifier = incident.learning_speed
			if incident.get("dead", false):
				staff.fire(incident.employee_id)
	return result

func _leave(people: Array[Dictionary], now: float, sick: bool, rng: RandomNumberGenerator, result: Array[Dictionary]) -> void:
	var eligible: Array[Dictionary] = []
	var key := "fall_ill" if sick else "parent_death"
	for person: Dictionary in people:
		var record: Dictionary = facts[person.id]
		if not person.get("available", true) or record.get(key, false):
			continue
		if sick and record.get("immunity", -INF) >= now:
			continue
		eligible.append(person)
	if eligible.is_empty():
		return
	var target: Dictionary = eligible[rng.randi_range(0, eligible.size() - 1)]
	var days := rng.randi_range(5, 10) if sick else 2
	target.available = false
	facts[target.id][key] = true
	if sick and rng.randi_range(1, 100) <= 50:
		facts[target.id].immunity = now + 20 + days
	var title := "Illness" if sick else "Death of relative"
	var text := "%s has fallen ill.\nHe has taken sick leave and will be back in office in %d days." if sick else "A relative of %s has died. They have taken leave for %d days."
	result.append({"id": key, "title": title, "text": text % [target.full_name, days], "employee_id": target.id, "days": days})

func _accident(target: Dictionary, rng: RandomNumberGenerator, result: Array[Dictionary]) -> void:
	var causes := [0, 1, 2, 3, 6, 7]
	if facts[target.id].suicide:
		causes.append(4)
	if facts[target.id].health:
		causes.append(5)
	var count := 2 if rng.randi_range(1, 100) <= 30 else 1
	for attempt in count:
		var cause: int = causes.pop_at(rng.randi_range(0, causes.size() - 1))
		var odds: int = ODDS[cause]
		if cause == 4:
			var multiplier := 1.5 if target.get("nationality", "") == "finnish" else 1.0
			odds = int(odds - 10 * (100 - target.drive) * multiplier)
		if rng.randi_range(1, maxi(1, odds)) != 1:
			continue
		var event := {"id": "employee_death", "employee_id": target.id, "cause": cause + 1}
		var hospital := false
		match cause:
			0, 3:
				hospital = rng.randi_range(1, 100) <= 80
			1:
				hospital = rng.randi_range(1, 100) > 80
			2:
				if rng.randi_range(1, 100) > 30:
					if rng.randi_range(1, 100) > 40:
						event.title = "Employee caught in housefire"
						event.text = target.full_name + " got caught up in a housefire, but managed to get out unscathed."
						result.append(event)
						continue
					hospital = true
			7:
				hospital = rng.randi_range(1, 100) <= 20
		if hospital:
			event.title = "Employee Hospitalised"
			event.days = 5 if cause in [1, 2] else 20
			event.text = HOSPITAL_TEXT[cause].replace("NAME", target.full_name)
			if cause == 1 and rng.randi_range(1, 100) <= 90:
				event.learning_speed = rng.randf_range(2, 3.5)
			result.append(event)
		else:
			event.title = "Employee has left studio" if cause == 5 else "Employee has died"
			var messages: Array = DEATH_TEXT[cause]
			event.text = messages[rng.randi_range(0, messages.size() - 1)].replace("NAME", target.full_name)
			target.dead = true
			event.dead = true
			result.append(event)
			break

func _leak(context: Dictionary, people: Array[Dictionary], now: float, rng: RandomNumberGenerator, result: Array[Dictionary]) -> void:
	var games: Array[Dictionary] = []
	for game: Dictionary in context.get("games", []):
		if not game.get("release_date"):
			games.append(game)
	var development: Object = context.get("development")
	if development and development.active and development.active.get("engine"):
		games.append(development.active)
	if games.is_empty():
		return
	var project: Dictionary = games[rng.randi_range(0, games.size() - 1)]
	var completion: float = float(project.finished_work) / project.required_work
	var rating: float = development.reviews.evaluate(project).rating if development else project.rating
	var distance := absf(rating - 10.0 * completion)
	var loss: float = project.popularity * maxf(0.0, (distance - 2) / 10)
	var speaker: Dictionary = people[rng.randi_range(0, people.size() - 1)]
	if loss == 0:
		return
	project.popularity -= loss
	cooldowns.leak = now + 720
	# 原版平均分支同时要求距离 <= 6 和 > 8，实际只能进入低分或高分分支。
	var quality := 1 if distance >= 4 else 3
	var reaction := "the game is not good." if quality == 1 else "the game is good. There are very few people that don't like what they've played."
	result.append({"id": "game_leak", "title": "Game leak", "text": "Judging by what people are saying about the game on the internet, " + reaction, "game_id": project.id, "employee_id": speaker.id, "dialogue": "game_leak_question_start", "quality": quality, "loss": loss, "options": LEAK_ANSWERS.duplicate()})

func _respond(context: Dictionary, people: Array[Dictionary], rng: RandomNumberGenerator, result: Array[Dictionary]) -> void:
	var game: Dictionary = {}
	if context.get("development"):
		var development: Object = context.development
		if development.active.get("id") == pending.game_id:
			game = development.active
		else:
			game = development.released.get(pending.game_id, {})
	else:
		for project: Dictionary in context.get("games", []):
			if project.id == pending.game_id:
				game = project
				break
	if game.is_empty() or game.get("scrapped", false):
		return
	var speaker: Dictionary = people[rng.randi_range(0, people.size() - 1)]
	game.popularity += pending.popularity_delta
	var text := "Public response to %s changed its popularity by %+d points." % [game.name, pending.popularity_delta]
	var event := {"id": "game_leak_response_event", "title": "Response Reaction", "text": text,
		"dialogue": "game_leak_question_community_response_start", "employee_id": speaker.id}
	event.merge(pending)
	result.append(event)

func _fan(context: Dictionary, people: Array[Dictionary], now: float, rng: RandomNumberGenerator, result: Array[Dictionary]) -> void:
	var staff: Object = context.get("staff")
	var status: String = context.get("workplace_status", "")
	if staff and context.get("office"):
		var levels := 0
		for building: Variant in context.office.buildings:
			if building.owned:
				levels = maxi(levels, building.levels.size())
		var desks := 0
		for floor_index in levels:
			desks += context.office.workstations(floor_index + 1).size()
		if desks == 0:
			return
		var free: int = desks - staff.employees.size()
		status = "all_in_use" if free == 0 else ("max_work_offers" if free <= staff.offers.size() else "available")
	if status not in ["available", "all_in_use", "max_work_offers"] or rng.randi_range(1, 300) != 1 or people.is_empty():
		return
	var speaker: Dictionary = people[rng.randi_range(0, people.size() - 1)]
	var role: String = Recruitment.ROLES[rng.randi_range(0, Recruitment.ROLES.size() - 1)]
	var recruitment: Recruitment = staff.recruitment if staff else Recruitment.new()
	var year: int = context.get("year", 1988)
	var candidate: Dictionary = recruitment.generate(rng, role, year - 1988, year, context.get("month", 1), 20)
	var fan := Employee.new()
	fan.setup(0, candidate)
	candidate.salary = fan.salary
	candidate.base_salary = -200
	cooldowns.fan = now + 120
	result.append({"id": "fan_wants_to_work", "title": "Fan wants to work", "text": "Hey boss, a fan just came by and said he wants to work for us.",
		"dialogue": "fan_wants_to_work_start", "employee_id": speaker.id, "no_workplaces": status != "available", "fan": candidate,
		"options": ["Really? Tell me more.", "Sorry, I don't have time for this at the moment. [DECLINE]"]})

func _fan_choice(item: Dictionary, index: int, staff: Object) -> Dictionary:
	var page := item.duplicate()
	var candidate: Dictionary = item.fan
	if (item.dialogue == "decision" and index == 1) or (item.dialogue == "decline" and index == 0):
		return {"employee_id": staff.employ(candidate)}
	if item.dialogue in ["decline", "end"] and index == 1:
		return {}
	if index == 0:
		page.text = "Their name is %s, they are %s, and they're asking for $%d per month." % [candidate.full_name, candidate.role, candidate.salary]
		if item.dialogue == "decision":
			for skill: String in candidate.skills:
				page.text += "\n%s  %d" % [skill, candidate.skills[skill]]
		page.options = ["[OPEN EMPLOYEE INFO MENU]", "Alright, let's hire him. [ACCEPT]", "I don't think he'd be a valuable asset. [DECLINE]"]
		page.dialogue = "decision"
	else:
		page.dialogue = "decline" if item.dialogue == "decision" else "end"
		page.text = "Are you sure? This might be the only time we see or hear of him."
		page.options = ["Alright, let's hire him. [ACCEPT]" if page.dialogue == "decline" else "Alright, tell me about this person.", "I'm sure. [DECLINE]"]
	return page

func _departure(person: Dictionary, own: bool) -> Dictionary:
	return {"id": "pursue_own_goals" if own else "work_in_other_field", "title": person.full_name,
		"text": "I'm leaving the studio.", "employee_id": person.id, "options": ["Is something wrong?", "Good luck!"]}

func _departure_choice(item: Dictionary, index: int, context: Dictionary) -> Dictionary:
	if index == 1:
		return {"left": context.staff.fire(item.employee_id)}
	var own: bool = item.id == "pursue_own_goals"
	if not item.get("convince", false):
		var page := item.duplicate()
		page.convince = true
		page.text = "I want to develop my own games." if own else "I want to work in another field."
		page.options = ["Are you sure you want to leave? [CONVINCE TO STAY]", "Good luck!"]
		return page
	var chance := 0.0
	for employee: Employee in context.staff.employees.values():
		if employee.player:
			var bonus := 10.0 if own else 20.0
			chance = bonus if "silver_tongue" in employee.traits else 0.0
			chance += employee.attributes.charisma * (2 if own else 6)
			chance += employee.knowledge.get("public_speaking", 0) * bonus / 1000.0
			break
	var stays: bool = context.rng.randi_range(1, 100) <= minf(chance, 40 if own else 90)
	if not stays:
		context.staff.fire(item.employee_id)
	return {"title": item.title, "text": "I'll stay." if stays else "I'm leaving."}

func choose(item: Dictionary, index: int, context: Dictionary = {}) -> Dictionary:
	if item.id == "fan_wants_to_work":
		return _fan_choice(item, index, context.staff)
	if item.id in ["pursue_own_goals", "work_in_other_field"]:
		return _departure_choice(item, index, context)
	var change := ceili(item.loss * RESPONSE_FACTORS[index][item.quality - 1])
	var response := {"game_id": item.game_id, "popularity_delta": change, "player_response": index + 1, "quality": item.quality}
	if index != 3:
		pending = response.duplicate()
	else:
		response.title = "Response Reaction"
		response.text = "You've decided to play it safe and simply issue a warning to whoever was responsible for leaking the game.\n\nThe game project has not regained, nor lost any additional popularity."
	return response
