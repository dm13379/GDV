extends RefCounted

const Session = preload("res://sim/session.gd")
const Development = preload("res://sim/development.gd")
const Progress = preload("res://sim/development/progress.gd")
const Employee = preload("res://sim/staff/employee.gd")


static func capture(session: Session, rows: Array) -> void:
	var progress := Progress.new()
	var project: Dictionary = {}
	for contribution: Array in [
		["graphics", 2.5, true], ["graphics", 5.0, false],
		["sound", 1.0, false], ["graphics", 0.75, true]
	]:
		var category: String = contribution[0]
		progress.add_quality_point(project, category, contribution[1], contribution[2])
		var total := 0.0
		for points: float in project.quality.values():
			total += points
		rows.append([
			"quality", category, contribution[1], contribution[2], project.quality[category],
			project.get("employee_quality", {}).get(category, 0),
			project.get("feature_quality", {}).get(category, 0), total
		])
	for price: float in Development.PRICES:
		rows.append(["price", price, Development.price_factor(price)])
	var maximum := int(session.market.platforms.max_game_scale())
	for scale: int in range(1, maximum + 1):
		rows.append(["ideal", maximum, scale, Development.ideal_price(maximum, scale)])


static func _purchase(session: Session, rows: Array, level: Dictionary, item: String,
		target: Vector2i) -> Dictionary:
	var nearest := INF
	var location: Vector2i
	for tile: Vector2i in level.tiles:
		var distance := tile.distance_squared_to(target)
		if distance < nearest and session.office.can_place(item, tile, 1):
			nearest = distance
			location = tile
	if is_inf(nearest) or not session.office.place(item, location, 1):
		return {}
	var placed: Dictionary = level.objects.back()
	rows.append(["purchase", placed["class"], placed.x, placed.y, placed.rotation, session.finance.funds])
	return placed


static func _prepare_desk(session: Session, rows: Array, person: Employee) -> void:
	if session.office.workstations().is_empty():
		for building: Dictionary in session.office.buildings:
			if not building.owned:
				continue
			var level: Dictionary = building.levels[0]
			var desk := _purchase(session, rows, level, "workplace", level.tiles.keys().front())
			if desk.is_empty():
				return
			rows.append(["desk", desk.reachable, desk.entrance_valid, desk.lit])
			if not desk.lit:
				_purchase(session, rows, level, "light_source", Vector2i(desk.x, desk.y))
			break
	if person.desk < 0:
		var assigned := false
		for index: int in session.office.workstations().size():
			if session.staff.assign_desk(person.id, index):
				assigned = true
				break
		rows.append(["assign_workplace", person.id, assigned])


static func capture_after_year(session: Session, rows: Array, advance: Callable, frame: int,
		last_frame: int) -> void:
	var research := session.development.research
	for person: Employee in session.staff.employees.values():
		var eligible := session.staff.can_research(person.id)
		rows.append(["employee", person.id, person.desk >= 0, eligible])
		if not eligible:
			continue
		if person.desk < 0:
			_prepare_desk(session, rows, person)
		var worker := person.snapshot()
		worker.person = person
		worker.workplace = person.desk >= 0
		worker.day = session.clock.time
		for id: String in research.available(session.clock.year, session.clock.month):
			var allowed := research.can_begin(id, worker, session.clock.year, session.clock.month)
			rows.append(["eligibility", id, allowed])
			if not allowed:
				continue
			var assignment_index := rows.size()
			if not session.development.begin_research(id, person.id):
				return
			var task: Dictionary = research.active[person.id]
			var field: String = task.field
			# 指派调用内部抽取初始练习间隔。按基线格式将操作放在其随机输入之前。
			rows.insert(assignment_index, ["assign", frame, person.id, task.id, field, task.required, task.interval])
			var previous := -1
			while true:
				var finished: bool = id in research.researched
				if previous != task.work or finished:
					rows.append(["research", frame, session.clock.time, task.work, task.progress_time,
						person.skills.development, person.skill_experience.development,
						person.skills[field], person.skill_experience[field], finished])
				if finished or not research.active.has(person.id) or frame >= last_frame:
					return
				previous = task.work
				var before: float = session.clock.time
				advance.call()
				frame += 1
				if session.clock.time == before:
					return
