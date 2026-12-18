extends RefCounted

const Recruitment = preload("res://sim/staff/recruitment.gd")
const Employee = preload("res://sim/staff/employee.gd")
const Slander = preload("res://sim/market/rivals/slander.gd")
const WEIGHTS := {"software": 1.0, "sound": 0.7, "graphics": 0.7, "concept": 0.5, "management": 0.2, "writing": 0.6}


static func setup(c: Dictionary, cfg: Dictionary, day: float, rng: RandomNumberGenerator) -> void:
	c.staff = []
	c.salaries = 0
	c.next_hire = 0.0
	c.first_payment_done = false
	c.spent_in_salaries = 0
	c.next_employee = 1
	var generator := Recruitment.new()
	for spec: Dictionary in cfg.startingEmployees:
		for i: int in int(spec.get("repeatFor", 1)):
			var level: int = rng.randi_range(spec.level[0], spec.level[1]) if spec.level is Array else int(spec.level)
			_hire(c, cfg, generator.generate(rng, spec.role, 0, 1988, 1, 8, level), day, rng)
	_ceo(c, cfg, day, rng, generator)
	c.names = generator.snapshot()


static func _ceo(c: Dictionary, cfg: Dictionary, day: float, rng: RandomNumberGenerator, generator: Recruitment) -> void:
	var boss := generator.generate(rng, "ceo", 0, 1988, 1, 8, cfg.ceoLevel)
	boss.age = 20
	boss.base_salary = 0
	boss.unfinalized_salary = 0.0
	boss.salary = 0
	for key: String in Employee.BOOSTS:
		boss.skills[key] = int(cfg.ceoSkillLevels)
	_hire(c, cfg, boss, day, rng)


static func _hire(c: Dictionary, cfg: Dictionary, emp: Dictionary, day: float, rng: RandomNumberGenerator) -> void:
	if not emp.has("salary"):
		var worker := Employee.new()
		worker.setup(c.next_employee, emp)
		emp.salary = worker.salary
	emp.id = "%s:%d" % [c.id, c.next_employee]
	c.next_employee += 1
	emp.hired = day
	emp.hire_reputation = c.reputation
	emp.last_paycheck = day
	emp.ceo = emp.role == "ceo"
	emp.funds = emp.get("funds", 0)
	if not emp.ceo:
		for other: Dictionary in c.staff:
			if other.role == emp.role:
				if rng.randi_range(1, 100) <= 50:
					var window: Array = cfg.employeeCirculation.leaveTime
					emp.leave_day = day + rng.randi_range(window[0], window[1])
				break
	c.salaries += emp.salary
	c.staff.append(emp)


static func on_month(c: Dictionary, cfg: Dictionary, day: float, rng: RandomNumberGenerator, job_seekers: Array = []) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if c.first_payment_done:
		for emp: Dictionary in c.staff.duplicate():
			var pay := roundi((day - emp.last_paycheck) / 20.0 * emp.salary)
			c.funds -= pay
			c.spent_in_salaries += pay
			emp.funds += pay
			emp.last_paycheck = day
			var retired: bool = emp.age + floori((day - emp.hired) / 240.0) >= emp.retirement_age
			if emp.has("switch_day") or (not retired and day <= emp.get("leave_day", INF)):
				continue
			c.staff.erase(emp)
			c.salaries -= emp.salary
			events.append({"kind": "retired" if retired else "resigned", "employee": emp})
			if emp.ceo:
				var generator := Recruitment.new()
				generator.restore(c.names)
				_ceo(c, cfg, day, rng, generator)
				c.names = generator.snapshot()
	else:
		c.first_payment_done = true
	if job_seekers.is_empty() or c.staff.size() >= cfg.maximumEmployees or day < c.next_hire or c.funds <= 40 * c.salaries:
		return events
	var lowest := ""
	var score := INF
	var minimum := 0.0
	var maximum := 0.0
	for key: String in WEIGHTS:
		var total := 0.0
		var low := INF
		var high := 0.0
		for emp: Dictionary in c.staff:
			var skill := float(emp.skills[key])
			total += skill
			low = minf(low, skill)
			high = maxf(high, skill)
		if total / WEIGHTS[key] < score:
			score = total / WEIGHTS[key]
			lowest = key
			minimum = low - cfg.maximumEmployeeSkillRange
			maximum = high
	var chosen: Dictionary = {}
	var weight := 0.0
	for candidate: Dictionary in job_seekers:
		if candidate.get("offered", false) or Recruitment.MAIN_SKILL.get(candidate.role) != lowest:
			continue
		var level := float(candidate.skills[lowest])
		if level >= minimum and level / candidate.salary * (level / maximum) > weight:
			weight = level / candidate.salary * (level / maximum)
			chosen = candidate
	if not chosen.is_empty():
		job_seekers.erase(chosen)
		_hire(c, cfg, chosen, day, rng)
		c.next_hire = day + 30.0
		events.append({"kind": "hired", "employee": chosen})
	return events


static func offer(c: Dictionary, employee_id: String, day: float, rng: RandomNumberGenerator) -> bool:
	for emp: Dictionary in c.staff:
		if emp.id != employee_id or emp.ceo or emp.has("reply_day") or emp.has("switch_day") or day < emp.get("player_cooldown", 0.0):
			continue
		emp.reply_day = day + rng.randi_range(1, 14)
		c.last_player_attempt = day
		return true
	return false


static func on_day(c: Dictionary, cfg: Dictionary, day: float, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var rules: Dictionary = cfg.employeeStealing
	for emp: Dictionary in c.staff:
		if day <= emp.get("reply_day", INF):
			continue
		emp.erase("reply_day")
		# getTimeWorkedInStudio returns elapsed days despite the name of the coefficient.
		var chance := minf(30.0 + 2.0 * absf(day - emp.hired), 90.0) * float(c.get("player_steal_multiplier", 1.0))
		var accepted := rng.randi_range(1, 100) <= chance
		if accepted:
			emp.erase("leave_day")
			emp.switch_day = day + cfg.switchToPlayerTime
			emp.rival_cooldown = day + 60.0
			c.player_stolen = int(c.get("player_stolen", 0)) + 1
		else:
			emp.player_cooldown = day + 60.0
			c.player_failed = int(c.get("player_failed", 0)) + 1
		if accepted or rng.randi_range(1, 100) <= 100.0 - chance:
			var anger: float = rules.angerOnPlayerStealSuccess if accepted else rules.angerOnPlayerStealFail
			var intimidation: float = rules.intimidationOnPlayerStealSuccess if accepted else rules.intimidationOnPlayerStealFail
			var relationship: float = cfg.stealEmployeeRelationshipChange if accepted else cfg.failStealEmployeeRelationshipChange
			c.stealing_anger += 1.0
			Slander.provoke(c, cfg, anger, intimidation, relationship, day, rng)
			c.disabled_stealing = false
		events.append({"kind": "offer_accepted" if accepted else "offer_declined", "employee": emp.duplicate(true)})
	for emp: Dictionary in c.staff.duplicate():
		if day > emp.get("switch_day", INF):
			emp.erase("switch_day")
			c.staff.erase(emp)
			c.salaries -= emp.salary
			events.append({"kind": "employee_arrived", "employee": emp})
	return events


static func on_week(c: Dictionary, cfg: Dictionary, day: float, rng: RandomNumberGenerator, player_reputation: float, player_staff: Array, last_attempt: float) -> Dictionary:
	var rules: Dictionary = cfg.employeeStealing
	var previous := maxf(last_attempt, c.get("last_steal", -1.0))
	if c.has("negotiation") or c.get("disabled_stealing", false) or (previous >= 0 and day < previous + rules.cooldown):
		return {}
	if player_reputation < cfg.get("threatToPlayerOnReputation", INF):
		return {}
	if rng.randi_range(1, 100) > rules.chance + c.anger * rules.chancePerAnger + c.intimidation * rules.chancePerIntimidation:
		return {}
	var best: Dictionary = {}
	var highest := 0
	for emp: Dictionary in player_staff:
		if emp.player or emp.get("steal_dialogue", false) or day < emp.get("rival_cooldown", 0.0):
			continue
		var worker := Employee.new()
		worker.restore(emp)
		var delta: int = worker.new_salary() - emp.salary
		if delta < rules.minimumOfferedCash:
			continue
		var skill: int = emp.skills.get(Recruitment.MAIN_SKILL.get(emp.role, ""), emp.skills.values().max())
		if skill <= highest:
			continue
		var segment: float = rules.roundingSegment
		var cash := minf(rules.minimumOfferedCash + emp.salary * rules.extraCashPerCurrentSalary + floorf((delta - rules.minimumOfferedCash) / segment) / segment, rules.maximumOfferedCash)
		var years := floori(absf(day - emp.get("hired", day)) / 240.0)
		# getConsiderLeavingChance uses the fixed maximum, not the cash offer.
		var chance := maxi(-15, -3 * years) + 5 * int(emp.get("denied_vacations", 0)) + 10 * int(emp.denied_raises) + 0.125 * 75
		if rng.randi_range(1, 100) <= chance:
			highest = skill
			best = {"kind": "steal_attempt", "employee": emp, "offer": cash}
	if not best.is_empty():
		c.last_steal = day
		var person: Dictionary = best.employee
		var target := Employee.new()
		target.restore(person)
		var matched := target.finalize_salary(target.unfinalized_salary + best.offer)
		c.negotiation = {
			"stage": "leaving", "employee_id": person.id, "full_name": person.full_name,
			"salary": person.salary, "matched_salary": matched, "offer": best.offer,
			"extra": target.finalize_salary(target.unfinalized_salary + 2.0 * best.offer) - matched
		}
	return best


static func negotiate(c: Dictionary, cfg: Dictionary, choice: String, staff: RefCounted, day: float, rng: RandomNumberGenerator, bankrupt: bool) -> String:
	var talk: Dictionary = c.get("negotiation", {})
	if talk.is_empty():
		return ""
	if not staff.employees.has(talk.employee_id):
		c.erase("negotiation")
		return ""
	if choice == "ask" and talk.stage == "leaving":
		c.hostile = true
		talk.stage = "offer"
		return talk.stage
	var worker: Employee = staff.employees[talk.employee_id]
	var emp := worker.snapshot()
	var rules: Dictionary = cfg.employeeStealing
	if choice == "leave":
		if not staff.fire(worker.id):
			return ""
		emp.base_salary += talk.offer
		emp.salary = talk.matched_salary
		emp.player_cooldown = day + 60.0
		emp.team = 0
		emp.desk = -1
		_hire(c, cfg, emp, day, rng)
		c.stolen = int(c.get("stolen", 0)) + 1
		c.anger = minf(200.0, c.anger + rules.angerOnStealSuccess)
		c.intimidation = minf(200.0, c.intimidation + rules.intimidationOnStealSuccess)
		c.erase("negotiation")
		return "left"
	if not ((choice == "match" and talk.stage == "offer") or (choice == "bonus" and talk.stage == "declined")):
		return ""
	var extra: int = talk.extra if choice == "bonus" else 0
	var chance := 30.0 + 2.0 * absf(day - emp.hired) + 0.05 * extra
	chance -= 10 * int(emp.get("denied_vacations", 0)) + 5 * int(emp.denied_raises)
	for boss: Employee in staff.employees.values():
		if boss.player:
			chance += 2.0 * float(boss.attributes.charisma)
			if "silver_tongue" in boss.traits:
				chance += 10.0
			break
	if minf(90.0, chance) / (2.0 if bankrupt else 1.0) <= rng.randi_range(1, 100):
		talk.stage = "declined" if choice == "match" else "final"
		return talk.stage
	worker.base_salary += talk.offer + extra
	worker.salary = worker.finalize_salary(worker.unfinalized_salary)
	worker.rival_cooldown = day + 60.0
	c.failed_steals = int(c.get("failed_steals", 0)) + 1
	c.anger = minf(200.0, c.anger + rules.angerOnStealFail)
	c.intimidation = minf(200.0, c.intimidation + rules.intimidationOnStealFail)
	c.erase("negotiation")
	return "stayed"
