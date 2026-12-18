extends RefCounted

const Catalog = preload("res://sim/campaign/objectives/catalog.gd")

signal dialogue_requested(id: String)
signal effect_requested(data: Dictionary)
signal failed(id: String)
signal completed(id: String)
signal guidance_changed

var active: Dictionary = {}
var _mode: String
var _index: int
var _day: float
var _facts: Dictionary = {}

func start(mode: String, day: float = 0.0) -> void:
	_mode = mode
	_day = day
	_index = 0
	_facts.clear()
	_begin()

func _begin() -> void:
	var ids: Array = Catalog.MODES.get(_mode, [])
	active = {}
	if _index >= ids.size():
		return
	var id: String = ids[_index]
	var definition: Dictionary = Catalog.DEFINITIONS[id]
	active = {"id": id, "start": _day, "name": definition.get("name", id), "tracks": []}
	for steps: Array in definition.tracks:
		var state := {"index": 0, "count": 0, "roles": {}}
		active.tracks.append(state)
		_enter(steps, state)
	guidance_changed.emit()

func _leave(step: Dictionary) -> void:
	if step.get("disableFailStateOnFinish", false):
		active.unlimited = true
	var overrides: Dictionary = step.get("overrides", {})
	var reset: Dictionary = {}
	if typeof(overrides.get("stopTime")) == TYPE_BOOL and overrides.stopTime:
		reset.resetTime = true
	if overrides.has("jobAcceptChance"):
		reset.jobAcceptChance = null
	if overrides.has("expansionRoomTypes"):
		reset.expansionRoomTypes = []
	if not reset.is_empty():
		effect_requested.emit(reset)

func _enter(steps: Array, state: Dictionary) -> void:
	while state.index < steps.size():
		state.count = 0
		state.roles = {}
		var step: Dictionary = steps[state.index]
		if step.has("overrides"):
			effect_requested.emit(step.overrides)
		if step.has("startDialogue"):
			dialogue_requested.emit(step.startDialogue)
		if step.id == "give_popularity_to_first_project":
			effect_requested.emit({"popularity": step.popularity})
		elif not _advance(step, state, "", {}):
			break
		_leave(step)
		state.index += 1

func handle(event: String, data: Dictionary = {}) -> void:
	if active.is_empty() or active.has("failed"):
		return
	_day = data.get("day", _day)
	for key: String in ["employee_count", "reputation", "workplaces", "objects", "rooms"]:
		if data.has(key) and data.get("player", true):
			_facts[key] = data[key]
	if event.begins_with("projectsMenu.EVENTS."):
		_facts.open = event != "projectsMenu.EVENTS.CLOSED"
		_facts.tab = event
	var definition: Dictionary = Catalog.DEFINITIONS[active.id]
	if event == "timeline.EVENTS.NEW_WEEK" and definition.has("failState") and not active.has("unlimited") and _day >= active.start + definition.failState.timeLimit:
		active.failed = true
		guidance_changed.emit()
		failed.emit(active.id)
		if definition.failState.has("dialogueOnFail"):
			dialogue_requested.emit(definition.failState.dialogueOnFail)
		return
	for i: int in definition.tracks.size():
		var state: Dictionary = active.tracks[i]
		var steps: Array = definition.tracks[i]
		if state.index < steps.size() and _advance(steps[state.index], state, event, data):
			_leave(steps[state.index])
			state.index += 1
			_enter(steps, state)
			guidance_changed.emit()
	for number: int in definition.required:
		if active.tracks[number - 1].index < definition.tracks[number - 1].size():
			return
	var id: String = active.id
	if definition.has("hud"):
		effect_requested.emit({"hud": definition.hud})
	_index += 1
	active = {}
	guidance_changed.emit()
	completed.emit(id)
	_begin()

func _advance(step: Dictionary, state: Dictionary, event: String, data: Dictionary) -> bool:
	var player: bool = data.get("player", true)
	match step.id:
		"wait_for_event":
			return event == step.event
		"optional_task":
			return _facts.get("open", false) and (step.event == "projectsMenu.EVENTS.OPENED" or _facts.tab == step.event)
		"wait_for_specific_events":
			if not step.events.has(event):
				return false
			match step.get("condition", ""):
				"speed":
					return data.speed > 0
				"player":
					return player
				"mmo":
					return player and data.mmo
				"advertise":
					if not player:
						return false
					if event == "gameProject.EVENTS.REACHED_RELEASE_STATE":
						dialogue_requested.emit("on_my_own_dialogue_2_1_a")
					elif not data.get("released", false):
						dialogue_requested.emit("on_my_own_dialogue_2_1_b")
					else:
						return false
			return true
		"finish_dialogue":
			return event in ["dialogue_finished", "dialogueHandler.EVENTS.FINISHED"] and (not step.has("dialogueID") or data.id == step.dialogueID or data.id == step.get("startDialogue"))
		"wait_for_time":
			if event == "timeline.EVENTS.NEW_DAY":
				state.count += 1
			return state.count > step.time
		"reach_reputation":
			state.count = floori(_facts.get("reputation", 0))
			return (event == "timeline.EVENTS.NEW_DAY" or (player and event == "studio.EVENTS.REPUTATION_CHANGED")) and state.count >= step.requiredReputation
		"have_employees":
			state.count = _facts.get("employee_count", 0)
			return state.count >= step.employeeCount
		"have_room_types":
			for room: String in step.roomTypes:
				if _facts.get("rooms", {}).get(room.get_slice(".", 2), 0) < step.roomTypes[room]:
					return false
			return true
		"have_objects":
			state.count = _facts.get("objects", {}).get(step.objectClass, 0)
			return state.count >= step.amount
		"have_workplaces":
			state.count = _facts.get("workplaces", 0)
			return state.count >= step.amount
		"get_funds", "get_platform_funds":
			var platform: bool = step.id == "get_platform_funds"
			var trigger := "playerPlatform.EVENTS.FUNDS_CHANGED" if platform else "studio.EVENTS.FUNDS_CHANGED"
			if event == trigger and data.change > 0 and (platform or not data.get("quiet", false)):
				state.count += data.change
			return state.count >= step.amount
		"expand_office":
			if event == "studio.expansion.EVENTS.EXPANDED_OFFICE":
				state.count += 1
			return state.count >= step.expansions
		"steal_employees":
			if event == "rivalGameCompany.EVENTS.PLAYER_SUCCEED_STEAL":
				state.count += 1
			return state.count >= step.get("amount", 1)
		"hire_employees_task", "send_job_offer_task":
			var hiring: bool = step.id == "hire_employees_task"
			var trigger := "studio.EVENTS.EMPLOYEE_HIRED" if hiring else "employeeCirculation.EVENTS.JOB_OFFER_SENT"
			if event != trigger or (hiring and not player):
				return false
			state.roles[data.role] = state.roles.get(data.role, 0) + 1
			for requirement: Array in step.requiredRoles:
				if state.roles.get(requirement[0], 0) < requirement[1]:
					return false
			return true
		"finish_game":
			return player and event == "gameProject.ON_FINISHED_FIRE_EVENT"
		"game_off_market":
			return player and event == "gameProject.EVENTS.GAME_OFF_MARKET"
		"wait_for_bad_game":
			return player and event == "gameProject.EVENTS.NEW_REVIEW" and data.rating <= 5
		"reach_platform_dev_stage":
			return event == "playerPlatform.EVENTS.DEV_STAGE_SET" and data.stage >= step.stage
		"rival_stops_existing":
			return event in ["rivalGameCompany.EVENTS.RIVAL_DEFUNCT_POPUP_CLOSED", "rivalGameCompany.EVENTS.RIVAL_BUYOUT_POPUP_CLOSED"] and data.id == step.rivalID
		"receive_coworker":
			if player and event == "studio.EVENTS.REPUTATION_CHANGED" and _facts.reputation >= step.reputation:
				state.count = 1
				effect_requested.emit({"employee": step.employeeConfig, "refuse": step.refuseQuestionID})
				dialogue_requested.emit(step.dialogueID)
			return state.count == 1 and event == "dialogueHandler.EVENTS.CLOSED"
	push_error("Unknown objective task %s" % step.id)
	return false

func progress() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not active.is_empty():
		var definition: Dictionary = Catalog.DEFINITIONS[active.id]
		for i: int in definition.tracks.size():
			var state: Dictionary = active.tracks[i]
			if state.index < definition.tracks[i].size():
				var step: Dictionary = definition.tracks[i][state.index]
				var item := step.duplicate(true)
				item.count = state.count
				item.roles = state.roles.duplicate()
				item.required = definition.required.has(i + 1)
				if definition.has("failState") and not active.has("unlimited"):
					item.remaining = active.start + definition.failState.timeLimit - _day
				result.append(item)
	return result

func snapshot() -> Dictionary:
	return {"mode": _mode, "index": _index, "day": _day, "facts": _facts.duplicate(true), "active": active.duplicate(true)}

func restore(data: Dictionary) -> void:
	_mode = data.mode
	_index = data.index
	_day = data.day
	_facts = data.facts.duplicate(true)
	active = data.active.duplicate(true)
	guidance_changed.emit()
