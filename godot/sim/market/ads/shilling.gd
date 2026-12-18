extends RefCounted

const Popularity = preload("res://sim/market/ads/popularity.gd")
const SITES := {
	"4chinz": {"share": 10.0, "cost": 12500, "risk": 100, "opens": 200310},
	"pleb_pit": {"share": 16.0, "cost": 19000, "risk": 40, "opens": 200506},
	"igw": {"share": 7.0, "cost": 9000, "risk": 20, "opens": 199609},
	"tactical_gamer": {"share": 3.5, "cost": 4500, "risk": 20, "opens": 199602},
	"gameespionage": {"share": 3.0, "cost": 4000, "risk": 20, "opens": 199603},
	"gamedeluge": {"share": 4.0, "cost": 5500, "risk": 20, "opens": 200808},
	"videocenter": {"share": 8.0, "cost": 9000, "risk": 25, "opens": 200502},
}
const INTENSITIES := {
	1: {"price": 1.0, "reach": 1.0},
	2: {"price": 1.5, "reach": 1.2},
	3: {"price": 2.0, "reach": 1.4},
}

var campaigns: Dictionary[int, Dictionary] = {}
var exposed_on: Dictionary[String, float] = {}
var _total_share := 0.0


func _init() -> void:
	# 原版按全部站点分配份额，包括尚未开放的站点。
	for site: Dictionary in SITES.values():
		_total_share += site.share


func active(project_id: int) -> bool:
	return campaigns.has(project_id)


func available(site: String, year: int, month: int, day: float) -> bool:
	var date := year * 100 + month
	return SITES.has(site) and date >= 199603 and date >= SITES[site].opens and (
		not exposed_on.has(site) or day >= exposed_on[site] + 240.0
	)


func quote(sites: Array, intensity: int, duration: int, year: int, month: int,
		day: float, owners: int) -> float:
	if sites.is_empty() or not INTENSITIES.has(intensity) or duration not in [20, 40, 60]:
		return -1.0
	var cost := 0
	var seen: Dictionary[String, bool] = {}
	for site: String in sites:
		if seen.has(site) or not available(site, year, month, day):
			return -1.0
		seen[site] = true
		var data: Dictionary = SITES[site]
		var share: float = data.share / _total_share
		var visitors := floori(share * 0.1 * owners)
		cost += data.cost + floori(visitors / 15000.0) * 1000 + ceili(data.cost * share / 50.0) * 50
	return (cost + cost * 0.005 * duration) * INTENSITIES[intensity].price


func start(project: Dictionary, sites: Array, intensity: int, duration: int, year: int,
		month: int, day: float, owners: int, max_scale: float, funds: float) -> float:
	if not project.get("announced", false) or active(project.id):
		return -1.0
	var cost := quote(sites, intensity, duration, year, month, day, owners)
	if cost < 0 or cost > funds:
		return -1.0
	campaigns[project.id] = {
		"sites": sites.duplicate(), "intensity": intensity, "cost": cost,
		"start": day, "end_day": day + duration, "next_day": day,
		"scale_ratio": project.scale / max_scale, "exposed": {},
		"efficiency": 1.0, "total_gain": 0.0, "history": [],
	}
	return cost


func cancel(project_id: int) -> Dictionary:
	if not active(project_id):
		return {}
	var data := campaigns[project_id]
	campaigns.erase(project_id)
	return {"type": "shilling_cancelled", "project_id": project_id,
		"reputation_gain": 0.0, "campaign": data}


func _promote(data: Dictionary, project: Dictionary, day: float, owners: int,
		reputation: float, rng: RandomNumberGenerator) -> float:
	var count: int = data.sites.size()
	var risk: float = 5.0 + pow(5 * count, 1.1) + (day - data.start) * 2.0
	for site: String in data.sites:
		if data.exposed.has(site):
			continue
		var chance: float = risk + SITES[site].risk + data.exposed.size() * 20
		if rng.randi_range(1, 10000) <= chance:
			exposed_on[site] = day
			data.exposed[site] = day
			data.efficiency = maxf(0.5, data.efficiency - 0.05)

	var released: float = project.get("release_date", -1.0)
	var freshness := 1.0
	if released >= 0:
		freshness = lerpf(1.0, 0.1, minf(1.0, (day - released) / 100.0))
	var audience := owners * 0.004
	var hype: float = project.popularity + project.get("moment_popularity", 0.0)
	var saturation := lerpf(1.0, 0.25, minf(1.0, hype / audience))
	var factor: float = 0.3 * freshness * saturation * data.scale_ratio
	var ceiling := maxf(reputation, 1000.0) * rng.randf_range(0.15, 0.25) / count
	var gained := 0.0
	for site: String in data.sites:
		var efficiency := 0.1 if data.exposed.has(site) else 1.0
		efficiency *= INTENSITIES[data.intensity].reach * data.efficiency * (SITES[site].share / _total_share * 0.1)
		# LuaJIT 的 math.random(0.75, 1.1) 先向下取整再加下界。
		var spread := 0.75 + floorf(rng.randf() * 1.35)
		var desired := floorf(audience * efficiency * spread * factor)
		var amount := minf(owners - data.total_gain, minf(desired, ceiling))
		var actual := Popularity.gain(project, amount, reputation, day, 0.4)
		data.total_gain += actual
		gained += actual
	data.history.append(gained)
	data.next_day = day + 3.0
	return gained


func advance_day(day: float, projects: Dictionary, owners: int, reputation: float,
		rng: RandomNumberGenerator) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	for project_id: int in campaigns.keys():
		var data := campaigns[project_id]
		var expired: bool = day >= data.end_day
		var progressed: bool = not expired and day >= data.next_day
		var gained := 0.0
		if progressed:
			gained = _promote(data, projects[project_id], day, owners, reputation, rng)
		var count: int = data.exposed.size()
		var loss := minf(reputation, 6.0 * count * (1.0 + reputation / 2000.0))
		reputation -= loss
		var finished: bool = expired or count == data.sites.size()
		if finished or progressed or loss > 0:
			var event := {"project_id": project_id, "popularity_gain": gained,
				"reputation_gain": -loss, "exposed": data.exposed.keys(),
				"type": "shilling_progress" if progressed else "shilling_penalty"}
			if finished:
				event.type = "shilling_finished" if expired else "shilling_exposed"
				event.campaign = data
				campaigns.erase(project_id)
			events.append(event)
	return events


func snapshot() -> Dictionary:
	return {"campaigns": campaigns.duplicate(true), "exposed_on": exposed_on.duplicate()}


func restore(data: Dictionary) -> void:
	campaigns.assign(data.campaigns.duplicate(true))
	exposed_on.assign(data.exposed_on)
