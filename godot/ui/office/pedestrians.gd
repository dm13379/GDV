extends RefCounted

const Session = preload("res://sim/session.gd")
const Preferences = preload("res://ui/preferences.gd")
const Navigation = preload("res://sim/office/navigation.gd")
const Data = preload("res://ui/office/avatar_data.gd")
const SKIN := [Color8(255, 163, 127), Color8(255, 198, 178), Color8(104, 78, 0)]
const OPEN := [0, 0, 0, 0]


class Walker:
	var home: int
	var last: int
	var returning := false
	var asleep := false
	var sleep_left := 0
	var wake_hour: int
	var speed: float
	var multiplier := 1.0
	var position: Vector2
	var path := PackedVector2Array()
	var next := 1
	var progress := 0.0
	var angle := 0.0
	var cycle := 0.0
	var female: bool
	var colors: Dictionary


var session: Session
var rng := RandomNumberGenerator.new()
var graph := AStar2D.new()
var stride: int
var homes: Array[Array] = []
var walkers: Array[Walker] = []
var streets: Array[int] = []
var indoors: Dictionary[Vector2i, bool] = {}
var hour: int
var bedtime: bool
var raining: bool
var cooldown := 0.0
var bounds := Rect2()


func _cell(index: int) -> Vector2i:
	return Vector2i(index % stride, floori(float(index) / stride))


func _index(cell: Vector2i) -> int:
	return cell.y * stride + cell.x


func bind(value: Session) -> void:
	session = value
	rng.seed = session.rng.seed
	homes.clear()
	walkers.clear()
	indoors.clear()
	streets.clear()
	graph.clear()
	cooldown = 0.0
	var data := session.office.map_data
	stride = data.width + 1
	var walls: Dictionary[Vector2i, Array] = {}
	for index: int in data.get("pedestrianTiles", []):
		var cell := _cell(index)
		walls[cell] = OPEN
		streets.append(index)
	for building in session.office.buildings:
		var level: Dictionary = building.levels[0]
		var rooms: Array[Vector2i] = []
		for cell: Vector2i in level.tiles:
			indoors[cell] = true
			if building.get("residential", false) and not level.blocked.has(cell):
				walls[cell] = level.tiles[cell].walls
				rooms.append(cell)
			else:
				walls.erase(cell)
		if not rooms.is_empty():
			homes.append(rooms)
	if homes.is_empty() or streets.is_empty():
		return
	for cell: Vector2i in walls:
		graph.add_point(_index(cell), cell)
	for cell: Vector2i in walls:
		for offset in Navigation.EDGES:
			var neighbor := cell + offset
			if walls.has(neighbor) and Navigation._open(walls[cell], walls[neighbor], offset):
				graph.connect_points(_index(cell), _index(neighbor))
	hour = floori(_hours())
	bedtime = hour < 7 or hour > 19
	raining = session.office.weather.target > 0
	_resize()
	var fraction := 1.0 if bedtime or session.office.weather.intensity >= 0.4 else 0.75
	for i in floori(walkers.size() * fraction):
		var person := walkers[i]
		person.position = _destination(person.home)
		_sleep(person)


func _hours() -> float:
	return fposmod(session.clock.time, session.clock.DAYS_IN_YEAR) * 24 / session.clock.DAYS_IN_YEAR


func _resize() -> void:
	var count := Preferences.pedestrian_count
	if count < walkers.size():
		walkers.resize(count)
	while walkers.size() < count:
		var person := Walker.new()
		person.position = _cell(streets[rng.randi_range(0, streets.size() - 1)])
		person.home = rng.randi_range(0, homes.size() - 1)
		person.last = person.home
		person.female = rng.randi_range(1, 100) <= 50
		person.speed = rng.randi_range(60, 80) / 48.0
		person.wake_hour = rng.randi_range(5, 13)
		person.colors = {"hairColor": SKIN[0], "skinColor": SKIN[rng.randi_range(0, 2)]}
		for key: String in Data.CLOTHES:
			var palette: Array = Data.CLOTHES[key]
			person.colors[key] = palette[rng.randi_range(0, palette.size() - 1)]
		walkers.append(person)


func _destination(building: int) -> Vector2:
	var cells: Array = homes[building]
	return cells[rng.randi_range(0, cells.size() - 1)]


func _sleep(person: Walker) -> void:
	person.asleep = true
	person.returning = false
	person.sleep_left = rng.randi_range(60, 360)
	person.path.clear()


func _route(person: Walker, returning: bool) -> void:
	var destination := person.home
	if not returning and homes.size() > 1:
		destination = rng.randi_range(0, homes.size() - 2)
		if destination >= person.last:
			destination += 1
	person.last = destination
	person.returning = returning
	var start := _index(Vector2i(person.position.round()))
	var end := _index(Vector2i(_destination(destination)))
	person.path = graph.get_point_path(start, end)
	person.next = 1
	person.progress = 0.0
	if person.path.is_empty():
		return
	if person.path.size() == 1:
		if returning:
			_sleep(person)
		return
	person.path[0] = person.position
	person.multiplier = 1.75 if rng.randi_range(1, 100) <= 5 else 1.0


func _walk(person: Walker, step: float) -> void:
	var index := person.next
	var target := person.path[index]
	var direction := Vector2.UP.angle_to(target - person.position)
	if index + 1 < person.path.size() and person.progress >= 0.6:
		var upcoming := Vector2.UP.angle_to(person.path[index + 1] - person.position)
		direction = lerp_angle(direction, upcoming, (person.progress - 0.6) * 2)
	person.angle = rotate_toward(person.angle, direction, step * TAU * 1.5)
	person.progress = minf(1, person.progress + step * person.speed * person.multiplier)
	person.position = person.path[index - 1].lerp(target, person.progress)
	person.cycle = fposmod(person.cycle + step * person.multiplier * 1.5, 1)
	if person.progress == 1:
		person.progress = 0
		person.next += 1
		if person.next == person.path.size() and person.returning:
			_sleep(person)


func advance(delta: float) -> bool:
	if homes.is_empty() or streets.is_empty():
		return false
	var changed := walkers.size() != Preferences.pedestrian_count
	if changed:
		_resize()
	var step := delta * session.clock.real_speed
	if step <= 0 or walkers.is_empty():
		return changed
	var now := _hours()
	var night_started := false
	if floori(now) != hour:
		hour = floori(now)
		night_started = not bedtime and (hour <= 7 or hour >= 19)
		bedtime = hour <= 7 or hour >= 19
	var was_raining := raining
	raining = session.office.weather.target > 0
	cooldown -= step
	var wake := cooldown <= 0 and not bedtime
	if wake:
		cooldown += 1
	for person in walkers:
		if person.asleep:
			if wake:
				person.sleep_left -= 1
				if person.sleep_left <= 0 and not raining and now >= person.wake_hour:
					person.asleep = false
			continue
		if bounds.has_point(person.position):
			changed = true
		if was_raining != raining:
			person.multiplier = 2 if raining else 1
		if night_started or (raining and not was_raining and not person.returning):
			_route(person, true)
		elif person.next >= person.path.size():
			_route(person, person.returning)
		else:
			_walk(person, step)
	return changed


func draw(view: Control) -> void:
	var first: Vector2i = view.call("cell_at", Vector2.ZERO)
	var last: Vector2i = view.call("cell_at", view.size)
	bounds = Rect2(first, last - first).grow(2)
	var zoom: float = view.get("zoom")
	for person in walkers:
		if person.asleep or not bounds.has_point(person.position) or indoors.has(Vector2i(person.position.round())):
			continue
		var center: Vector2 = view.call("screen_at", person.position + Vector2.ONE * 0.5)
		var pose := "walk" if person.next < person.path.size() else "stand"
		if person.female:
			pose += "_f"
		for layer: Array in Data.POSES[pose]:
			var frames: Array = layer[1]
			var frame: Array = frames[floori(person.cycle * frames.size())]
			var offset := Vector2(frame[3], frame[4]) - Vector2(frame[1], frame[2]).rotated(person.angle)
			view.call("_sprite", frame[0], center + offset * zoom, person.angle, Vector2.ONE, person.colors[layer[0]])
