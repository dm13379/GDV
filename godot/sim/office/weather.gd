extends RefCounted

const Calendar = preload("res://sim/calendar.gd")
const LIGHT_TIMES := [0, 150, 240, 300, 480, 600, 1080, 1200, 1440]
const LIGHT_COLORS := [
	Color8(25, 29, 40), Color8(25, 29, 40), Color8(188, 160, 126),
	Color8(198, 183, 139), Color8(221, 216, 179), Color8(255, 249, 216),
	Color8(255, 249, 216), Color8(142, 138, 114), Color8(25, 29, 40)
]
signal thunder(delay: float)

var rng := RandomNumberGenerator.new()
var intensity := 0.0
var target := 0.0
var duration := 0.0
var wetness := 0.0
var direction := 0.0
var strikes := 0
var delay := 0.0
var hold := 0.0
var flash := 0.0
var _restored := false
var puddles: Dictionary[Vector2i, Vector3] = {}
var puddle_time := 0.0
var _buildings: Array[Dictionary]
var _region := Rect2i()


func set_region(buildings: Array[Dictionary], map_size: Vector2i) -> void:
	_buildings = buildings
	var bounds := Rect2i()
	for building in buildings:
		for cell: Vector2i in building.levels[0].tiles:
			var tile := Rect2i(cell, Vector2i.ONE)
			bounds = bounds.merge(tile) if bounds.has_area() else tile
	_region = bounds.grow(5).intersection(Rect2i(Vector2i.ONE, map_size))


func _puddles(delta: float, step: float) -> void:
	for cell: Vector2i in puddles.keys():
		var puddle := puddles[cell]
		puddle.z = clampf(puddle.z + step * (0.05 if intensity > 0 else -0.01), 0, 1)
		if puddle.z <= 0:
			puddles.erase(cell)
		else:
			puddles[cell] = puddle
	if puddles.size() >= 400 or not _region.has_area():
		return
	puddle_time += delta * intensity
	if puddle_time <= 0.5:
		return
	puddle_time -= 0.5
	var pos := Vector2i(rng.randi_range(_region.position.x, _region.end.x - 1), rng.randi_range(_region.position.y, _region.end.y - 1))
	if puddles.has(pos):
		return
	for building in _buildings:
		if building.levels[0].tiles.has(pos):
			return
	puddles[pos] = Vector3(rng.randi_range(0, 360), rng.randi_range(1, 3), 0)


func bind(clock: Calendar, seed_value: int) -> void:
	if not _restored:
		rng.seed = seed_value
	if not clock.new_week.is_connected(_week):
		clock.new_day.connect(_dry)
		clock.new_week.connect(_week)
		clock.post_update.connect(_advance)


func _dry() -> void:
	if intensity == 0:
		wetness = maxf(0, wetness - 0.05)


func _week() -> void:
	_dry()
	if target > 0 or rng.randf_range(1, 100) > 3:
		return
	target = snappedf(rng.randf_range(0.25, 1.0), 0.01)
	strikes = rng.randi_range(10, 15) if target >= 0.8 and rng.randi_range(1, 100) <= 60 else 0
	duration = rng.randi_range(int(lerpf(180, 360, target * 0.75)), 360)
	delay = 0.0
	direction = rng.randf_range(PI * 0.25, PI * 0.4)


func _advance(delta: float, step: float) -> void:
	if step <= 0:
		return
	if intensity > 0 or not puddles.is_empty():
		_puddles(delta, step)
	if target == 0:
		return
	duration = maxf(0, duration - step)
	if duration > 0:
		intensity = move_toward(intensity, target, step / 15.0)
	else:
		intensity = move_toward(intensity, 0, step / 20.0)
		if intensity == 0:
			target = 0.0
	wetness = minf(1, wetness + step * intensity / 120.0)
	if intensity >= 0.8 and strikes > 0:
		if delay <= 0:
			thunder.emit(rng.randf_range(0.5, 1.0))
			strikes -= 1
			hold = PI * 0.1
			delay += rng.randf_range(10, 15)
			flash = 0
		else:
			delay -= delta
	if hold > 0:
		hold -= delta
		flash += step


func sunlight(time: float) -> Color:
	var minute := fposmod(time, Calendar.DAYS_IN_YEAR) * 1440.0 / Calendar.DAYS_IN_YEAR
	var index := LIGHT_TIMES.bsearch(minute, false)
	var weight := inverse_lerp(LIGHT_TIMES[index - 1], LIGHT_TIMES[index], minute)
	var current: Color = LIGHT_COLORS[index - 1].lerp(LIGHT_COLORS[index], weight)
	var gray := maxf(20.0 / 255, minf(current.r, minf(current.g, current.b)) - 120.0 / 255 * intensity)
	if hold > 0:
		var level := maxf(current.v - 120.0 / 255 * intensity, (135 + sin(flash * 10 * PI) * 45) / 255)
		return Color(level, level, level)
	return current.lerp(Color(gray, gray, gray), intensity)


func snapshot() -> Dictionary:
	return {"puddles": puddles.duplicate(), "puddle_time": puddle_time, "seed": rng.seed, "state": rng.state, "intensity": intensity, "target": target,
		"duration": duration, "wetness": wetness, "direction": direction,
		"strikes": strikes, "delay": delay, "hold": hold, "flash": flash}


func restore(data: Dictionary) -> void:
	puddles.assign(data.puddles)
	puddle_time = data.puddle_time
	rng.seed = data.seed
	rng.state = data.state
	for key: String in ["intensity", "target", "duration", "wetness", "direction", "strikes", "delay", "hold", "flash"]:
		set(key, data[key])
	_restored = true

