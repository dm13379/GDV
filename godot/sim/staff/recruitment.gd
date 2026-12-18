extends RefCounted

const Names = preload("res://sim/staff/recruitment/names.gd")
const ROLES := ["software_engineer", "sound_engineer", "artist", "designer", "manager", "writer", "jackofalltrades"]
const MAIN_SKILL := {
	"software_engineer": "software", "sound_engineer": "sound", "artist": "graphics",
	"designer": "concept", "manager": "management", "writer": "writing"
}
const FEMALE_ROLE_CHANCE := [10, 20, 40, 25, 40, 40, 10]
const AGE_RANGES := [[100, 18, 26], [80, 27, 34], [50, 35, 42], [20, 43, 50]]
const DEPENDENCIES := {
	"software": {"intelligence": [8, 9], "vision": [-1, 0]},
	"sound": {"vision": [8, 9], "intelligence": [-1, 0]},
	"graphics": {"vision": [8, 9], "intelligence": [-1, 0]},
	"concept": {"vision": [8, 9], "intelligence": [-1, 0]},
	"management": {"charisma": [3, 5], "vision": [3, 5], "intelligence": [-1, 0]},
	"writing": {"vision": [5, 6], "intelligence": [3, 4]},
	"teamwork": {"charisma": [6, 8]},
	"testing": {"intelligence": [1, 2], "vision": [3, 5]}
}
const INTERESTS := [
	"lifting", "firearms", "martialarts", "milsim", "parkour", "hunting", "pacifism",
	"photography", "public_speaking", "medieval_fighting", "machine_learning",
	"abstract_art", "primitive_technology", "auto_racing"
]
const NEGATIVE := {"procrastinator": 50, "unmotivated": 40, "lazy": 30, "slacker": 20}
var _names: Dictionary = {}
var listings: Dictionary = {}
var pending: Dictionary = {}


static func modifier(role: String, skill: String) -> float:
	if skill == "testing" and role in ["sound_engineer", "artist"]:
		return 0.5
	if skill not in MAIN_SKILL.values() or role == "ceo":
		return 1.0
	if role == "jackofalltrades":
		return 0.75
	if skill == MAIN_SKILL[role]:
		return 1.6 if role == "writer" else 1.5
	if role == "software_engineer" and skill in ["sound", "graphics"]:
		return 0.5
	if role == "sound_engineer" and skill in ["software", "graphics"]:
		return 0.5
	if (role == "artist" and skill == "concept") or (role == "designer" and skill == "writing"):
		return 0.5
	return 0.25


func player_config(rng: RandomNumberGenerator) -> Dictionary:
	var skills := {"development": 20}
	for skill: String in DEPENDENCIES:
		skills[skill] = 20
	return {
		"full_name": "Player character", "role": "ceo", "level": 1, "age": 20,
		"player": true, "female": rng.randi_range(1, 100) <= 50, "skills": skills,
		"attributes": {"intelligence": 0, "vision": 0, "charisma": 0, "speed": 0},
		"attribute_points": 16, "drive": float(rng.randi_range(60, 80)), "base_salary": 0.0
	}


func generate(rng: RandomNumberGenerator, role: String = "", passed_years: int = 0,
		year: int = 1988, month: int = 1, expert_chance: int = 8, forced_level: int = 0) -> Dictionary:
	var level := forced_level
	var age: int
	if forced_level > 0:
		age = rng.randi_range(18, 50)
	else:
		var expert := rng.randi_range(1, 100) <= expert_chance
		var roll := rng.randi_range(1, 250)
		for group: Array in AGE_RANGES:
			roll -= int(group[0])
			if roll <= 0:
				age = rng.randi_range(group[1], group[2])
				break
		var low := (4 if expert else 1) + floori((age - 18) * 0.1)
		var high := (8 if expert else 1) + floori(passed_years * 0.25) + roundi((age - 18) * 0.2)
		level = mini(10, rng.randi_range(low, high))
	var female := rng.randi_range(1, 100) <= 20
	if role.is_empty() and female:
		for i: int in ROLES.size():
			if rng.randi_range(1, 100) <= FEMALE_ROLE_CHANCE[i]:
				role = ROLES[i]
				break
	if role.is_empty():
		role = ROLES[rng.randi_range(0, ROLES.size() - 1)]
	var region: String = ["slavic", "germanic", "finnish"][rng.randi_range(0, 2)]
	var prefix := region + ("_female_" if female else "_male_")
	var full_name := _draw_name(rng, prefix + "First") + " " + _draw_name(rng, prefix + "Last")
	var attributes := _attributes(rng, role, level)
	var skills := _skills(rng, role, level, attributes)
	var traits := _traits(rng, role)
	var multiplier := 1.1 if "workaholic" in traits else 1.0
	return {
		"full_name": full_name, "nationality": region, "role": role, "age": age,
		"female": female, "retirement_age": rng.randi_range(55, 65), "level": level,
		"player": false, "skills": skills, "drive": float(rng.randi_range(60, 80)),
		"attributes": attributes, "traits": traits, "interests": _interests(rng, role, year, month),
		"salary_multiplier": multiplier,
		"base_salary": (150 + level * 250 + rng.randi_range(1, 10) * 25) * multiplier,
		# generateJobSeeker discards the expert duration before addJobSeeker.
		"days_left": rng.randi_range(7, 28)
	}


func _draw_name(rng: RandomNumberGenerator, key: String) -> String:
	if not _names.has(key) or _names[key].is_empty():
		_names[key] = Names.LISTS[key].duplicate()
	var available: Array = _names[key]
	return available.pop_at(rng.randi_range(0, available.size() - 1))


func _attributes(rng: RandomNumberGenerator, role: String, level: int) -> Dictionary:
	var values := {"intelligence": 0, "vision": 0, "charisma": 0, "speed": 0}
	match role:
		"software_engineer": values.intelligence = 6
		"manager", "ceo": values.charisma = 6
		"jackofalltrades":
			values.intelligence = 3
			values.vision = 3
		_: values.vision = 6
	var remaining := 15 + level - 6
	var choices := values.keys()
	while remaining > 0:
		var key: String = choices[rng.randi_range(0, choices.size() - 1)]
		var points := rng.randi_range(0, mini(remaining, 10 - int(values[key])))
		values[key] += points
		remaining -= points
		if values[key] == 10:
			choices.erase(key)
	return values


func _skills(rng: RandomNumberGenerator, role: String, level: int, attributes: Dictionary) -> Dictionary:
	var cap := 80 if role == "jackofalltrades" else 100
	var deviation := rng.randi_range(rng.randi_range(0, 10), rng.randi_range(10, 30))
	var result := {"development": mini(cap, level * 8 + roundi(deviation * level * 0.1))}
	var highest := modifier(role, MAIN_SKILL.get(role, "development"))
	for skill: String in DEPENDENCIES:
		var scale := modifier(role, skill)
		if scale < highest:
			scale *= 0.5
		scale *= (0.2 + 0.08 * level) * (2 if role == "jackofalltrades" else 1)
		var total := 0.0
		for attribute: String in DEPENDENCIES[skill]:
			var limits: Array = DEPENDENCIES[skill][attribute]
			for i: int in maxi(1, attributes[attribute]):
				total += rng.randf_range(limits[0], limits[1]) * scale
		result[skill] = clampi(roundi(total), 0, cap)
	return result


func _traits(rng: RandomNumberGenerator, role: String) -> Array[String]:
	var options := ["workaholic", "hyper", "perfectionist", "game_designer", "silver_tongue",
		"bug_magnet", "autonomous", "asocial", "extraverted", "bookworm"]
	if role in ["software_engineer", "jackofalltrades"]:
		options.append("engine_designer")
	options.append_array(NEGATIVE.keys())
	var result: Array[String] = []
	var count := rng.randi_range(0, 2)
	while result.size() < count and not options.is_empty():
		var choice: String = options.pop_at(rng.randi_range(0, options.size() - 1))
		if rng.randi_range(1, 100) > NEGATIVE.get(choice, 100):
			continue
		result.append(choice)
		if choice in NEGATIVE or choice in ["workaholic", "hyper"]:
			for negative: String in NEGATIVE:
				options.erase(negative)
			if choice in NEGATIVE:
				options.erase("workaholic")
				options.erase("hyper")
		if choice == "hyper":
			options.erase("perfectionist")
			options.erase("bug_magnet")
		if choice in ["perfectionist", "bug_magnet"]:
			options.erase("hyper")
		if choice in ["asocial", "extraverted"]:
			options.erase("asocial")
			options.erase("extraverted")
	return result


func _interests(rng: RandomNumberGenerator, role: String, year: int, month: int) -> Array[String]:
	var options: Array[String] = []
	for key: String in INTERESTS:
		if key == "machine_learning" and (role != "software_engineer" or year * 100 + month < 199402):
			continue
		if rng.randi_range(1, 100) <= (10 if key == "pacifism" else 50):
			options.append(key)
	var result: Array[String] = []
	for i: int in rng.randi_range(0, mini(2, options.size())):
		var choice: String = options.pop_at(rng.randi_range(0, options.size() - 1))
		if choice == "pacifism" and ("milsim" in result or "firearms" in result):
			continue
		if choice in ["milsim", "firearms"] and "pacifism" in result:
			continue
		result.append(choice)
	return result


func accept_chance(role: String, skills: Dictionary, reputation: float, funds: float) -> float:
	var rank: int = skills[MAIN_SKILL[role]] if role in MAIN_SKILL else skills.values().max()
	return maxf(65.0, 95.0 + reputation * 0.002 - rank + funds * 0.00002)


func chance(level: int, budget: int, interests: Array = []) -> float:
	var normalized := budget - 100
	var base := lerpf(2.0, 50.0, normalized / 49900.0)
	var shortfall := maxi(0, level * 5000 - normalized)
	return maxf(2.0, base - shortfall / 1000.0 - interests.size() * 10)


func start_listing(role: String, level: int, budget: int, interests: Array = []) -> bool:
	if role not in ROLES or listings.has(role) or level < 1 or level > 10:
		return false
	if budget < 100 or budget > 50000 or interests.size() > 2:
		return false
	for interest: String in interests:
		if interest not in INTERESTS or interests.count(interest) > 1:
			return false
	if "pacifism" in interests and ("milsim" in interests or "firearms" in interests):
		return false
	listings[role] = {
		"level": level, "budget": budget, "interests": interests.duplicate(),
		"days_left": 20, "total_offers": 0, "candidates": {},
		# addEmployeeSearch computes this once, before the first offer.
		"success_chance": chance(level, budget, interests)
	}
	return true


func cancel_listing(role: String) -> bool:
	return listings.erase(role)


func advance_listings(rng: RandomNumberGenerator, year: int, month: int, create: Callable) -> Array[String]:
	var expired: Array[String] = []
	for role: String in listings.keys():
		var listing: Dictionary = listings[role]
		listing.days_left -= 1
		if listing.days_left == 0:
			pending.merge(listing.candidates)
			listings.erase(role)
			expired.append(role)
		# The original rolls even after moving the last day's pool to pending.
		if rng.randi_range(1, 100) <= listing.success_chance:
			var config := generate(rng, role, 0, year, month, 8, listing.level)
			if not listing.interests.is_empty():
				config.interests = listing.interests.duplicate()
			var candidate: Dictionary = create.call(config).snapshot()
			listing.total_offers += 1
			listing.candidates[candidate.id] = candidate
	return expired


func remove_candidate(id: int) -> Dictionary:
	var pool := pending
	for listing: Dictionary in listings.values():
		if listing.candidates.has(id):
			pool = listing.candidates
			break
	var candidate: Dictionary = pool.get(id, {})
	pool.erase(id)
	return candidate


func snapshot() -> Dictionary:
	return {"names": _names, "listings": listings, "pending": pending}.duplicate(true)


func restore(data: Dictionary) -> void:
	var state := data.duplicate(true)
	_names = state.names
	listings = state.listings
	pending = state.pending
