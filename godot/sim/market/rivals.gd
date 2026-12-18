extends RefCounted

signal event(kind: String, company_id: String, payload: Dictionary)

const Staff = preload("res://sim/market/rivals/staff.gd")
const Projects = preload("res://sim/market/rivals/projects.gd")
const Slander = preload("res://sim/market/rivals/slander.gd")
const Objects = preload("res://sim/office/catalog.gd")

var catalog: Dictionary = preload("res://sim/market/rivals/catalog.json").data
var companies: Dictionary = {}
var player: Dictionary = {"reputation": 0.0, "funds": 0.0, "suspicion": 0.0}
var platforms: RefCounted
var rng := RandomNumberGenerator.new()
var job_seekers: Array = []
var _day := 0.0
var _last_attempt := -1.0
var _defunct: Array = []
var _cooldown := 0
var _staff_count := 0


func new_game(map_id: int = 1, random: RandomNumberGenerator = null, config: Dictionary = {}) -> void:
	rng = random if random != null else RandomNumberGenerator.new()
	var scenario: Dictionary = catalog.maps[map_id - 1]
	player = {"reputation": 0.0, "funds": scenario.startMoney, "suspicion": 0.0}
	_day = 0.0
	_last_attempt = -1.0
	_staff_count = 0
	_cooldown = 0
	_defunct.clear()
	job_seekers.clear()
	companies.clear()
	var buildings: Dictionary = config.get("rival_buildings", scenario.get("rivalBuildings", {}))
	var map_data: Dictionary = load("res://sim/office/maps/%s.gd" % scenario.file).DATA
	for id: String in config.get("rivals", scenario.rivals):
		var c := _create(id, false)
		var offices: Variant = buildings.get(id, [])
		c.offices = offices if offices is Array else [offices]
		for prefab: Dictionary in map_data.prefabs:
			if prefab.id not in c.offices:
				continue
			c.asset_cost += prefab.cost
			for item: Dictionary in prefab.get("objects", []):
				if item["class"] == "workplace":
					c.asset_cost += Objects.OBJECTS.workplace.cost


func _create(id: String, generated: bool) -> Dictionary:
	var cfg: Dictionary = catalog.companies[id]
	var c := {
		"id": id, "name": cfg.name, "funds": cfg.startingFunds, "reputation": cfg.startingReputation,
		"anger": 0.0, "intimidation": 0.0, "relationship": 0.0, "total_anger": 0.0,
		"restore_cooldown": 0, "threat_time": -1.0, "threatened": false, "hostile": false,
		"introduced": false, "annoyed": false, "games": [], "project": {}, "offices": [],
		"asset_cost": 0.0, "base_buyout": 0.0, "days_left": 0, "genre_mastery": {}, "theme_mastery": {}
	}
	if generated:
		cfg = cfg.duplicate(true)
		var choices: Array = catalog.names.duplicate()
		for other: Dictionary in companies.values():
			choices.erase(other.name)
		c.name = choices[rng.randi_range(0, choices.size() - 1)]
		c.reputation = maxf(cfg.startingReputation * rng.randf_range(0.85, 0.95),
			floorf(player.reputation * rng.randf_range(1.15, 1.25)))
		c.funds = maxf(cfg.startingFunds, floorf(player.funds * rng.randf_range(1.25, 1.35)))
		if cfg.has("threatToPlayerOnReputation"):
			cfg.threatToPlayerOnReputation = floorf(cfg.threatToPlayerOnReputation * rng.randf_range(0.8, 0.95))
		cfg.maximumEmployees = mini(80, maxi(cfg.maximumEmployees, floori(_staff_count * rng.randf_range(0.8, 0.95))))
		var count := 0
		for spec: Dictionary in cfg.startingEmployees:
			count += int(spec.get("repeatFor", 1))
		var scale := maxf(cfg.maximumEmployees * rng.randf_range(0.7, 0.8), count * rng.randf_range(1.4, 1.6)) / count
		var offset := rng.randi_range(1, 5)
		for spec: Dictionary in cfg.startingEmployees:
			if spec.has("repeatFor"):
				spec.repeatFor = roundi(spec.repeatFor * scale)
			if spec.level is Array:
				spec.level = [spec.level[0] + offset, spec.level[1] + offset]
			else:
				spec.level += offset
		c.config = cfg
		c.base_buyout = rng.randf_range(0.15, 0.25) * maxf(10000000.0, player.funds)
	Slander.initialize(c)
	Staff.setup(c, cfg, _day, rng)
	companies[id] = c
	return c


func _remove(id: String) -> void:
	companies.erase(id)
	_cooldown = maxi(_cooldown, rng.randi_range(12, 15))
	if id not in _defunct:
		_defunct.append(id)
	event.emit("company_defunct", id, {})


func on_day(day: float) -> void:
	_day = day
	player.suspicion = maxf(0, player.suspicion - 0.8)
	for c: Dictionary in companies.values():
		if c.days_left > 0:
			c.days_left -= 1
			if c.days_left == 0:
				for emp: Dictionary in c.staff:
					if not emp.ceo and rng.randi_range(1, 100) <= 60:
						job_seekers.append(emp)
				_remove(c.id)
			continue
		var cfg: Dictionary = c.get("config", catalog.companies[c.id])
		c.annoyed = false
		c.suspicion = maxf(0, c.suspicion - 0.8)
		c.restore_cooldown = maxi(0, c.restore_cooldown - 1)
		Projects.on_day(c)
		# 原版 handleNewDay 只检查是否安排了威胁，不比较日期。
		if c.threat_time >= 0:
			c.threat_time = -1.0
			c.threatened = true
			c.introduced = true
			event.emit("threatened_player", c.id, {"dialogue": cfg.threatenDialogue})
		for notice: Dictionary in Staff.on_day(c, cfg, day, rng):
			event.emit(notice.kind, c.id, notice)


func on_week(day: float, player_reputation: float, random: RandomNumberGenerator,
		trends: Dictionary = {}, player_staff: Array = []) -> void:
	rng = random
	_day = day
	_staff_count = player_staff.size()
	player.reputation = player_reputation
	for c: Dictionary in companies.values():
		if c.days_left > 0:
			continue
		var cfg: Dictionary = c.get("config", catalog.companies[c.id])
		for notice: Dictionary in Slander.on_week(c, cfg, catalog.slander, player, day, rng):
			if notice.kind == "player_slander" and notice.success:
				for emp: Dictionary in c.staff.duplicate():
					if not emp.ceo and emp.hire_reputation - player.reputation > 1000 + emp.hire_reputation * 0.2:
						c.staff.erase(emp)
						c.salaries -= emp.salary
						job_seekers.append(emp)
			event.emit(notice.kind, c.id, notice)
		var game := Projects.on_week(c, cfg, day, rng, companies, trends, platforms)
		if not game.is_empty():
			event.emit("rival_release", c.id, game)
		var attempt := Staff.on_week(c, cfg, day, rng, player.reputation, player_staff, _last_attempt)
		if not attempt.is_empty():
			_last_attempt = day
			event.emit("attempt_steal", c.id, attempt)


func on_month(day: float, random: RandomNumberGenerator) -> void:
	rng = random
	_day = day
	for c: Dictionary in companies.values():
		if c.days_left > 0:
			continue
		var cfg: Dictionary = c.get("config", catalog.companies[c.id])
		if c.restore_cooldown == 0 and c.relationship < 0:
			c.relationship = minf(0, c.relationship + cfg.relationshipRestoreAmount)
		var had_money: bool = c.funds > 0
		for notice: Dictionary in Staff.on_month(c, cfg, day, rng, job_seekers):
			event.emit(notice.kind, c.id, notice)
		if c.funds < 0:
			if not had_money:
				c.days_left = 20
				event.emit("bankruptcy", c.id, {"days": c.days_left})
			elif c.project.get("finished", false):
				event.emit("rival_release", c.id, Projects.release(c, day))
	if _cooldown > 0:
		_cooldown -= 1
	elif not _defunct.is_empty():
		var id: String = _defunct[rng.randi_range(0, _defunct.size() - 1)]
		if not companies.has(id):
			var c := _create(id, true)
			event.emit("new_rival", id, {"name": c.name})


func active_games() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for c: Dictionary in companies.values():
		for game: Dictionary in c.games:
			if game.on_market:
				result.append(game)
	return result


func schedule(id: String, action_id: String) -> bool:
	return companies.has(id) and catalog.slander.has(action_id) and Slander.schedule(companies[id], catalog.slander[action_id], player.funds)


func sue(id: String) -> bool:
	return companies.has(id) and Slander.sue(companies[id])


func reconsider(id: String) -> bool:
	if not companies.has(id) or companies[id].rival_court != Slander.Court.IMMINENT:
		return false
	var c: Dictionary = companies[id]
	if not Slander.can_reconsider(c, catalog.companies[id]):
		return false
	c.rival_court = Slander.Court.NONE
	return true


func offer(id: String, employee_id: String) -> bool:
	return companies.has(id) and Staff.offer(companies[id], employee_id, _day, rng)


func call_ceo(id: String) -> String:
	var c: Dictionary = companies[id]
	if c.annoyed:
		return "annoyed"
	var cfg: Dictionary = catalog.companies[id]
	var dialogue: String = cfg.callDialogue if c.introduced else cfg.initialCallDialogue
	c.introduced = true
	return dialogue


func buyout_cost(id: String) -> float:
	if not companies.has(id):
		return INF
	var c: Dictionary = companies[id]
	var price: float = c.asset_cost + 10 * c.salaries
	if c.days_left == 0:
		price *= catalog.companies[id].preBankruptBuyoutCostMultiplier
	return price + c.base_buyout


func buyout(id: String) -> bool:
	var cost := buyout_cost(id)
	if player.funds < cost:
		return false
	var c: Dictionary = companies[id]
	var joined: Array[Dictionary] = []
	for emp: Dictionary in c.staff:
		if emp.ceo:
			continue
		var key: String = Staff.Recruitment.MAIN_SKILL.get(emp.role, "")
		var skill: float = emp.skills.get(key, emp.skills.values().max())
		var chance := maxf(65, 95 + 0.002 * player.reputation - skill + 0.00002 * (player.funds - cost))
		if rng.randi_range(1, 100) <= chance:
			joined.append(emp)
		elif rng.randi_range(1, 100) <= 60:
			job_seekers.append(emp)
	event.emit("bought_out", id, {"offices": c.offices, "staff": joined, "name": c.name, "cost": cost})
	_remove(id)
	return true


func snapshot() -> Dictionary:
	return {"companies": companies, "player": player, "rng_state": rng.state, "day": _day,
		"last_attempt": _last_attempt, "defunct": _defunct, "cooldown": _cooldown,
		"staff_count": _staff_count, "job_seekers": job_seekers}.duplicate(true)


func restore(data: Dictionary) -> void:
	companies = data.companies.duplicate(true)
	player = data.player.duplicate(true)
	rng.state = data.rng_state
	_day = data.day
	_last_attempt = data.last_attempt
	_defunct = data.defunct.duplicate()
	_cooldown = data.cooldown
	_staff_count = data.staff_count
	job_seekers = data.job_seekers.duplicate(true)
