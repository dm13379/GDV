extends RefCounted

const Interview = preload("res://sim/market/ads/press/interview.gd")
const REVIEWERS := {
	"legit_reviews": {"name": "Legit Reviews", "accept": 5, "extra": 5, "reveal": 15, "per_point": 3750.0, "base": 50, "cap": 90, "threshold": 5000, "per_percent": 100.0},
	"reviewer_2": {"name": "GamesBomb", "accept": 80, "extra": 20, "reveal": 5, "per_point": 3750.0, "base": 10, "cap": 60, "threshold": 15000, "per_percent": 150.0},
	"reviewer_3": {"name": "IGM", "accept": 40, "extra": 50, "reveal": 10, "per_point": 3750.0, "base": 30, "cap": 70, "threshold": 10000, "per_percent": 200.0},
	"reviewer_4": {"name": "Gaming Nexus", "accept": 10, "extra": 40, "reveal": 0, "per_point": 6000.0, "base": 10, "cap": 80, "threshold": 15000, "per_percent": 150.0},
}

const INQUIRIES := {
	"legit_reviews": "他们以公正出名，听说也收过一两次钱。就算你开高价，他们也很可能拒绝，甚至会公开这件事，砸了你的招牌。",
	"reviewer_2": "他们有庞大的读者群，对新人和小工作室没什么兴趣。不过他们需要合作经费，很乐意拿游戏评分做笔双方都满意的交易。",
	"reviewer_3": "IGM 的人气仅次于 GamesBomb，评测通常很公正，偶尔也和开发商做交易。小钱很难打动他们，多出点钱就有机会。",
	"reviewer_4": "他们的读者不多，但评分很稳定。只要钱给够，合作机会大概是五五开。即使拒绝，他们也绝不会宣扬出去。",
}

var interview := Interview.new()
var revealed_count: int = 0
var last_bribe: float = 0.0
var known_chances: Dictionary = {}
var _offers: Dictionary = {}
var _influence: Dictionary = {}
var _pending: Dictionary = {}
var _losses: Dictionary = {}
var _invitations: Dictionary = {}
var _available_at: Dictionary = {}
var _automatic: Dictionary = {}
var _next_interview: float = 0.0


func reviewers() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in REVIEWERS:
		result.append({"id": id, "name": REVIEWERS[id].name, "known": known_chances.has(id), "inquiry": INQUIRIES[id]})
	return result


func bribe(project: Dictionary, reviewer: String, amount: int, _funds: int, rng: RandomNumberGenerator) -> Dictionary:
	if not REVIEWERS.has(reviewer) or project.get("release_date", -1.0) >= 0.0:
		return {}
	var id: int = project.id
	if amount < 1000 or amount > 15000 or amount % 100 != 0 or _offers.get(id, {}).has(reviewer):
		return {}
	var media: Dictionary = REVIEWERS[reviewer]
	var chance: float = media.accept + (amount - 1000) / 14000.0 * media.extra
	var accepted: bool = rng.randf_range(1.0, 100.0) <= chance
	if accepted:
		known_chances[reviewer] = true
		_influence[reviewer] = _influence.get(reviewer, 0) + amount
	elif rng.randi_range(1, 100) < media.reveal:
		if not _pending.has(id):
			_pending[id] = []
		_pending[id].append(reviewer)
	var cost: int = amount if accepted else 0
	if not _offers.has(id):
		_offers[id] = {}
	_offers[id][reviewer] = cost
	return {"project_id": id, "reviewer": reviewer, "accepted": accepted, "cost": cost}


func rating_boost(project_id: int, reviewer: String) -> float:
	return _offers.get(project_id, {}).get(reviewer, 0) / REVIEWERS[reviewer].per_point


func invite(project: Dictionary, reviewer: String, day: float, rng: RandomNumberGenerator) -> bool:
	if not REVIEWERS.has(reviewer) or project.get("release_date", -1.0) >= 0.0:
		return false
	if _invitations.has(reviewer) or day < _available_at.get(reviewer, 0.0):
		return false
	_invitations[reviewer] = {"project_id": project.id, "reply": day + rng.randi_range(1, 3)}
	return true


func _interest(media: Dictionary, reputation: float) -> float:
	return media.base + (reputation - media.threshold) / media.per_percent


func advance_day(day: float, projects: Dictionary, _owners: int, reputation: float, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for reviewer: String in REVIEWERS:
		var influence: int = _influence.get(reviewer, 0)
		_influence[reviewer] = maxi(0, influence - 400)
		if not _invitations.has(reviewer):
			continue
		var invitation: Dictionary = _invitations[reviewer]
		var id: int = invitation.project_id
		if not projects.has(id):
			_invitations.erase(reviewer)
			continue
		var media: Dictionary = REVIEWERS[reviewer]
		if invitation.has("reply") and day >= invitation.reply:
			var chance: float = minf(media.cap, maxf(media.base, _interest(media, reputation)) + influence * 0.001)
			var accepted: bool = rng.randi_range(1, 100) <= chance
			_available_at[reviewer] = day + 20
			if accepted:
				invitation.erase("reply")
				invitation.visit = day + rng.randi_range(1, 5)
			else:
				_invitations.erase(reviewer)
			events.append({"type": "interview_reply", "reviewer": reviewer, "project_id": id, "accepted": accepted, "visit": invitation.get("visit"), "reputation_gain": 0.0})
		elif invitation.has("visit") and day >= invitation.visit:
			events.append(interview.begin(projects[id], reviewer, rng, day, projects))
			_invitations.erase(reviewer)
	return events


func advance_week(day: float, projects: Dictionary, year: int, month: int, reputation: float, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for id: int in projects:
		var project: Dictionary = projects[id]
		if project.get("release_date", -1.0) < 0.0:
			if project.get("announced", false) and day >= _next_interview:
				var reviewer: String = REVIEWERS.keys()[rng.randi_range(0, REVIEWERS.size() - 1)]
				var history: Dictionary = _automatic.get(id, {})
				var cap: float = 30.0 + maxf(0.0, history.get("last", 0.0) - day + 12.0)
				var chance: float = minf(_interest(REVIEWERS[reviewer], reputation), cap) * 0.5
				if history.get(reviewer, 0) < 2 and day >= history.get(reviewer + "_until", 0.0) and rng.randi_range(1, 100) <= chance:
					history[reviewer] = history.get(reviewer, 0) + 1
					history[reviewer + "_until"] = day + 50
					history.last = day
					_automatic[id] = history
					_next_interview = day + 3
					events.append(interview.begin(project, reviewer, rng, day, projects))
			continue
		if not _pending.has(id) or project.get("review_count", 4 if project.rating > 0 else 0) < REVIEWERS.size():
			continue
		var revealers: Array = _pending[id]
		_pending.erase(id)
		var opinion: int = 0
		for reviewer: String in revealers:
			if not known_chances.has(reviewer):
				opinion -= 20
				known_chances[reviewer] = true
		revealed_count += revealers.size()
		last_bribe = day
		var delta: float = project.score - project.rating
		var loss: float = 500.0
		if delta >= 1.0:
			loss = (loss + pow(project.popularity, 1.4)) * (1.0 + delta * 0.2)
		if year > 2003 or (year == 2003 and month >= 2):
			loss *= 3.0
		_losses[id] = roundi(loss * pow(revealed_count, 1.5))
		events.append({"type": "bribe_revealed", "project_id": id, "reviewers": revealers, "reputation_gain": -_losses[id], "opinion_gain": opinion})
	return events


func damage_control(project_id: int, player: Dictionary, managers: Array, rng: RandomNumberGenerator) -> Dictionary:
	if not _losses.has(project_id):
		return {}
	var best: float = -1000.0
	for employee: Dictionary in [player] + managers:
		var efficiency: float = employee.charisma * 0.03
		if not is_same(employee, player):
			efficiency += minf(employee.get("involvement", {}).get(project_id, 0) * 0.01, 0.15)
		if employee.get("traits", []).has("silver_tongue"):
			efficiency += 1.2
		var random_factor: float = roundf(rng.randf_range(0.5, 1.5) * 10.0) / 10.0
		best = maxf(best, maxf(0.0, 300.0 * efficiency * random_factor) - (revealed_count - 1) * 150)
	var gain: float = minf(_losses[project_id] * 0.9, best)
	_losses.erase(project_id)
	return {"type": "damage_control", "project_id": project_id, "reputation_gain": gain}


func snapshot() -> Dictionary:
	return {
		"interview": interview.snapshot(), "revealed_count": revealed_count, "last_bribe": last_bribe,
		"known_chances": known_chances, "offers": _offers, "influence": _influence,
		"pending": _pending, "losses": _losses, "invitations": _invitations,
		"available_at": _available_at, "automatic": _automatic, "next_interview": _next_interview,
	}.duplicate(true)


func restore(data: Dictionary) -> void:
	interview.restore(data.interview)
	revealed_count = data.revealed_count
	last_bribe = data.last_bribe
	known_chances = data.known_chances.duplicate(true)
	_offers = data.offers.duplicate(true)
	_influence = data.influence.duplicate(true)
	_pending = data.pending.duplicate(true)
	_losses = data.losses.duplicate(true)
	_invitations = data.invitations.duplicate(true)
	_available_at = data.available_at.duplicate(true)
	_automatic = data.automatic.duplicate(true)
	_next_interview = data.next_interview
