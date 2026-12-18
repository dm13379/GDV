extends RefCounted

signal refund(amount: int)
signal offer_sent(role: String)
signal listing_expired(role: String)
signal unpaid(id: int)
signal offer_resolved(id: int, accepted: bool)
signal activity_proposed(activity: String)
signal activity_finished(result: Dictionary)
signal retirement_notice(title: String, body: String)
signal founder_retiring

const Employee = preload("res://sim/staff/employee.gd")
const Recruitment = preload("res://sim/staff/recruitment.gd")
const Activities = preload("res://sim/staff/activities.gd")

var recruitment := Recruitment.new()
var dialogue := preload("res://sim/staff/dialogue.gd").new()
var management := preload("res://sim/staff/management.gd").new()
var job_accept_chance: float = -1.0
var floors: Dictionary = {}
var activities := Activities.new()
var employees: Dictionary[int, Employee] = {}
var founder: Employee
var founder_pending := false
var candidates: Dictionary[int, Employee] = {}
var offers: Array[int] = []
var teams: Dictionary[int, String] = {1: "Team 1"}
var absent: Dictionary = {}
var training: Dictionary = {}
var positions: Dictionary = {}
var paths: Dictionary = {}
var salary_multiplier: float = 1.0
var auto_practice := false
var auto_spend := false:
	set(enabled):
		auto_spend = enabled
		if enabled:
			for person: Employee in employees.values():
				person.spend_points(_rng)
var _retire := true
var _speed: Dictionary = {}
var _days_left: Dictionary = {}
var _last_paid: Dictionary = {}
var _next_id: int = 1
var _next_team: int = 2
var _day: int = 0
var _rng: RandomNumberGenerator
var _office: RefCounted
var _seats: Array[Vector3i] = []

func setup(rng: RandomNumberGenerator, multiplier: float = 1.0, scenario: Dictionary = {}) -> void:
	bind_rng(rng)
	salary_multiplier = multiplier
	_retire = scenario.get("retire", true)
	job_accept_chance = scenario.get("job_accept_chance", -1.0)
	# New games create the visible roles' applicants before the studio owner.
	for role: String in Recruitment.ROLES:
		add_candidate(recruitment.generate(rng, role))
	var player := recruitment.player_config(rng)
	var design: Dictionary = scenario.get("player", {})
	if not design.is_empty():
		_apply_design(player, design)
	player.age = scenario.get("player_age", player.age)
	player.retirement_age = rng.randi_range(55, 65)
	player.learning_speed = scenario.get("learning_multiplier", 3.0)
	if scenario.get("skill_level", 0) > 0:
		for skill: String in player.skills:
			player.skills[skill] = scenario.skill_level
	employ(player)
	founder.gain_interest_knowledge(rng, true)
	for person: Dictionary in scenario.get("employees", []):
		employ(recruitment.generate(rng, person.role, 0, 1988, 1, 8, person.level))

func bind_rng(rng: RandomNumberGenerator) -> void:
	_rng = rng
	dialogue.bind(self, rng)

func _create(config: Dictionary) -> Employee:
	var person := Employee.new()
	config = config.duplicate()
	config.difficulty_salary = salary_multiplier
	person.setup(_next_id, config)
	_next_id += 1
	return person

func add_candidate(config: Dictionary) -> int:
	var person := _create(config)
	candidates[person.id] = person
	_days_left[person.id] = config.days_left if config.has("days_left") else _rng.randi_range(7, 28)
	return person.id

func accept_listing(id: int) -> bool:
	var data := recruitment.remove_candidate(id)
	if data.is_empty():
		return false
	var person := Employee.new()
	person.restore(data)
	_join(person)
	return true

func employ(config: Dictionary) -> int:
	var person := _create(config)
	_join(person)
	return person.id

func _join(person: Employee) -> void:
	var id := person.id
	employees[id] = person
	person.level_gained.connect(_level_up.bind(id))
	if person.player:
		founder = person
	person.team = 1
	person.hired = _day
	floors[id] = 1
	_speed[id] = _rng.randi_range(72, 108)
	_last_paid[id] = _day
	if _office:
		positions[id] = Vector2(_office.entrance())
		_find_desk(id)
	dialogue.join(person, _day)
	management.on_hired(self, id)

func _level_up(id: int) -> void:
	if auto_spend:
		employees[id].spend_points(_rng)

func hire(id: int) -> bool:
	if not candidates.has(id) or offers.has(id):
		return false
	offers.append(id)
	offer_sent.emit(candidates[id].role)
	return true

func withdraw(id: int) -> bool:
	if not offers.has(id):
		return false
	offers.erase(id)
	return true

func fire(id: int) -> bool:
	if not employees.has(id) or employees[id].player:
		return false
	_remove_employee(id)
	return true

func _remove_employee(id: int) -> void:
	var amount := activities.remove_employee(id)
	dialogue.remove(id)
	employees[id].level_gained.disconnect(_level_up.bind(id))
	management.on_left(id)
	for index: Dictionary in [employees, absent, training, positions, paths, floors, _speed, _last_paid]:
		index.erase(id)
	if amount > 0:
		refund.emit(amount)

static func valid_character(config: Dictionary) -> bool:
	var attributes: Dictionary = config.get("attributes", {})
	var points := 16
	for key: String in attributes:
		if key not in ["intelligence", "vision", "charisma", "speed"] or attributes[key] < 0 or attributes[key] > 10:
			return false
		points -= int(attributes[key])
	var traits: Array = config.get("traits", [])
	var interests: Array = config.get("interests", [])
	if points < 0 or traits.size() > 2 or interests.size() > 2:
		return false
	for trait_id: String in traits:
		if trait_id not in ["hyper", "perfectionist", "silver_tongue", "bug_magnet"] or traits.count(trait_id) > 1:
			return false
	for interest: String in interests:
		if not Employee.INTEREST_KNOWLEDGE.has(interest) or interests.count(interest) > 1:
			return false
	return true

static func _apply_design(person: Dictionary, config: Dictionary) -> void:
	for key: String in ["full_name", "female", "appearance"]:
		if config.has(key):
			person[key] = config[key]
	for key: String in config.get("attributes", {}):
		person.attributes[key] = int(config.attributes[key])
		person.attribute_points -= int(config.attributes[key])
	person.traits = config.get("traits", [])
	person.interests = config.get("interests", [])

func succeed_founder(config: Dictionary) -> bool:
	if not founder_pending or not valid_character(config):
		return false
	var successor := recruitment.player_config(_rng)
	_apply_design(successor, config)
	successor.retirement_age = _rng.randi_range(55, 65)
	successor.learning_speed = 1.0
	for skill: String in successor.skills:
		successor.skills[skill] = 40
	founder_pending = false
	_remove_employee(founder.id)
	employ(successor)
	founder.gain_interest_knowledge(_rng, true)
	return true

func available(id: int) -> bool:
	return employees.has(id) and not absent.has(id)

func can_research(id: int) -> bool:
	return available(id) and not training.has(id) and not management.tasks.has(id)

func leave(id: int, days: int) -> bool:
	if not available(id) or days <= 0:
		return false
	absent[id] = days
	return true

func team_members(team: int = 1) -> Array[Employee]:
	var members: Array[Employee] = []
	for person: Employee in employees.values():
		if person.team == team:
			members.append(person)
	return members

func create_team(title: String) -> int:
	title = title.strip_edges()
	if title.is_empty() or title in teams.values():
		return 0
	teams[_next_team] = title
	_next_team += 1
	return _next_team - 1

func rename_team(team: int, title: String) -> bool:
	title = title.strip_edges()
	if not teams.has(team) or title.is_empty() or title in teams.values():
		return false
	teams[team] = title
	return true

func disband(team: int) -> bool:
	if team == 1 or not teams.erase(team):
		return false
	management.assignments.erase(team)
	for person: Employee in team_members(team):
		person.team = 1
	return true

func assign_team(id: int, team: int) -> bool:
	if not employees.has(id) or not teams.has(team):
		return false
	employees[id].team = team
	return true

func team_efficiency(team: int = 1) -> float:
	var members := team_members(team)
	var boost: float = management.boost(self, team)
	if members.size() <= 1:
		return boost
	var teamwork := 0.0
	var charisma := 0.0
	for person: Employee in members:
		teamwork += person.skills.teamwork
		charisma += person.attributes.charisma
	teamwork /= members.size()
	var factor := lerpf(0.8, 1.0, teamwork / 30.0) if teamwork < 30.0 else lerpf(1.0, 1.2, (teamwork - 30.0) / 70.0)
	return factor * (1.0 + 0.25 * charisma / members.size() / 10.0) * boost

func room_size(id: int) -> int:
	return _office.room_size(employees[id].desk, employees) if _office else 0

func desk_levels() -> Array[int]:
	return _office.desk_levels()

func desk_offices() -> Array[int]:
	return _office.desk_offices()

func book_boosts(id: int) -> Dictionary:
	var person := employees[id]
	if person.desk < 0:
		return {}
	var boosts: Dictionary = _office.book_boosts(desk_offices()[person.desk]).duplicate()
	if "bookworm" in person.traits:
		# setBookExperienceGainModifier adds the trait's 1.1 to the initial 1.
		for skill: String in boosts:
			if boosts[skill] > 1.0:
				boosts[skill] *= 2.1
	return boosts

func set_office(office: RefCounted) -> void:
	if _office == office:
		return
	if _office:
		_office.layout_changed.disconnect(_refresh_desks)
	_office = office
	_office.layout_changed.connect(_refresh_desks)
	_seats = office.desk_positions()
	for id: int in employees:
		if not positions.has(id):
			positions[id] = Vector2(office.entrance())
			_find_desk(id)

func _refresh_desks() -> void:
	var current: Array[Vector3i] = _office.desk_positions()
	if current == _seats:
		return
	for person: Employee in employees.values():
		if person.desk >= 0:
			person.desk = current.find(_seats[person.desk])
			if person.desk < 0:
				assign_desk(person.id, -1)
	var added := false
	for seat: Vector3i in current:
		if not _seats.has(seat):
			added = true
			break
	_seats = current
	if added:
		for person: Employee in employees.values():
			if person.desk < 0:
				_find_desk(person.id)

func _find_desk(id: int) -> void:
	for desk: int in _office.desk_positions().size():
		if assign_desk(id, desk):
			break

func assign_desk(id: int, desk: int) -> bool:
	if not employees.has(id) or not _office or desk < -1:
		return false
	if desk == -1:
		paths.erase(id)
		training.erase(id)
	else:
		var desks: Array[Vector3i] = _office.desk_positions()
		if desk >= desks.size():
			return false
		for other: Employee in employees.values():
			if other.id != id and other.desk == desk:
				return false
		# workplace_object_base.assignEmployee places the employee directly in the chair.
		positions[id] = Vector2(desks[desk].x, desks[desk].y)
		floors[id] = desks[desk].z
		paths.erase(id)
	employees[id].desk = desk
	return true

func walk_to(id: int, target: Vector3i) -> bool:
	if not available(id) or not _office:
		return false
	var point := Vector2i(Vector2(positions[id]).round())
	var start := Vector3i(point.x, point.y, floors[id])
	var route: Array[Vector3i] = _office.find_route(start, target)
	if route.is_empty():
		return false
	paths[id] = route
	return true

func practice(id: int, skill: String) -> bool:
	if not available(id) or management.tasks.has(id) or employees[id].desk < 0 or not employees[id].skills.has(skill):
		return false
	training[id] = {"skill": skill, "remaining": 25, "interval": _rng.randf_range(1.0, 2.0)}
	return true

func advance(delta: float, office: RefCounted) -> void:
	if _office != office:
		set_office(office)
	for id: int in paths.keys():
		if absent.has(id):
			continue
		var distance := delta * float(_speed[id]) / 48.0
		var route: Array = paths[id]
		var point: Vector2 = positions[id]
		while distance > 0.0 and not route.is_empty():
			var tile: Vector3i = route.front()
			var target := Vector2(tile.x, tile.y)
			var length := point.distance_to(target)
			point = point.move_toward(target, distance)
			distance -= length
			if distance >= 0.0:
				floors[id] = tile.z
				route.pop_front()
		positions[id] = point
		if route.is_empty():
			paths.erase(id)
	for id: int in training.keys():
		if absent.has(id) or paths.has(id):
			continue
		var person := employees[id]
		var task: Dictionary = training[id]
		var skill: String = task.skill
		task.interval -= delta * person.efficiency(skill)
		while task.interval <= 0.0:
			var gain := minf(person.max_skill_level(skill) * 0.8, person.skills[skill])
			var amount := _rng.randi_range(30, 40) + gain * 2.0
			if person.skills[skill] < person.max_skill_level(skill):
				amount *= float(book_boosts(id).get(skill, 1.0))
			person.increase_skill(skill, amount, 1, "practice_skill")
			task.remaining -= 1
			if task.remaining == 0:
				training.erase(id)
				break
			task.interval += _rng.randf_range(1.5, 2.0)

func on_day(day: int, rng: RandomNumberGenerator, funds: float = 0, reputation: float = 0) -> void:
	_day = day
	dialogue.before_day(day)
	var desks: Array[int] = []
	for person: Employee in employees.values():
		if absent.has(person.id):
			absent[person.id] -= 1
			if absent[person.id] <= 0:
				absent.erase(person.id)
		if person.desk >= 0 and available(person.id):
			desks.append(person.desk)
	var effects: Dictionary = _office.drive_effects(desks) if _office else {}
	for person: Employee in employees.values():
		var bonus: Vector2 = effects.get(person.desk, Vector2.ZERO)
		var loss := 1.75 if "workaholic" in person.traits else 1.0
		var regen := maxf(0.0, (2.0 - 0.25 * person.denied_raises * loss + bonus.x) * dialogue.recovery(person.id))
		var fatigue := person.days_without_vacation * loss / 60.0
		if person.desk < 0:
			fatigue *= 0.2
		person.add_drive(1.0 if person.player else maxf(-1.0, regen - fatigue))
		if available(person.id):
			person.days_without_vacation += 1
		dialogue.update(person, bonus.y)
	management.on_day(self, day)
	var years := floori(day / 240.0)
	if candidates.size() < 25:
		add_candidate(recruitment.generate(rng, "", years, 1988 + years, floori(day % 240 / 20.0) + 1))
	for id: int in candidates.keys():
		var applicant := candidates[id]
		if withdraw(id):
			var chance := recruitment.accept_chance(applicant.role, applicant.skills, reputation, funds)
			if job_accept_chance >= 0.0:
				chance = job_accept_chance
			var accepted := rng.randf_range(1.0, 100.0) < chance
			if accepted:
				_join(applicant)
			offer_resolved.emit(id, accepted)
		else:
			_days_left[id] -= 1
			if _days_left[id] > 0:
				continue
		candidates.erase(id)
		_days_left.erase(id)
	for role: String in recruitment.advance_listings(rng, 1988 + years, floori(day % 240 / 20.0) + 1, _create):
		listing_expired.emit(role)
	var activity_result := activities.new_day(day, employees, rng)
	if not activity_result.is_empty():
		activity_finished.emit(activity_result)

func salaries(now: float = -1.0) -> Array[int]:
	var result: Array[int] = []
	for person: Employee in employees.values():
		var fraction := (now - float(_last_paid[person.id])) / 20.0 if now >= 0 else 1.0
		result.append(roundi(person.salary * fraction))
	return result

func on_week(development: RefCounted) -> void:
	for person: Employee in employees.values():
		person.gain_interest_knowledge(_rng)
	if not auto_practice:
		return
	var busy: Dictionary = {}
	for project: Dictionary in development.games.values() + development.engines.projects.values():
		for task: Dictionary in project.get("tasks", []):
			if not task.complete and task.stage == project.stage and task.assignee != null:
				busy[task.assignee] = true
	for person: Employee in employees.values():
		var id := person.id
		if busy.has(id) or not can_research(id) or development.research.active.has(id) or development.testing.occupied(id):
			continue
		var skills: Array = [Recruitment.MAIN_SKILL[person.role]] if Recruitment.MAIN_SKILL.has(person.role) else Employee.BOOSTS.keys()
		for skill: String in skills:
			if person.skills[skill] < person.max_skill_level(skill):
				practice(id, skill)
				break

func on_month(rng: RandomNumberGenerator, unpaid_from: int = -1, now: float = -1.0, paid: bool = true, auto_activity: bool = false) -> void:
	if now < 0:
		now = _day
	if paid:
		var amounts := salaries(now)
		var index := 0
		for person: Employee in employees.values():
			if unpaid_from < 0 or index < unpaid_from:
				person.funds += amounts[index]
				_last_paid[person.id] = now
			elif not person.player and rng.randi_range(1, 100) <= 5:
				dialogue.unpaid(person.id)
				unpaid.emit(person.id)
				break
			index += 1
	if _retire:
		for person: Employee in employees.values():
			if person.age + floori((now - person.hired) / 240.0) < person.retirement_age:
				continue
			if person.player:
				if not founder_pending:
					founder_pending = true
					founder_retiring.emit()
			else:
				var message := tr("%s has retired from team '%s'.") % [person.full_name, teams[person.team]]
				fire(person.id)
				retirement_notice.emit(tr("Employee retired"), message)
	var proposal := activities.new_month(now, employees, rng, auto_activity)
	if not proposal.is_empty():
		activity_proposed.emit(proposal)

func snapshot() -> Dictionary:
	var state := {
		"employees": {}, "candidates": {}, "offers": offers, "teams": teams, "absent": absent,
		"floors": floors, "job_accept_chance": job_accept_chance,
		"dialogue": dialogue.snapshot(), "management": management.snapshot(),
		"retire": _retire, "auto_practice": auto_practice, "auto_spend": auto_spend,
		"founder_pending": founder_pending,
		"training": training, "positions": positions, "paths": paths, "speed": _speed,
		"days_left": _days_left, "last_paid": _last_paid, "day": _day, "next_id": _next_id,
		"next_team": _next_team, "salary_multiplier": salary_multiplier,
		"activities": activities.snapshot(), "recruitment": recruitment.snapshot()
	}
	for person: Employee in employees.values():
		state.employees[person.id] = person.snapshot()
	for person: Employee in candidates.values():
		state.candidates[person.id] = person.snapshot()
	return state.duplicate(true)

func restore(data: Dictionary) -> void:
	var state := data.duplicate(true)
	employees.clear()
	candidates.clear()
	_retire = state.retire
	founder_pending = state.founder_pending
	auto_practice = state.auto_practice
	auto_spend = state.auto_spend
	for id: int in state.employees:
		var person := Employee.new()
		person.restore(state.employees[id])
		employees[id] = person
		person.level_gained.connect(_level_up.bind(id))
		if person.player:
			founder = person
	for id: int in state.candidates:
		var person := Employee.new()
		person.restore(state.candidates[id])
		candidates[id] = person
	offers.assign(state.offers)
	teams.assign(state.teams)
	absent = state.absent
	floors = state.floors
	job_accept_chance = state.job_accept_chance
	dialogue.restore(state.dialogue)
	management.restore(state.management)
	training = state.training
	positions = state.positions
	paths = state.paths
	_speed = state.speed
	_days_left = state.days_left
	_last_paid = state.last_paid
	_day = state.day
	_next_id = state.next_id
	_next_team = state.next_team
	salary_multiplier = state.salary_multiplier
	activities.restore(state.activities)
	recruitment.restore(state.recruitment)
