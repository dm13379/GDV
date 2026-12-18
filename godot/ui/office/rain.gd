extends RefCounted

const Weather = preload("res://sim/office/weather.gd")
const Preferences = preload("res://ui/preferences.gd")
const LIGHT = preload("res://ui/office/rainLow.ogg")
const MEDIUM = preload("res://ui/office/rainMed.ogg")
const HEAVY = preload("res://ui/office/rainHeavy.ogg")
const THUNDER = preload("res://ui/office/thunder.ogg")

var rain := AudioStreamPlayer.new()
var thunder := AudioStreamPlayer.new()
var rng := RandomNumberGenerator.new()
var drops: Array[Vector4] = []
var splashes: Array[Vector3] = []
var drop_budget := 0.0
var splash_budget := 0.0
var direction := 0.0
var weather: Weather


func bind(view: Control, model: Weather) -> void:
	if not rain.get_parent():
		rain.bus = &"Ambient"
		thunder.bus = &"Ambient"
		view.add_child(rain)
		view.add_child(thunder)
		rain.volume_db = linear_to_db(0.5)
		thunder.stream = THUNDER
	if weather and weather.thunder.is_connected(_thunder):
		weather.thunder.disconnect(_thunder)
	weather = model
	weather.thunder.connect(_thunder)
	drops.clear()
	splashes.clear()
	rain.stop()


func _thunder(delay: float) -> void:
	var model := weather
	await thunder.get_tree().create_timer(delay).timeout
	if is_instance_valid(thunder) and model == weather:
		thunder.play()


func advance(step: float, size: Vector2, zoom: float) -> void:
	var intensity := weather.intensity
	var stream: AudioStream
	if intensity >= 0.1 and intensity <= 0.3:
		stream = LIGHT
	elif intensity >= 0.31 and intensity <= 0.65:
		stream = MEDIUM
	elif intensity >= 0.66:
		stream = HEAVY
	if stream != rain.stream:
		rain.stream = stream
	if stream and not rain.playing:
		rain.play()
	if intensity == 0:
		drops.clear()
		splashes.clear()
		return
	direction = weather.direction
	var velocity := Vector2.from_angle(direction) * 800 * zoom * step
	var limit := int(Preferences.drop_limit * intensity)
	drop_budget += step * 240 * intensity
	drops.resize(mini(limit, drops.size()))
	for i in mini(int(drop_budget), limit - drops.size()):
		var wide := rng.randf() > 0.5
		var speed := rng.randf_range(0.75 if wide else 0.5, 1)
		var factor := rng.randf_range(0.5 if wide else 0.75, 1)
		drops.append(Vector4(rng.randf() * size.x, rng.randf() * size.y, speed, -factor if wide else factor))
	drop_budget = fmod(drop_budget, 1)
	for i in drops.size():
		var drop := drops[i]
		drop.x = wrapf(drop.x + velocity.x * drop.z, -200, size.x + 200)
		drop.y = wrapf(drop.y + velocity.y * drop.z, -200, size.y + 200)
		drops[i] = drop
	for i in range(splashes.size() - 1, -1, -1):
		splashes[i].z += step
		if splashes[i].z >= 0.3:
			splashes.remove_at(i)
	splash_budget += step * 720 * intensity
	for i in mini(int(splash_budget), 400 - splashes.size()):
		splashes.append(Vector3(rng.randf() * size.x, rng.randf() * size.y, 0))
	splash_budget = fmod(splash_budget, 1)


func draw(view: Control) -> void:
	for splash in splashes:
		var at := Vector2(splash.x, splash.y)
		if view.call("outside", at):
			view.call("_sprite", "rainsplash_%d" % (1 + int(splash.z / 0.05)), at, 0.0, Vector2.ONE, Color8(200, 200, 200, 200))
	for drop in drops:
		var key := "rain_droplet_2" if drop.w < 0 else "rain_droplet"
		view.call("_sprite", key, Vector2(drop.x, drop.y), direction + PI * 0.5, Vector2.ONE * absf(drop.w), Color8(132, 132, 132, 100))
