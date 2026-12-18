extends RefCounted

const Popularity = preload("res://sim/market/ads/popularity.gd")
const CHANNELS := {
	"cgi_trailer": {"cost": 500000, "year": 1993, "base": 14500, "ratio": 0.1},
	"gameplay_trailer": {"cost": 35000, "year": 1988, "base": 1000, "ratio": 0.005},
	"ads_on_websites": {"cost": 100000, "year": 1996, "base": 6000, "ratio": 0.05},
	"tv_ad": {"cost": 400000, "year": 1988, "base": 15000, "ratio": 0.1},
	"public_event": {"cost": 200000, "year": 1988, "base": 9000, "ratio": 0.01},
	"snack_promotion": {"cost": 500000, "year": 1988, "base": 20000, "ratio": 0.0001},
	"ads_on_radio_stations": {"cost": 150000, "year": 1998, "base": 4000, "ratio": 0.005}
}

var campaigns: Dictionary = {}
var revealed: Dictionary = {}
var screenshots: Dictionary = {}
var shilling := preload("res://sim/market/ads/shilling.gd").new()
var lets_play := preload("res://sim/market/ads/lets_play.gd").new()
var press := preload("res://sim/market/ads/press.gd").new()


func quote(channels: Array, budget: float, rounds: int, year: int) -> int:
	if channels.is_empty() or budget < 0.5 or budget > 1.0 or rounds < 1 or rounds > 5:
		return -1
	var cost := 0
	var seen := {}
	for channel: String in channels:
		if seen.has(channel) or not CHANNELS.has(channel) or CHANNELS[channel].year > year:
			return -1
		seen[channel] = true
		cost += floori(CHANNELS[channel].cost * budget)
	return cost * rounds


func start(project_id: int, channels: Array, budget: float, rounds: int, year: int,
		day: float, funds: int) -> int:
	var cost := quote(channels, budget, rounds, year)
	if cost < 0 or cost > funds or campaigns.has(project_id):
		return -1
	campaigns[project_id] = {
		"channels": channels.duplicate(), "remaining": channels.duplicate(), "budget": budget,
		"rounds": rounds, "cost": cost, "last": day, "delay": clampi(floori(20.0 / channels.size()), 1, 5),
		"performed": {}, "popularity": 0.0, "reputation": 0.0, "penalty": false, "boost": false
	}
	return cost


func cancel(project_id: int) -> Dictionary:
	var summary: Dictionary = campaigns.get(project_id, {})
	campaigns.erase(project_id)
	return summary


func active(project_id: int) -> bool:
	return campaigns.has(project_id) or shilling.active(project_id) or lets_play.active(project_id)


func post_screenshots(project: Dictionary, day: float, verdict: float) -> bool:
	if project.get("release_date", -1.0) >= 0.0 or screenshots.has(project.id):
		return false
	screenshots[project.id] = {"day": floori(day + 5.0), "rating": verdict}
	return true


func _evaluate(project: Dictionary, day: float, reputation: float) -> Dictionary:
	var rating: float = screenshots[project.id].rating
	screenshots.erase(project.id)
	var count: int = project.get("screenshots_count", 0)
	var efficiency := 1.0
	if count > 0:
		efficiency = 0.15 if count >= 5 else 1.0 - pow(6 - count, log(0.15) / log(5))
	if rating < 5.0:
		efficiency *= (rating - 5.0) / 4.0
	else:
		efficiency *= (rating - 5.0) / 5.0
		if project.has("screenshots_day"):
			efficiency *= minf(1.0, (day - project.screenshots_day) / 40.0)
	var amount := (1000.0 + pow(reputation, log(1000) / log(16000))) * efficiency
	if amount > 0.0:
		amount = Popularity.gain(project, amount, reputation, day)
	else:
		project.popularity = maxf(0.0, project.get("popularity", 0.0) - ceilf(-amount * 0.25))
		project.moment_popularity = maxf(0.0, project.get("moment_popularity", 0.0) + amount)
	project.screenshots_count = count + 1
	project.screenshots_day = day
	return {"type": "screenshots_evaluation", "project_id": project.id,
		"popularity_gain": amount, "reputation_gain": 0.0}


func _perform(project: Dictionary, day: float, owners: int, reputation: float,
		rng: RandomNumberGenerator) -> Dictionary:
	var campaign: Dictionary = campaigns[project.id]
	var remaining: Array = campaign.remaining
	var channel: String = remaining.pop_at(rng.randi_range(0, remaining.size() - 1))
	var option: Dictionary = CHANNELS[channel]
	var amount: float = option.base + reputation * option.ratio
	if channel == "gameplay_trailer":
		amount += pow(project.get("trailer_verdict", project.rating), log(8000) / log(10))
	elif channel == "cgi_trailer" and project.has("previous_rating"):
		var score: float = project.previous_rating
		if score <= 5.0:
			amount *= (5.0 - score) * 0.15
		elif score >= 7.0:
			amount *= (score - 7.0) * 0.05
	var boost := 1.0
	if project.get("marketing_familiarity", 0.0) >= 0.8:
		boost *= 1.2
		campaign.boost = true
	if project.get("completion", 1.0) < 0.4:
		boost *= 0.7
		campaign.penalty = true
	amount = minf(amount * (boost * campaign.budget), maxf(0.0, owners - campaign.popularity))
	var gain := Popularity.gain(project, amount, reputation, day)
	# project.lua treats the numeric scaler as a truth test, then uses the default rate.
	var rate := 0.02 if reputation < 20000.0 else 0.0
	if project.get("contractor") or project.get("publisher"):
		rate *= 0.1
	var rep := minf(400.0, gain * rate)
	campaign.performed[channel] = gain
	campaign.popularity += gain
	campaign.reputation += rep
	campaign.last = day
	var event := {"type": "mass_advert_performed", "project_id": project.id, "channel": channel,
		"popularity_gain": gain, "reputation_gain": rep}
	if remaining.is_empty():
		campaign.rounds -= 1
		if campaign.rounds > 0:
			campaign.remaining = campaign.channels.duplicate()
		else:
			if rng.randi_range(1, 100) <= 25 + 10 * campaign.performed.size():
				var unknown: Array[String] = []
				for id: String in campaign.performed:
					if not revealed.has(id):
						unknown.append(id)
				if not unknown.is_empty():
					var learned := unknown[rng.randi_range(0, unknown.size() - 1)]
					revealed[learned] = true
					event.revealed = learned
			event.summary = cancel(project.id)
	return event


func advance_day(day: float, projects: Dictionary, owners: int, reputation: float,
		rng: RandomNumberGenerator, total_users: int = -1) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for id: int in projects:
		if screenshots.has(id) and day >= screenshots[id].day:
			events.append(_evaluate(projects[id], day, reputation))
		if campaigns.has(id) and day >= campaigns[id].last + campaigns[id].delay:
			var event := _perform(projects[id], day, owners, reputation, rng)
			reputation += event.reputation_gain
			events.append(event)
	var users := total_users if total_users >= 0 else owners
	for event: Dictionary in shilling.advance_day(day, projects, users, reputation, rng):
		events.append(event)
		reputation = maxf(0.0, reputation + event.reputation_gain)
	events.append_array(lets_play.advance_day(day, projects, owners, reputation, rng, users))
	events.append_array(press.advance_day(day, projects, owners, reputation, rng))
	for id: int in projects:
		projects[id].advertising = active(id)
		Popularity.fade_before_release(projects[id])
	return events


func snapshot() -> Dictionary:
	return {"campaigns": campaigns.duplicate(true), "revealed": revealed.duplicate(),
		"screenshots": screenshots.duplicate(true), "shilling": shilling.snapshot(),
		"lets_play": lets_play.snapshot(), "press": press.snapshot()}


func restore(data: Dictionary) -> void:
	campaigns = data.campaigns.duplicate(true)
	revealed = data.revealed.duplicate()
	screenshots = data.screenshots.duplicate(true)
	shilling.restore(data.shilling)
	lets_play.restore(data.lets_play)
	press.restore(data.press)
