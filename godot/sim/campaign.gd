extends RefCounted

const Modes := preload("res://sim/campaign/modes.gd")
const Objectives := preload("res://sim/campaign/objectives.gd")
const Events := preload("res://sim/campaign/events.gd")
const Dialogue := preload("res://sim/campaign/dialogue.gd")
const Staff := preload("res://sim/staff.gd")

signal popup_requested(title: String, body: String)
signal dialogue_changed(page: Dictionary)
signal effect_requested(data: Dictionary)
signal campaign_finished(mode: String)
signal page_answered(item: Dictionary, index: int)

var rng: RandomNumberGenerator
var staff: Staff
var config: Dictionary = {}
var page: Dictionary = {}
var objectives := Objectives.new()
var events := Events.new()
var dialogue := Dialogue.new()
var _pending: Array[Dictionary] = []
var _incident: Dictionary = {}
var _context: Dictionary = {}
var _last_day: float
var _completed: Array[String] = []


static func modes() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for mode: Dictionary in Modes.DATA.values():
		result.append({"id": mode.id, "title": mode.display, "description": mode.description})
	return result


func _init() -> void:
	objectives.dialogue_requested.connect(_queue_dialogue)
	objectives.effect_requested.connect(_effect)
	objectives.completed.connect(_completed_objective)
	dialogue.effect.connect(_dialogue_effect)


func start(mode: String, random: RandomNumberGenerator, options: Dictionary = {}) -> Dictionary:
	rng = random
	var definition: Dictionary = Modes.DATA[mode]
	var data: Dictionary = definition.duplicate(true)
	var year := 1988
	var month := 1
	var time := 0.0
	var funds: int
	var engines: int = data.get("startingGeneratedEngines", 0)
	if mode == "freeplay":
		var chosen: String = options.get("map", "story_mode")
		var maps: Array = data.mapConfigs.filter(func(item: Dictionary) -> bool: return item.file == chosen)
		year = options.get("year", 1988)
		var multiplier: float = options.get("fund_multiplier", 1.0)
		if maps.is_empty() or year not in data.startingYears or multiplier not in data.startFundMultipliers:
			push_error("Invalid freeplay map, year or starting funds")
			return {}
		data.erase("rivalBuildings")
		data.merge(maps[0], true)
		data.map = chosen
		funds = roundi(data.startMoney * multiplier)
		time = (year - 1988) * 240
		engines += mini(data.maxEngines, floori((year - 1988) * data.extraEnginesPerYear))
		if not options.get("starting_employees", true):
			data.erase("startingEmployees")
	else:
		funds = data.startMoney
		if data.startTime is Dictionary:
			year = data.startTime.year
			month = data.startTime.month
			time = (year - 1988) * 240 + (month - 1) * 20
		else:
			time = data.startTime
			month = maxi(1, ceili(time / 20.0))
	var employees: Array[Dictionary] = []
	for template: Dictionary in data.get("startingEmployees", []):
		for repeat: int in template.get("repeatFor", 1):
			var employee := template.duplicate(true)
			employee.erase("repeatFor")
			if employee.level is Array:
				employee.level = rng.randi_range(employee.level[0], employee.level[1])
			if employee.has("hireTime"):
				for key: String in ["year", "month"]:
					var bounds: Array = employee.hireTime[key]
					employee.hireTime[key] = rng.randi_range(bounds[0], bounds[1])
			employees.append(employee)
	var rivals: Array[String] = []
	rivals.assign(data.rivals)
	config = {
		"id": mode, "funds": funds, "map": data.map, "year": year, "month": month,
		"time": time, "employees": employees, "genres": data.startingGenres, "themes": data.startingThemes,
		"rivals": rivals, "rival_buildings": data.get("rivalBuildings", {}),
		"advertising": data.get("allowPlatformAdvertisement", true), "trends": data.get("allowTrends", true),
		"objects": data.get("objects", []), "learning_multiplier": float(data.playerCharacterLearnSpeedMultiplier),
		"player_age": data.get("playerCharacterStartAge", 20), "skill_level": data.get("startingSkillLevel", 0),
		"reputation": data.get("startingReputation", 0), "retire": options.get("retire", true),
		"engine_count": engines, "engine_name": data.startingEngineName if data.get("startingEngineName", false) else "",
		"unlock_tech": data.get("unlockTechAtStartTime", false),
		"users": data.get("startingUserCount", 200000) + (year - 1988) ** 2 * data.get("usersPerYear", 125000),
		"restrictions": data.get("restrictActions", []), "hud": data.get("startingHUDVisibility", 0)
	}
	page.clear()
	_pending.clear()
	_incident.clear()
	_completed.clear()
	_context = {"config": config, "funds": funds, "year": year, "month": month}
	_last_day = time
	events.start(year, month)
	objectives.start(mode, time)
	return config


func _effect(data: Dictionary) -> void:
	for action: String in data.get("lockActions", []):
		if action not in config.restrictions:
			config.restrictions.append(action)
	for action: String in data.get("unlockActions", []):
		config.restrictions.erase(action)
	if data.has("jobAcceptChance"):
		config.job_accept_chance = data.jobAcceptChance
	if data.has("enableBuildingPurchases") or data.has("disableBuildingPurchases"):
		config.building_purchases = data.get("enableBuildingPurchases", false)
	if data.has("hud"):
		config.hud = data.hud
	if data.has("employee"):
		_context.employee = staff.recruitment.generate(rng, data.employee.role, _context.year - 1988, _context.year, _context.month, 8, data.employee.level)
		_context.employee_name = _context.employee.full_name
		_context.question_id = data.refuse
	effect_requested.emit(data)


func _dialogue_effect(action: String, details: Dictionary) -> void:
	if action == "job_seeker":
		details.employee.days_left = details.days
	if action == "introduced":
		_context.introduced = true
	effect_requested.emit(details.merged({"action": action}, true))


func _completed_objective(id: String) -> void:
	_completed.append(id)
	var definition: Dictionary = Modes.DATA[config.id]
	if _completed.size() == definition.objectiveList.size() and definition.has("campaignFinishedText"):
		campaign_finished.emit(config.id)
		popup_requested.emit(definition.display, definition.campaignFinishedText.replace("SCENARIO", definition.get("name", definition.display)))


func dispatch(event: String, day: float, context: Dictionary = {}) -> void:
	_last_day = day
	if event == "gameProject.EVENTS.NEW_REVIEW" and context.has("rating"):
		_context.get_or_add("first_rating", context.rating)
	for key: String in context:
		if context[key] is not Object and context[key] is not Array and context[key] is not Dictionary:
			_context[key] = context[key]
	var payload := context.duplicate()
	payload.day = day
	if event in ["day", "week", "month", "year"]:
		payload.time = day
		for notice: Dictionary in events.advance(event, _context.year, _context.month, payload, rng):
			if notice.has("options"):
				_pending.append(notice)
				_next()
			elif notice.has("title") and notice.has("text"):
				popup_requested.emit(notice.title, notice.text)
		event = "timeline.EVENTS.NEW_" + event.to_upper()
	objectives.handle(event, payload)


func _queue_dialogue(id: String) -> void:
	_pending.append({"dialogue_id": id})
	_next()


func enqueue_pages(pages: Array[Dictionary]) -> void:
	for item: Dictionary in pages:
		_pending.append({"external": item, "title": item.title, "text": item.text, "options": item.answers})
	_next()


func _next() -> void:
	if not page.is_empty() or _pending.is_empty():
		return
	var item: Dictionary = _pending.pop_front()
	if item.has("dialogue_id"):
		page = dialogue.begin(item.dialogue_id, _context)
	else:
		_incident = item
		page = item
	dialogue_changed.emit(page)


func choose(index: int) -> void:
	if page.is_empty() or index < 0 or index >= page.options.size():
		return
	if not _incident.is_empty():
		var result: Dictionary = {}
		if _incident.has("external"):
			page_answered.emit(_incident.external, index)
		else:
			result = events.choose(_incident, index, {"staff": staff, "rng": rng})
		if result.has("options"):
			_incident = result
			page = result
			dialogue_changed.emit(page)
			return
		if result.has("title") and result.has("text"):
			popup_requested.emit(result.title, result.text)
		_incident = {}
		page = {}
	else:
		page = dialogue.choose(index, _context)
		if page.is_empty() and not dialogue.finished_id.is_empty():
			dispatch("dialogue_finished", _last_day, {"id": dialogue.finished_id})
			dispatch("dialogueHandler.EVENTS.CLOSED", _last_day)
			if page.is_empty() and _pending.is_empty():
				dispatch("frameController.EVENTS.CLEARED_FRAMES", _last_day)
			if not page.is_empty():
				return
	if page.is_empty() and not _pending.is_empty():
		_next()
	else:
		dialogue_changed.emit(page)


func snapshot() -> Dictionary:
	return {
		"config": config, "page": page, "pending": _pending, "incident": _incident,
		"context": _context, "day": _last_day, "completed": _completed,
		"objectives": objectives.snapshot(), "events": events.snapshot(), "dialogue": dialogue.snapshot()
	}.duplicate(true)


func restore(data: Dictionary) -> void:
	config = data.config.duplicate(true)
	page = data.page.duplicate(true)
	_pending.assign(data.pending.duplicate(true))
	_incident = data.incident.duplicate(true)
	_context = data.context.duplicate(true)
	_context.config = config
	_last_day = data.day
	_completed.assign(data.completed)
	objectives.restore(data.objectives)
	events.restore(data.events)
	dialogue.restore(data.dialogue)
