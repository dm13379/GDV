extends RefCounted

signal effect(action: String, details: Dictionary)

const Catalog := preload("res://sim/campaign/dialogue/catalog.gd")

var finished_id := ""
var _current := ""
var _conversation := ""
var _portrait := ""
var _speaker := ""
var _choices: Array[String] = []
var _attempts := 0
var _reviewers: Array[Dictionary] = []


func begin(id: String, context: Dictionary) -> Dictionary:
	finished_id = ""
	_attempts = 0
	_reviewers.assign(context.get("reviewers", []))
	_current = id if Catalog.QUESTIONS.has(id) else Catalog.STARTS.get(id, "")
	if _current.is_empty():
		push_error("Unknown campaign dialogue %s" % id)
		return {}
	_conversation = Catalog.QUESTIONS[_current].get("uniqueDialogueID", id)
	_portrait = ""
	_speaker = context.get("speaker", "The Investor")
	return _present(context)


func choose(index: int, context: Dictionary) -> Dictionary:
	if index < 0 or index >= _choices.size():
		push_error("Invalid dialogue choice %d for %s" % [index, _current])
		return {}
	var answer := _choices[index]
	var question: Dictionary = Catalog.QUESTIONS[_current]
	var next: String = Catalog.ANSWERS[answer].get("question", question.get("nextQuestion", ""))
	var reply := ""
	match answer:
		"call_ceo_initial_answer":
			effect.emit("introduced", context)
			reply = _format(Catalog.ANSWERS[answer].INITIAL_CEO_CALL_NOT_KNOWN_YET, context)
		"player_legal_action_1_generic":
			effect.emit("sue", {})
		"ask_ceo_about_reviewers":
			if context.get("hostile", false):
				_attempts += 1
				next = "ask_ceo_about_reviewers_no_help"
			else:
				next = "ask_ceo_about_reviewers_continue"
		"return_from_no_ceo_help", "ask_ceo_about_reviewers_return":
			if _attempts > 2:
				effect.emit("annoyed", {})
				next = ""
			else:
				reply = _format(Catalog.ANSWERS[answer].returnText, context)
		"inquire_about_reviewer":
			var reviewer: Dictionary = _reviewers[index]
			effect.emit("asked_about_bribe", {"id": reviewer.id, "known": reviewer.known})
			if reviewer.known:
				reply = reviewer.inquiry
				_reviewers.remove_at(index)
			else:
				reply = _format(Catalog.ANSWERS[answer].REVIEWER_CHANCES_UNKNOWN_RIVAL, context)
		"ravioli_and_pepperoni_coworker_accept":
			effect.emit("hire", context)
		"ravioli_and_pepperoni_coworker_refuse":
			effect.emit("job_seeker", context.merged({"days": 60}))
			next = context.get("question_id", "")
		"ravioli_and_pepperoni_coworker_more_info":
			effect.emit("employee_info", context)
			next = _current
		"call_ceo_rnp_initial_answer":
			effect.emit("introduced", context)
		"rival_company_threat_rnp_response_2":
			effect.emit("insult_and_hang_up", context)
		"rival_company_threat_respose_hang_up":
			effect.emit("hang_up", context)
	if _current == "on_my_own_dialogue_1_3" and answer == "generic_continue":
		next = "on_my_own_dialogue_1_4"
	_choices.clear()
	if next.is_empty():
		finished_id = _conversation
		if question.has("game_over"):
			effect.emit("game_over", {"text": _format(question.game_over, context)})
		_current = ""
		return {}
	_current = next
	var page := _present(context)
	if not reply.is_empty():
		page.text = reply
	return page


func _present(context: Dictionary) -> Dictionary:
	var question: Dictionary = Catalog.QUESTIONS[_current]
	_portrait = question.get("image", _portrait)
	if _portrait == "roman_glebenkov":
		_speaker = "Roman Glebenkov"
	var count: int = context.get("employee_count", 1)
	var field := "text"
	var sound := ""
	if question.has("sound"):
		var path := "res://sounds/developer_commentary/%s.ogg" % question.sound
		if ResourceLoader.exists(path):
			sound = path
	_choices.assign(question.get("answers", []))
	match _current:
		"on_my_own_dialogue_1_3":
			if count == 1:
				_choices.assign(question.answersNoEmployees)
		"climbing_the_ladder_1_2", "climbing_the_ladder_1_3":
			field = "textFinished" if count >= 15 else "textValid"
		"the_journey_dialogue_5_1":
			var rating: float = context["first_rating"]
			var tier := "LOW" if rating < 5 else ("MEDIUM" if rating < 7 else "HIGH")
			field = "THE_JOURNEY_DIALOGUE_5_%s_RATING" % tier
		"back_in_the_game_timelimit":
			field = "textEmployees"
			if context.get("reputation", 0) < 60000:
				field = "textBoth" if count < 60 else "textReputation"
		"dev_commentary_intro_2", "dev_commentary_outro_2":
			field = "textNoDLC" if sound.is_empty() else "textDLC"
		"ravioli_and_pepperoni_2_1":
			field = "boughtOutText" if context.get("bought_out", false) else "regularText"
		"ask_ceo_about_reviewers_no_help":
			field = "ASK_CEO_ABOUT_REVIEWERS_NO_HELP_1"
			if _attempts > 1:
				field = "ASK_CEO_ABOUT_REVIEWERS_NO_HELP_%d" % mini(_attempts, 3)
			elif context.get("slander_anger", 0) > 0:
				field = "ASK_CEO_ABOUT_REVIEWERS_NO_HELP_SLANDER"
			elif context.get("stealing_anger", 0) > 0:
				field = "ASK_CEO_ABOUT_REVIEWERS_NO_HELP_STEALING"
		"ask_ceo_about_reviewers_continue":
			for reviewer in _reviewers:
				_choices.append("inquire_about_reviewer")
			_choices.append("ask_ceo_about_reviewers_return")
		"call_ceo_main", "call_ceo_rnp_main":
			var relation: float = context.get("relationship", 0)
			field = "IN_CALL_WITH_RIVAL_NEUTRAL"
			if relation > 0:
				field = "IN_CALL_WITH_RIVAL_VERY_POSITIVE" if relation >= 50 else "IN_CALL_WITH_RIVAL_POSITIVE"
			elif relation < 0:
				field = "IN_CALL_WITH_RIVAL_HARD_FOE" if relation <= -50 else "IN_CALL_WITH_RIVAL_FOE"
			_choices.append("ask_ceo_about_reviewers")
			if context.get("knows_slander", false):
				_choices.append("player_legal_action_1_generic")
			_choices.append("finish_ceo_call")
	var options: Array[String] = []
	for choice in _choices:
		var data: Dictionary = Catalog.ANSWERS[choice]
		var key := "text"
		if choice == "inquire_about_reviewer":
			options.append(_reviewers[options.size()].name)
			continue
		if choice in ["call_ceo_rnp_initial_answer", "call_ceo_initial_answer"]:
			key = "INITIAL_CEO_CALL_INTRODUCE_PLAYER"
		elif choice == "finish_ceo_call":
			key = "FINISH_CEO_CONVERSATION_%d" % context.get("hang_up_variant", 1)
		options.append(_format(data[key], context))
	return {"title": _speaker, "text": _format(question[field], context),
			"options": options, "image": _portrait, "sound": sound}


func _format(entry: Array, context: Dictionary) -> String:
	var result := tr(entry[0])
	if result == entry[0]:
		result = entry[1]
	var company: String = context.get("rival_name", "Bombastic Games")
	if entry[0] == "INITIAL_CEO_CALL_INTRODUCE_PLAYER":
		company = context.studio_name
	var console := _current.begins_with("console_domination")
	var replacements := {
		"DEBT": "50,000,000", "TIME": "30 years" if console else "20 years",
		"MONEY": "200000000" if _current == "console_domination_finish_1" else "200,000,000",
		"REP": "60", "EMPLOYEES": "60", "YEARS": "4800",
		"COMPANY": company, "STUDIO": context.get("studio_name", ""),
		"NAME": context.get("employee_name", "")
	}
	for token: String in replacements:
		result = result.replace(token, replacements[token])
	return result


func snapshot() -> Dictionary:
	return {"current": _current, "conversation": _conversation, "portrait": _portrait,
		"speaker": _speaker, "choices": _choices.duplicate(), "finished_id": finished_id,
		"attempts": _attempts, "reviewers": _reviewers.duplicate(true)}


func restore(data: Dictionary) -> void:
	_current = data.current
	_conversation = data.conversation
	_portrait = data.portrait
	_speaker = data.speaker
	_choices.assign(data.choices)
	finished_id = data.finished_id
	_attempts = data.attempts
	_reviewers.assign(data.reviewers)
