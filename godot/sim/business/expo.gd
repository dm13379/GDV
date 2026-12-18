extends RefCounted

const Calendar := preload("res://sim/calendar.gd")
const DURATION := 3
const EXHIBITIONS := {
	"e3": {
		"name": "VGPE", "opens": [1995, 2], "month": 6, "entry": 5000,
		"staff": 300, "visitors": 60000, "range": [0.9, 1.1],
		"booths": [
			{"cost": 5000, "capacity": 2000, "staff": 5, "games": 2},
			{"cost": 50000, "capacity": 4500, "staff": 10, "games": 4},
			{"cost": 250000, "capacity": 15000, "staff": 15, "games": 6}]
	},
	"gdc": {
		"name": "Game Developer Congregation", "opens": [1988, 2], "month": 4,
		"entry": 5000, "staff": 360, "visitors": 70000, "range": [0.65, 1.4],
		"booths": [
			{"cost": 10000, "capacity": 2500, "staff": 4, "games": 2},
			{"cost": 75000, "capacity": 5000, "staff": 8, "games": 4},
			{"cost": 300000, "capacity": 20000, "staff": 13, "games": 6}]
	},
	"gamescom": {
		"name": "SocGames", "opens": [2009, 6], "month": 8, "entry": 6000,
		"staff": 324, "visitors": 50000, "range": [0.4, 2.5],
		"booths": [
			{"cost": 20000, "capacity": 7000, "staff": 6, "games": 2},
			{"cost": 85000, "capacity": 20000, "staff": 11, "games": 4},
			{"cost": 330000, "capacity": 50000, "staff": 16, "games": 6}]
	},
	"gameon": {
		"name": "GYGO", "opens": [1993, 7], "month": 9, "entry": 500,
		"staff": 216, "visitors": 12000, "range": [0.98, 1.4],
		"booths": [
			{"cost": 1000, "capacity": 1200, "staff": 5, "games": 2},
			{"cost": 5000, "capacity": 2500, "staff": 8, "games": 4},
			{"cost": 15000, "capacity": 5000, "staff": 12, "games": 6}]
	}
}

var bookings: Dictionary = {}
var active: Dictionary = {}
var results: Dictionary = {}
var _events: Array[Dictionary] = []
var _staff: RefCounted
var _development: RefCounted


func bind(staff: RefCounted, development: RefCounted) -> void:
	_staff = staff
	_development = development


func available(year: int, month: int) -> Array[String]:
	var ids: Array[String] = []
	for id: String in EXHIBITIONS:
		var opens: Array = EXHIBITIONS[id].opens
		if Calendar.date_time(year, month) >= Calendar.date_time(opens[0], opens[1]):
			ids.append(id)
	return ids


func days_until(id: String, year: int, time: float) -> float:
	var date := Calendar.date_time(year, EXHIBITIONS[id].month)
	return date - time + (Calendar.DAYS_IN_YEAR if date < time else 0)


func fee(id: String, booth: int, own_staff: int) -> int:
	var expo: Dictionary = EXHIBITIONS[id]
	var size: Dictionary = expo.booths[booth - 1]
	return expo.entry + size.cost + (size.staff - own_staff) * expo.staff * DURATION


func _game(project_id: int) -> Dictionary:
	if _development.active.get("id") == project_id:
		return _development.active
	return _development.released.get(project_id, {})


func can_book(id: String, year: int, month: int, time: float) -> bool:
	if id not in available(year, month):
		return false
	if bookings.has(id):
		return bookings[id].reconfirm
	return days_until(id, year, time) >= 2 * Calendar.DAYS_IN_MONTH


func book(id: String, booth: int, games: Array, employees: Array, year: int, month: int, time: float) -> bool:
	if not can_book(id, year, month, time) or booth < 1 or booth > EXHIBITIONS[id].booths.size():
		return false
	var size: Dictionary = EXHIBITIONS[id].booths[booth - 1]
	if games.is_empty() or games.size() > size.games or employees.size() > size.staff:
		return false
	for project_id: int in games:
		if games.count(project_id) > 1 or _game(project_id).is_empty():
			return false
	for person_id: int in employees:
		if employees.count(person_id) > 1 or not _staff.employees.has(person_id) or _staff.absent.has(person_id):
			return false
		for other: String in bookings:
			if other != id and person_id in bookings[other].employees:
				return false
		for event: Dictionary in active.values():
			if person_id in event.employees:
				return false
	var cost := fee(id, booth, employees.size())
	var previous: int = bookings.get(id, {}).get("paid", 0)
	bookings[id] = {"booth": booth, "games": games.duplicate(), "employees": employees.duplicate(),
		"paid": cost, "reconfirm": false}
	_events.append({"kind": "expo_booked", "expo": id, "money": previous - cost})
	return true


func _refresh(id: String) -> void:
	var booking: Dictionary = bookings[id]
	for person_id: int in booking.employees.duplicate():
		if not _staff.employees.has(person_id) or _staff.absent.has(person_id):
			booking.employees.erase(person_id)
			booking.reconfirm = true
	for project_id: int in booking.games.duplicate():
		if _game(project_id).is_empty():
			booking.games.erase(project_id)
			booking.reconfirm = true


func _boost(employees: Array, required: int) -> float:
	var total := 0.0
	for person_id: int in employees:
		var person: RefCounted = _staff.employees[person_id]
		var skill := float(person.attributes.charisma) / 10.0 * 0.2
		skill += float(person.knowledge.get("public_speaking", 0)) / 1000.0 * 0.3
		if "silver_tongue" in person.traits:
			skill += 0.15
		total += maxf(0.0, skill) + 0.2
	return minf(1.7, 0.8 + total / required)


func on_month(year: int, month: int, time: float, rng: RandomNumberGenerator) -> void:
	for id: String in available(year, month):
		var expo: Dictionary = EXHIBITIONS[id]
		var remaining := days_until(id, year, time)
		if remaining > 1 and remaining <= Calendar.DAYS_IN_MONTH:
			_events.append({"kind": "expo_begins_soon", "expo": id})
		if expo.month != month or active.has(id):
			continue
		var amount := ceilf(expo.visitors * rng.randf_range(expo.range[0], expo.range[1]) / 10.0) * 10
		var previous: float = results.get(id, {}).get("rating", 0.0)
		var visitors := amount * (1.0 + minf(1.0, previous / 48.0) * 0.1)
		var event := {"visitors": visitors, "attracted": 0, "until": time + DURATION,
			"rating": 0.0, "employees": [], "scores": {}, "best": 0.0, "popularity": 0.0}
		if bookings.has(id):
			_refresh(id)
			if bookings[id].games.is_empty():
				cancel(id)
			else:
				event.merge(bookings[id], true)
				bookings.erase(id)
				for person_id: int in event.employees:
					_staff.leave(person_id, DURATION)
				for project_id: int in event.games:
					var score: float = _development.reviews.evaluate(_game(project_id), 0.75).rating
					event.scores[project_id] = score
					event.rating += score
					event.best = maxf(score, event.best)
		active[id] = event
		_events.append({"kind": "expo_begun", "expo": id})


func on_day(time: float, reputation: float, max_scale: float, internet: bool) -> void:
	for id: String in bookings:
		if not bookings[id].reconfirm:
			_refresh(id)
			if bookings[id].reconfirm:
				_events.append({"kind": "expo_reconfirm", "expo": id})
	for id: String in active.keys():
		var event: Dictionary = active[id]
		if not event.scores.is_empty():
			var size: Dictionary = EXHIBITIONS[id].booths[event.booth - 1]
			for person_id: int in event.employees.duplicate():
				if not _staff.employees.has(person_id):
					event.employees.erase(person_id)
				elif "extraverted" not in _staff.employees[person_id].traits:
					_staff.employees[person_id].add_drive(-2.0)
			event.boost = _boost(event.employees, size.staff)
			var interest: float = event.visitors * 0.2 * maxf(0.01, (event.best - 1.0) / 9.0)
			var limit := maxf(size.capacity * 0.01, size.capacity + 0.01 * event.visitors
				+ reputation * 0.001 - event.attracted * 0.05)
			event.attracted += roundi(minf(limit, interest) * event.boost)
		if time < event.until:
			continue
		for project_id: int in event.scores:
			var game := _game(project_id)
			if game.is_empty():
				continue
			var gain: float = event.best / event.scores[project_id] / event.scores.size()
			gain *= event.attracted * (2.5 if internet else 1.75) * game.scale / max_scale
			if game.has("release_date"):
				gain *= maxf(0.1, 1.0 - (time - game.release_date) * 0.05)
			event.popularity += gain
			_events.append({"kind": "expo_popularity", "expo": id,
				"project_id": project_id, "popularity": gain})
		results[id] = event
		active.erase(id)
		_events.append({"kind": "expo_finished", "expo": id})


func cancel(id: String) -> bool:
	if not bookings.has(id):
		return false
	_events.append({"kind": "expo_cancelled", "expo": id, "money": bookings[id].paid})
	bookings.erase(id)
	return true


func drain_events() -> Array[Dictionary]:
	var events := _events
	_events = []
	return events


func snapshot() -> Dictionary:
	return {"bookings": bookings, "active": active, "results": results, "events": _events}.duplicate(true)


func restore(data: Dictionary) -> void:
	bookings = data.bookings.duplicate(true)
	active = data.active.duplicate(true)
	results = data.results.duplicate(true)
	_events.assign(data.events.duplicate(true))
