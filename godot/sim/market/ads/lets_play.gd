extends RefCounted

const Catalog = preload("res://sim/market/ads/creators/catalog.gd")
const Popularity = preload("res://sim/market/ads/popularity.gd")

var campaigns: Dictionary = {}
var _creators: Dictionary = {}
var _past_views: Dictionary = {}
var _previous_owners: int = 0
var _previous_week: int = -1
var _day: float = 0.0
var _extra_tutorial_shown: bool = false


func active(project_id: int) -> bool:
	return campaigns.has(project_id)


func _price(id: String) -> int:
	var spec: Dictionary = Catalog.DATA[id]
	var excess: float = _creators[id].viewers - spec.threshold
	return spec.base + spec.increment * floori(excess / spec.section) if excess > 0 else 0


func offers(rng: RandomNumberGenerator) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id: String in _creators:
		var creator: Dictionary = _creators[id]
		if not creator.checked:
			if rng.randi_range(1, 100) <= 25:
				creator.cooldown = rng.randi_range(2, 6)
			creator.checked = true
		var spec: Dictionary = Catalog.DATA[id]
		var description: String = spec.description
		if spec.has("extra_description") and _day >= _date(spec.extra_year, spec.extra_month):
			description += "\n" + spec.extra_description
		result.append({
			"id": id, "name": spec.name, "icon": spec.icon, "description": description,
			"price": _price(id), "viewers": creator.viewers, "cooldown": creator.cooldown,
			"busy": creator.cooldown > 0 or creator.working, "videos": spec.videos
		})
	return result


func start(project: Dictionary, ids: Array, completion: float, verdict: float,
		max_scale: float, funds: int) -> int:
	if ids.is_empty() or completion < 0.4 or max_scale <= 0:
		return -1
	var cost: int = 0
	var series: Dictionary = {}
	for id: String in ids:
		if not _creators.has(id) or series.has(id):
			return -1
		var creator: Dictionary = _creators[id]
		if creator.cooldown > 0 or creator.working:
			return -1
		cost += _price(id)
		series[id] = {
			"completion": completion, "made": 0, "remaining": Catalog.DATA[id].videos,
			"extra": false, "views": 0
		}
	if cost > funds:
		return -1
	var project_id: int = project.id
	if not active(project_id):
		campaigns[project_id] = {
			"series": {}, "scale": project.scale / max_scale, "total_views": 0,
			"total_videos": 0, "remaining": 0, "peak": 0, "popularity": 0.0,
			"weekly": [], "extra_videos": 0, "contributors": 0, "penalty": false
		}
		if not _past_views.has(project_id):
			_past_views[project_id] = {}
	var campaign: Dictionary = campaigns[project_id]
	for id: String in series:
		var creator: Dictionary = _creators[id]
		creator.working = true
		creator.rating = verdict
		creator.contracts += 1
		campaign.remaining += series[id].remaining
	campaign.series.merge(series)
	return cost


func off_market(project_id: int) -> void:
	if active(project_id):
		for id: String in campaigns[project_id].series:
			_creators[id].working = false
		campaigns.erase(project_id)
	_past_views.erase(project_id)


static func _date(year: int, month: int) -> int:
	return (year - 1988) * 240 + (month - 1) * 20


func advance_day(day: float, projects: Dictionary, owners: int, reputation: float,
		rng: RandomNumberGenerator, total_users: int = -1) -> Array[Dictionary]:
	_day = day
	var events: Array[Dictionary] = []
	for id: String in Catalog.DATA:
		var spec: Dictionary = Catalog.DATA[id]
		if not _creators.has(id) and day >= _date(spec.year, spec.month):
			_creators[id] = {
				"viewers": 0.0, "cooldown": 0, "checked": false, "contracts": 0,
				"working": false, "rating": 0.0
			}
	var week: int = ceili(day / 5.0) - floori(day / 20.0) * 4
	if week == _previous_week:
		return events
	_previous_week = week
	var change: int = owners - _previous_owners
	_previous_owners = owners
	var ceiling: int = roundi((total_users if total_users >= 0 else owners) * 0.005)
	for id: String in _creators:
		var creator: Dictionary = _creators[id]
		if creator.cooldown > 0:
			creator.cooldown -= 1
		else:
			creator.checked = false
		if change > 0:
			var spec: Dictionary = Catalog.DATA[id]
			var viewers: float = creator.viewers
			var growth: float = viewers + change * 0.005 + minf(change, viewers * 0.0001)
			growth += floorf(0.5 * creator.rating)
			growth = floorf(growth * rng.randf_range(0.8, 1.2)) * spec.growth
			creator.viewers = minf(ceiling * spec.cap, viewers + growth)
	for project_id: int in campaigns.keys():
		if not projects.has(project_id):
			off_market(project_id)
			continue
		_publish(projects[project_id], reputation, events)
	return events


func _publish(project: Dictionary, reputation: float, events: Array[Dictionary]) -> void:
	var campaign: Dictionary = campaigns[project.id]
	var history: Dictionary = _past_views[project.id]
	var weekly_views: int = 0
	var weekly_gain: float = 0.0
	for id: String in campaign.series.keys():
		var series: Dictionary = campaign.series[id]
		var creator: Dictionary = _creators[id]
		var spec: Dictionary = Catalog.DATA[id]
		var rating: float = creator.rating
		var drop: float = series.made * 0.05
		if rating >= 8:
			drop -= series.made * 0.015
		var factor: float = clampf(1.0 - maxf(0, 8 - rating) / 10 - drop, 0.1, 1.0)
		if series.completion < 0.8:
			# The original uses the remaining fraction, then removes the penalty at 80%.
			factor *= 1.0 - series.completion / 0.8
			campaign.penalty = true
		var viewers: float = creator.viewers
		var views: int = ceili(viewers * factor * campaign.scale)
		series.views += views
		series.made += 1
		weekly_views += views
		var previous: int = history.get(id, 0)
		history[id] = previous + views
		if viewers > 0:
			var saturation: float = maxf(1, previous / (viewers * 5) * 40)
			var amount: int = roundi(views * 0.01 / saturation)
			weekly_gain += Popularity.gain(project, amount, reputation, _day)
		series.remaining -= 1
		campaign.remaining -= 1
		campaign.total_videos += 1
		if series.remaining > 0:
			continue
		if not series.extra and rating >= spec.min_rating and project.genre in spec.genres:
			series.remaining = spec.extra
			series.extra = true
			creator.cooldown = 6
			campaign.extra_videos += spec.extra
			campaign.contributors += 1
			campaign.remaining += spec.extra
			events.append({
				"type": "free_extra_videos", "project_id": project.id, "creator": id,
				"videos": spec.extra, "tutorial": not _extra_tutorial_shown, "reputation_gain": 0
			})
			_extra_tutorial_shown = true
		else:
			creator.working = false
			creator.rating = 0.0
			campaign.series.erase(id)
	campaign.weekly.append(weekly_views)
	campaign.peak = maxi(weekly_views, campaign.peak)
	campaign.total_views += weekly_views
	campaign.popularity += weekly_gain
	var finished: bool = campaign.series.is_empty()
	var event: Dictionary = {
		"type": "playthrough_over" if finished else "playthrough_progressed",
		"project_id": project.id, "views": weekly_views, "popularity_gain": weekly_gain,
		"remaining": campaign.remaining, "reputation_gain": 0
	}
	if finished:
		event.summary = campaign
		campaigns.erase(project.id)
	events.append(event)


func snapshot() -> Dictionary:
	return {
		"campaigns": campaigns, "creators": _creators, "past_views": _past_views,
		"owners": _previous_owners, "week": _previous_week, "day": _day,
		"tutorial_shown": _extra_tutorial_shown
	}.duplicate(true)


func restore(data: Dictionary) -> void:
	campaigns = data.campaigns.duplicate(true)
	_creators = data.creators.duplicate(true)
	_past_views = data.past_views.duplicate(true)
	_previous_owners = data.owners
	_previous_week = data.week
	_day = data.day
	_extra_tutorial_shown = data.tutorial_shown
