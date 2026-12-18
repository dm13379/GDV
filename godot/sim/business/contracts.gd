extends RefCounted

# contract_work/contractors.lua. Vector2 pairs are lower and upper bounds.
const PUBLISHERS := {
	"publisher1": {
		"name": "UHQ", "rep": Vector2(50000, INF), "employees": 35, "time": 1.0,
		"skill": 100, "extra": Vector2(3, 5), "price": 14.99, "rating": Vector2(7, 8.5),
		"share": Vector2(0.05, 0.1), "cover": 1.5, "repay": 0.75,
		"person": 1000, "point": 1000, "year": 0.1, "scale": 8000,
		"instant": 30000, "cash_year": 0.1, "cash_scale": 0.3,
		"weekly": 750, "per_scale": 300, "per_rating": 20,
		"publish_rep": Vector2(60000,100000), "publish_scale": Vector2(6,16),
		"minimum": 6.0, "royalty": Vector2(0.07,0.15), "ad": 0.2,
		"gain": Vector2(25,500), "cost": Vector2(250,5000)
	},
	"publisher2": {
		"name": "Shabbysoft", "rep": Vector2(20000,60000), "employees": 15, "time": 0.8,
		"skill": 100, "extra": Vector2(2, 3), "price": 9.99, "rating": Vector2(6,9),
		"share": Vector2(0.04,0.13), "cover": 2.0, "repay": 0.5,
		"person": 1500, "point": 2000, "year": 0.1, "scale": 4000,
		"instant": 25000, "cash_year": 0.05, "cash_scale": 0.25,
		"weekly": 500, "per_scale": 250, "per_rating": 15,
		"publish_rep": Vector2(6500,30000), "publish_scale": Vector2(4,14),
		"minimum": 7.0, "royalty": Vector2(0.1,0.2), "ad": 0.25,
		"gain": Vector2(15,250), "cost": Vector2(150,2500)
	},
	"publisher3": {
		"name": "Game Advance", "rep": Vector2(1500,40000), "employees": 5, "time": 1.1,
		"skill": 120, "extra": Vector2(0,1.5), "price": 4.99, "rating": Vector2(6,9),
		"share": Vector2(0.1,0.17), "cover": 1.25, "repay": 0.75,
		"person": 500, "point": 700, "year": 0.025, "scale": 2000,
		"instant": 8000, "cash_year": 0.0, "cash_scale": 0.1,
		"weekly": 200, "per_scale": 100, "per_rating": 10,
		"publish_rep": Vector2(2000,15000), "publish_scale": Vector2(2,10),
		"minimum": 6.5, "royalty": Vector2(0.2,0.3), "ad": 0.3,
		"gain": Vector2(5,100), "cost": Vector2(50,1000)
	}
}

var offer: Dictionary = {}
var projects: Dictionary = {}
var history: Dictionary = {}
var publishing: Dictionary = {}
var cooldowns: Dictionary = {}
var refuse_all := false
var _today := 0.0
var _events: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()

func snapshot() -> Dictionary:
	return {"offer": offer, "projects": projects, "history": history, "publishing": publishing,
		"cooldowns": cooldowns, "refuse_all": refuse_all, "day": _today,
		"events": _events, "random": _rng.state}.duplicate(true)

func restore(data: Dictionary) -> void:
	offer = data.offer.duplicate(true)
	projects = data.projects.duplicate(true)
	history = data.history.duplicate(true)
	publishing = data.publishing.duplicate(true)
	cooldowns = data.cooldowns.duplicate()
	refuse_all = data.refuse_all
	_today = data.day
	_events.assign(data.events.duplicate(true))
	_rng.state = data.random

func _event(kind: String, id: String, money := 0.0, reputation := 0.0, popularity := 0.0) -> void:
	_events.append({"kind": kind, "project_id": id, "money": money,
		"reputation": reputation, "popularity": popularity})

func drain_events() -> Array[Dictionary]:
	var result := _events
	_events = []
	return result

func _months(studio: Dictionary, p: Dictionary, scale: float, remaining := 1.0) -> float:
	var months := ceilf(4 + scale * 3 + studio.years * 2 - studio.employees * 0.15)
	return maxf(4, months * p.time * remaining)

func month(studio: Dictionary, rng: RandomNumberGenerator) -> void:
	_today = studio.day
	if not refuse_all and offer.is_empty() and studio.has_engine and cooldowns.size() < PUBLISHERS.size():
		if rng.randi_range(1,100) <= 66:
			_make_offer(studio, rng)
	for id: String in projects:
		var job: Dictionary = projects[id]
		if job.state == "working" and not job.published:
			job.funding += job.monthly
			job.paid += job.monthly
			_event("funding", id, job.monthly)

func _make_offer(studio: Dictionary, rng: RandomNumberGenerator) -> void:
	var candidates: Array[String] = []
	for key: String in PUBLISHERS:
		var company: Dictionary = PUBLISHERS[key]
		if cooldowns.has(key) or studio.employees < company.employees:
			continue
		if studio.reputation >= company.rep.x and studio.reputation < company.rep.y:
			candidates.append(key)
	if candidates.is_empty():
		return
	var scores: Dictionary = {}
	var counts: Dictionary = {}
	var total := 0.0
	var count := 0
	var largest := 0.0
	for game: Dictionary in studio.games:
		if game.release_day >= _today - 1200:
			total += game.rating
			count += 1
			largest = maxf(largest, game.scale)
			scores[game.genre] = scores.get(game.genre,0.0) + game.rating
			counts[game.genre] = counts.get(game.genre,0) + 1
	var preferred: Array[String] = []
	var best := ""
	var weight := -INF
	for genre: String in scores:
		var rating: float = scores[genre] / counts[genre]
		if rating >= 8:
			preferred.append(genre)
			if studio.trends.has(genre):
				var value: float = rating * 5 + studio.trends[genre] * 2
				if value > weight:
					weight = value
					best = genre
	if preferred.is_empty():
		return
	var publisher := candidates[rng.randi_range(0,candidates.size()-1)]
	var p: Dictionary = PUBLISHERS[publisher]
	var scale := snappedf(clampf(largest + rng.randf_range(p.extra.x,p.extra.y),1,20),0.1)
	var maximum := 0.0
	for cap: float in studio.platform_scales:
		maximum = maxf(maximum,cap)
	for cap: float in studio.platform_scales:
		if cap > maximum * 0.5:
			scale = minf(scale,cap)
	scale = snappedf(minf(scale,float(studio.skill) / p.skill),0.1)
	var price := maxi(1,ceili(12 * scale / studio.max_scale)) * 5 - 0.01
	if price < p.price:
		return
	var weeks := rng.randi_range(2,3) * 4
	if studio.busy:
		weeks += rng.randi_range(1,2) * 4
	var target := rng.randi_range(int(p.rating.x),9)
	# The original adds the delay in weeks directly to the absolute day.
	var deadline := ceilf(_today + _months(studio,p,scale) * 20) + weeks
	var instant: float = p.instant * target * (1 + scale * p.cash_scale) * maxf(1,(deadline-_today)/240 * p.cash_year)
	var monthly: float = (studio.employees * p.person + scale * p.scale + target * p.point) * (1 + studio.years * p.year)
	var ratio := clampf(inverse_lerp(p.rating.x,p.rating.y,total / count),0,1)
	if best.is_empty():
		best = preferred[rng.randi_range(0,preferred.size()-1)]
	_rng.seed = rng.randi()
	offer = {"publisher": publisher, "name": p.name, "genre": best, "scale": scale,
		"price": price, "target": target, "deadline": deadline, "weeks": weeks,
		"instant": ceili(instant / 10000) * 10000, "monthly": ceili(monthly / 1000) * 1000,
		"share": snappedf(lerpf(p.share.x,p.share.y,ratio),0.01), "state": "offered"}
	_event("offer","")

func respond(accept: bool) -> bool:
	if offer.get("state") != "offered":
		return false
	if accept:
		offer.state = "accepted"
	else:
		cooldowns[offer.publisher] = 120
		offer.clear()
	return true

func week() -> void:
	if offer.get("state") == "accepted":
		offer.weeks -= 1
		if offer.weeks == 0:
			offer.state = "ready"
			_event("ready","")
	for id: String in projects:
		var job: Dictionary = projects[id]
		if job.state != "working":
			continue
		if job.published:
			job.funding += job.cost
			_event("advertising",id,0,0,job.gain)
		else:
			var p: Dictionary = PUBLISHERS[job.publisher]
			_event("advertising",id,0,0,p.weekly + p.per_scale * job.scale + p.per_rating * job.target)

func begin(project_id: String) -> bool:
	if offer.get("state") != "ready" or projects.has(project_id):
		return false
	offer.state = "working"
	offer.project_id = project_id
	_start(project_id,offer.duplicate(),false)
	_event("advance",project_id,offer.instant)
	return true

func _start(id: String, job: Dictionary, published: bool) -> void:
	job.merge({"state": "working", "start": _today, "published": published, "late": 0,
		"funding": 0.0, "paid": job.instant, "milestone": 0.0, "done": false,
		"sales": 0.0, "copies": 0, "payout": 0.0})
	job.state = "working"
	projects[id] = job
	_milestone(job)

func _milestone(job: Dictionary) -> void:
	if job.milestone >= 1:
		job.done = true
		return
	job.milestone = minf(1,snappedf(job.milestone + _rng.randf_range(0.15,0.3),0.1))
	job.due = lerpf(job.start,job.deadline,job.milestone)

func day(studio: Dictionary) -> void:
	_today = studio.day
	for key: String in cooldowns.keys():
		cooldowns[key] -= 1
		if cooldowns[key] <= 0:
			cooldowns.erase(key)
	for id: String in publishing:
		var request: Dictionary = publishing[id]
		if request.state == "pending" and request.due <= _today:
			_evaluate_request(id,request,studio)
	for id: String in projects.keys():
		var job: Dictionary = projects[id]
		if job.state == "evaluating" and _today >= job.evaluation_day:
			_evaluate(id,job)
		elif job.state == "working":
			_progress(id,job,studio.progress.get(id,0.0))

func _progress(id: String, job: Dictionary, progress: float) -> void:
	if _today > job.deadline:
		job.late += 1
		if job.has("maximum"):
			if _today > job.maximum + 80:
				if progress >= 1:
					job.state = "ultimatum"
					_event("ultimatum",id)
				else:
					cancel(id)
				return
		elif job.share * job.late * 0.02 >= PUBLISHERS[job.publisher].share.x:
			job.maximum = _today
	if job.done:
		return
	if progress >= job.milestone:
		var early: float = job.due - _today
		if early >= 10:
			job.deadline -= early * 0.9
			var bonus: float = 1000 + job.scale * 10000
			job.paid += bonus
			_event("early",id,bonus,10 + job.scale * 5)
		else:
			_event("milestone",id)
		_milestone(job)
	elif _today > job.due:
		_event("late",id,0,-2)

func request_publishing(id: String, publisher: String, scale: float, rng: RandomNumberGenerator) -> bool:
	if not PUBLISHERS.has(publisher) or projects.has(id) or publishing.has(id):
		return false
	publishing[id] = {"publisher": publisher, "scale": scale, "state": "pending",
		"due": _today + rng.randi_range(3,5), "roll": rng.randf()}
	return true

func _evaluate_request(id: String, request: Dictionary, studio: Dictionary) -> void:
	var p: Dictionary = PUBLISHERS[request.publisher]
	var total := 0.0
	var count := 0
	for game: Dictionary in studio.games:
		if game.release_day >= _today - 1200:
			total += game.rating
			count += 1
	var average := total / maxi(count,1)
	var risk: float = 1 - absf(average - p.minimum) / (10 - p.minimum)
	if studio.reputation < p.publish_rep.x or studio.employees < p.employees or request.scale < p.publish_scale.x or average < p.minimum or risk >= request.roll:
		request.state = "declined"
		_event("declined",id)
		return
	var size: float = request.scale - p.publish_scale.x
	var completion: float = studio.progress[id]
	var strength := lerpf(p.ad,1,minf(1,size / (p.publish_scale.y - p.publish_scale.x)))
	strength *= lerpf(0.5,1,inverse_lerp(p.publish_rep.x,p.publish_rep.y,studio.reputation))
	request.state = "offered"
	request.merge({"deadline": _today + _months(studio,p,size,1-completion)*20,
		"gain": lerpf(p.gain.x,p.gain.y,strength), "cost": lerpf(p.cost.x,p.cost.y,strength),
		"share": lerpf(p.royalty.x,p.royalty.y,risk), "instant": 0,
		"milestone": snappedf(completion,0.1)})
	_event("publishing_offer",id)

func respond_publishing(id: String, accept: bool) -> bool:
	if not publishing.has(id) or publishing[id].state != "offered":
		return false
	publishing[id].state = "accepted" if accept else "declined"
	if accept:
		_start(id,publishing[id].duplicate(),true)
	return true

func release(project_id: String, rating: float, day_number: int) -> bool:
	if not projects.has(project_id):
		publishing.erase(project_id)
		return false
	var job: Dictionary = projects[project_id]
	if job.state not in ["working","ultimatum"]:
		return false
	cooldowns[job.publisher] = 240
	job.state = "selling" if job.published else "evaluating"
	job.rating = rating
	job.evaluation_day = day_number + 20
	return true

func _evaluate(id: String, job: Dictionary) -> void:
	var minimum: float = PUBLISHERS[job.publisher].share.x
	var penalty := minf(minimum,job.share * 0.02 * job.late)
	job.share = maxf(minimum,job.share - penalty) if job.rating >= job.target else minimum
	job.state = "selling"
	offer.clear()
	_payout(id,job,job.sales)

func _payout(id: String, job: Dictionary, money: float) -> void:
	var amount := ceili(money * job.share)
	job.payout += amount
	_event("royalties",id,amount)

func sale(project_id: String, money: float, copies: int) -> bool:
	if not projects.has(project_id):
		return false
	var job: Dictionary = projects[project_id]
	if job.state not in ["selling","evaluating"]:
		return false
	job.sales += money
	job.copies += copies
	if job.state == "selling":
		_payout(project_id,job,money)
	return true

func off_market(id: String) -> void:
	var job: Dictionary = projects[id]
	if job.state == "evaluating":
		_evaluate(id,job)
	var p: Dictionary = PUBLISHERS[job.publisher]
	if job.sales < job.funding * p.cover:
		_event("shortfall",id,-roundf(job.funding * p.repay + job.instant))
	job.state = "off_market"
	job.off_market_day = _today
	history[id] = job
	projects.erase(id)
	publishing.erase(id)

func cancel(id: String, scrapped := false) -> void:
	publishing.erase(id)
	if not projects.has(id):
		return
	var job: Dictionary = projects[id]
	var loss := floorf(job.paid / 70.0)
	if scrapped:
		loss += floorf(job.funding / (50.0 if job.published else 70.0))
	var penalty := floorf(2 * job.paid)
	if job.published:
		penalty += 2 * job.funding
	else:
		offer.clear()
	_event("cancelled",id,-penalty,-loss)
	cooldowns[job.publisher] = 180
	projects.erase(id)
