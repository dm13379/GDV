extends RefCounted

signal level_gained

const Recruitment = preload("res://sim/staff/recruitment.gd")
const Appearance = preload("res://assets/portrait/appearance_data.gd")
const BOOSTS := {
	"development": {"vision": 0.25, "intelligence": 0.25},
	"software": {"intelligence": 0.5},
	"sound": {"vision": 0.5},
	"graphics": {"vision": 0.5},
	"concept": {"vision": 0.5},
	"management": {"vision": 0.25, "charisma": 0.25},
	"writing": {"vision": 0.4, "intelligence": 0.25},
	"teamwork": {"charisma": 0.2},
	"testing": {"vision": 0.2, "intelligence": 0.2}
}
const WITHOUT_MASTERY := {"development": 1.0, "teamwork": 0.2, "testing": 0.2}
const INTEREST_KNOWLEDGE := {
	"firearms": {"firearms": Vector2(2, 3)},
	"martialarts": {"fighting": Vector2(1, 3)},
	"milsim": {"firearms": Vector2(1, 1), "military_jargon": Vector2(1, 2)},
	"parkour": {"parkour": Vector2(1, 3)},
	"hunting": {"stealth": Vector2(1, 3), "firearms": Vector2(1, 1), "survival": Vector2(0, 1)},
	"photography": {"photography": Vector2(1, 3)},
	"public_speaking": {"public_speaking": Vector2(1, 3)},
	"medieval_fighting": {"medieval_fighting": Vector2(1, 3)},
	"machine_learning": {"machine_learning": Vector2(1, 3)},
	"abstract_art": {"stylizing": Vector2(1, 3)},
	"primitive_technology": {"survival": Vector2(1, 3), "primitive_technology": Vector2(1, 2)},
	"auto_racing": {"vehicles": Vector2(1, 3)}
}
const SPEED := {
	"hyper": 1.15, "perfectionist": 0.85, "bug_magnet": 0.9,
	"procrastinator": 0.95, "unmotivated": 0.9, "lazy": 0.85, "slacker": 0.8
}
const ISSUE_CHANCE := {"hyper": 1.1, "perfectionist": 0.55, "bug_magnet": 0.8}

var id: int
var full_name: String
var nationality: String
var hired: float
var rival_cooldown: float
var unfinalized_salary: float
var role: String
var salary: int
var base_salary: float
var salary_multiplier: float
var salary_offset: float
var difficulty_salary: float
var funds: int
var age: int
var appearance: Dictionary
var retirement_age: int
var traits: Array[String] = []
var female: bool
var drive: float
var denied_raises: int
var player: bool
var level: int
var team: int
var desk: int = -1
var skills: Dictionary
var attributes: Dictionary
var experience: float
var skill_experience: Dictionary
var attribute_points: int
var interests: Array
var knowledge: Dictionary
var grumpiness: float
var days_without_vacation: float
var learning_speed: float
var learning_modifier: float

func setup(person_id: int, config: Dictionary) -> void:
	id = person_id
	full_name = config.full_name
	nationality = config.get("nationality", "")
	hired = config.get("hired", 0.0)
	rival_cooldown = config.get("rival_cooldown", 0.0)
	role = config.role
	player = config.get("player", false)
	level = config.get("level", 1)
	team = config.get("team", 0)
	desk = config.get("desk", -1)
	funds = config.get("funds", 0)
	age = config.get("age", 0)
	appearance = config.get("appearance", {}).duplicate(true)
	retirement_age = config.get("retirement_age", 65)
	traits.assign(config.get("traits", []))
	female = config.get("female", false)
	if appearance.is_empty():
		var portrait_rng := RandomNumberGenerator.new()
		portrait_rng.seed = id
		appearance = Appearance.generate(female, portrait_rng)
	drive = config.get("drive", 100.0)
	denied_raises = config.get("denied_raises", 0)
	skills = config.get("skills", {}).duplicate()
	attributes = config.get("attributes", {}).duplicate()
	skill_experience = config.get("skill_experience", {}).duplicate()
	for skill: String in BOOSTS:
		skills.get_or_add(skill, 0)
		skill_experience.get_or_add(skill, 0.0)
	for key: String in ["vision", "intelligence", "charisma", "speed"]:
		attributes.get_or_add(key, 0)
	experience = config.get("experience", 0.0)
	attribute_points = config.get("attribute_points", 0)
	learning_speed = config.get("learning_speed", 3.0 if player else 1.0)
	learning_modifier = config.get("learning_modifier", 1.0)
	interests = config.get("interests", []).duplicate(true)
	knowledge = config.get("knowledge", {}).duplicate(true)
	grumpiness = config.get("grumpiness", 0.0)
	days_without_vacation = config.get("days_without_vacation", 0.0)
	base_salary = config.get("base_salary", 0.0)
	salary_multiplier = config.get("salary_multiplier", 1.0)
	salary_offset = config.get("salary_offset", 0.0)
	difficulty_salary = config.get("difficulty_salary", 1.0)
	unfinalized_salary = config.unfinalized_salary if config.has("unfinalized_salary") else calculate_salary()
	salary = config.salary if config.has("salary") else finalize_salary(unfinalized_salary)

func snapshot() -> Dictionary:
	return {
		"id": id, "full_name": full_name, "role": role, "player": player,
		"nationality": nationality, "hired": hired, "rival_cooldown": rival_cooldown,
		"unfinalized_salary": unfinalized_salary,
		"level": level, "team": team, "desk": desk, "age": age, "female": female,
		"appearance": appearance.duplicate(true),
		"traits": traits.duplicate(), "retirement_age": retirement_age,
		"funds": funds, "drive": drive, "denied_raises": denied_raises,
		"skills": skills.duplicate(), "attributes": attributes.duplicate(),
		"skill_experience": skill_experience.duplicate(), "experience": experience,
		"attribute_points": attribute_points, "learning_speed": learning_speed,
		"learning_modifier": learning_modifier,
		"interests": interests.duplicate(true), "knowledge": knowledge.duplicate(true),
		"grumpiness": grumpiness, "days_without_vacation": days_without_vacation,
		"salary": salary, "base_salary": base_salary, "salary_multiplier": salary_multiplier,
		"salary_offset": salary_offset, "difficulty_salary": difficulty_salary
	}

func restore(data: Dictionary) -> void:
	setup(data.id, data)

func new_salary() -> int:
	return finalize_salary(calculate_salary())

func calculate_salary() -> float:
	if player or role == "ceo":
		return 0.0
	# The original sort ranks development first for jackofalltrades (migration/staff).
	var main: String = "development" if role == "jackofalltrades" else Recruitment.MAIN_SKILL[role]
	var skill_factor := minf(25600.0, pow(maxi(1, skills[main] - 7), 2))
	return (75 * level + skill_factor + 15 * int(skills.development)) * salary_multiplier * 0.8

func finalize_salary(variable: float) -> int:
	if player or role == "ceo":
		return 0
	return roundi((variable + base_salary + salary_offset) / 5.0 * difficulty_salary) * 5

func add_drive(amount: float) -> void:
	drive = clampf(drive + amount, 0.0, maxf(0.0, 100.0 - denied_raises * 10))

func drive_modifier() -> float:
	return 1.0 + (drive - 50.0) / 50.0 * (0.4 if drive < 50.0 else 0.3)

func skill_boost(skill: String) -> float:
	var bonus := minf(1.0, skills[skill] / 100.0) * float(WITHOUT_MASTERY.get(skill, 2.25))
	for key: String in BOOSTS[skill]:
		bonus += attributes[key] / 10.0 * BOOSTS[skill][key]
	return 1.0 + bonus

func trait_speed(project_type: String = "") -> float:
	var multiplier := 1.0
	for key: String in traits:
		multiplier *= SPEED.get(key, 1.0)
	if project_type == "engine" and "engine_designer" in traits:
		return multiplier * 1.1
	if project_type == "game" and "game_designer" in traits:
		return multiplier * 1.05
	return multiplier

func issue_generation() -> float:
	var multiplier := 1.0
	for key: String in traits:
		multiplier *= ISSUE_CHANCE.get(key, 1.0)
	return multiplier

func issue_discovery() -> float:
	var bonus := 0.01 * float(skills.testing) + 0.1 * float(attributes.intelligence + attributes.vision)
	return (1.0 + bonus) * (1.2 if "bug_magnet" in traits else 1.0)

func room_efficiency(room_size: int) -> float:
	var base := 1.1 if "asocial" in traits else 1.0
	var limit := 5 if "asocial" in traits else (40 if "extraverted" in traits else 20)
	return maxf(0.85, base - maxi(0, room_size - 1 - limit) * 0.01)

func efficiency(skill: String, project_type: String = "", room_size: int = 1) -> float:
	var speed := 1.0 + float(attributes.speed) / 10.0 * 0.5
	var personal := speed * skill_boost("development") * skill_boost(skill) * drive_modifier()
	return personal * trait_speed(project_type) * room_efficiency(room_size)

func increase_attribute(key: String) -> bool:
	if attribute_points <= 0 or not attributes.has(key) or attributes[key] >= 10:
		return false
	attribute_points -= 1
	attributes[key] += 1
	return true

func max_skill_level(_skill: String) -> int:
	return 80 if role == "jackofalltrades" else 100

func gain_interest_knowledge(rng: RandomNumberGenerator, initial: bool = false) -> void:
	for interest: String in interests:
		var subjects: Dictionary = INTEREST_KNOWLEDGE.get(interest, {})
		for subject: String in subjects:
			var bounds: Vector2 = subjects[subject]
			var total: float = knowledge.get(subject, 0.0)
			for iteration: int in (level if initial else 1):
				if initial:
					total += rng.randi_range(5, 40)
				total += snappedf(rng.randf_range(bounds.x, bounds.y), 0.1)
			knowledge[subject] = minf(1000.0, total)

func spend_points(rng: RandomNumberGenerator) -> void:
	var order := BOOSTS.keys()
	order.sort_custom(func(a: String, b: String) -> bool:
		return Recruitment.modifier(role, a) > Recruitment.modifier(role, b))
	while attribute_points > 0:
		var choices: Array[String] = []
		for skill: String in order:
			var best := 0.0
			for key: String in BOOSTS[skill]:
				var boost: float = BOOSTS[skill][key]
				if attributes[key] == 10 or boost < best:
					continue
				if boost > best:
					best = boost
					choices.clear()
				choices.append(key)
			if not choices.is_empty():
				break
		var target := "speed" if choices.is_empty() else choices[rng.randi_range(0, choices.size() - 1)]
		if not increase_attribute(target):
			break

func increase_skill(skill: String, amount: float, team_size: int = 1, task_id: String = "") -> void:
	# developer:increaseSkill scales both experience pools before role advancement scales skill XP again.
	amount *= learning_modifier * learning_speed
	progress_skill(skill, amount, team_size, task_id)
	if level == 10:
		return
	experience += amount / 5.0
	while level < 10:
		var required := ceilf((-200.0 + pow(300.0 * (level + 1), 1.4)) / 50.0) * 50.0
		if experience <= required:
			break
		experience -= required
		level += 1
		attribute_points += 1
		level_gained.emit()
	if level == 10:
		experience = 0.0

static func required_experience(skill_level: int) -> float:
	return ceilf((50.0 + pow(10.0 * mini(100, skill_level), 1.4)) / 10.0) * 10.0

func progress_skill(skill: String, amount: float, team_size: int = 1, task_id: String = "") -> void:
	if WITHOUT_MASTERY.has(skill) and skills[skill] >= max_skill_level(skill):
		return
	if team_size > 1 and skill not in ["development", "teamwork"] and task_id not in ["practice_skill", "research_task"]:
		var coworkers := team_size - 1
		var rate := minf(1.0, 0.5 + 0.1 * coworkers) + maxf(0.0, (coworkers - 5) * 0.02)
		progress_skill("teamwork", amount * 0.6 * minf(rate, 1.2))
	var remaining := amount * (Recruitment.modifier(role, skill) * learning_speed)
	while remaining > 0.0:
		var needed := required_experience(skills[skill]) - float(skill_experience[skill])
		# skills:progressSkill upgrades only after exceeding the threshold.
		if remaining <= needed:
			skill_experience[skill] += remaining
			break
		remaining -= needed
		skill_experience[skill] = 0.0
		skills[skill] += 1
		if player and skills[skill] >= 65:
			learning_speed = 1.0
