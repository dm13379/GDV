extends RefCounted

const Market = preload("res://sim/market.gd")
const Staff = preload("res://sim/staff.gd")


static func handle(event: Dictionary, session: RefCounted) -> void:
	if event.type != "interview_question" or not session.preferences.auto_manager:
		return
	var market: Market = session.market
	var staff: Staff = session.staff
	var press := market.ads.press
	var reviewer: String = event.reviewer
	var id: int = event.project_id
	if not press.interview.current(id, reviewer).get("can_assign", false):
		return
	var project: Dictionary = market.drafts[id] if market.drafts.has(id) else market.products[id].game
	var manager := {}
	# 原版 createInterviewOfferPopup 的 score 保持为零，最后一位正分经理接手。
	for person in staff.employees.values():
		if person.role == "manager" and staff.available(person.id):
			var candidate: Dictionary = person.snapshot()
			if press.interview.manager_score(project, reviewer, candidate) > 0:
				manager = candidate
	if manager.is_empty():
		return
	var result := press.interview.assign_manager(project, reviewer, manager,
		market.reputation, session.clock.time, session.rng, press.revealed_count,
		press.last_bribe, session.preferences.always_hype)
	market.reputation += result.reputation_gain
	session.dispatch("interview.EVENTS.FINISHED", result)
