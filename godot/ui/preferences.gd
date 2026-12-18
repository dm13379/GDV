extends Node

const SONGS := ["clean_code", "content_content", "debug", "dream_project", "flow",
	"morning_session", "night_owl", "work_of_love"]
const LANGUAGES := ["en", "zh", "de", "fr", "ru"]
const PATH := "user://settings.cfg"
const KEYS := {
	"toggle_time": KEY_SPACE, "timeline": KEY_T, "expenses": KEY_E,
	"property": KEY_P, "projects": KEY_C, "job_seekers": KEY_J,
	"employee_manage": KEY_M, "floor_up": KEY_PAGEUP, "floor_down": KEY_PAGEDOWN
}
const VOLUMES := {"Effects": 1.0, "Speech": 1.0, "Ambient": 1.0, "Music": 0.5}
var config := ConfigFile.new()
static var drop_limit := 500
static var cast_shadows := true
static var ao_samples := 7
static var ambient_occlusion: bool:
	get:
		return ao_samples > 0
static var lightmap_size := 3
static var pedestrian_count := 50
var music := AudioStreamPlayer.new()
var effects := AudioStreamPlayer.new()
var playlist: Array[String] = []
var in_game := false

func _ready() -> void:
	for id: String in VOLUMES:
		if AudioServer.get_bus_index(id) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, id)
	music.bus = &"Music"
	effects.bus = &"Effects"
	add_child(music)
	add_child(effects)
	music.finished.connect(_play_next)
	var err := config.load(PATH)
	if err != OK and err != ERR_FILE_NOT_FOUND:
		push_error(error_string(err))
	apply()

func apply() -> void:
	drop_limit = config.get_value("game", "weather", 500)
	cast_shadows = config.get_value("game", "cast_shadows", true)
	ao_samples = config.get_value("game", "ao_samples", 7)
	lightmap_size = config.get_value("game", "lightmap_size", 3)
	pedestrian_count = config.get_value("game", "pedestrian_count", 50)
	TranslationServer.set_locale(config.get_value("game", "language", "en"))
	AudioServer.set_bus_volume_db(0, linear_to_db(config.get_value("game", "volume", 1.0)))
	for id: String in VOLUMES:
		var volume: float = config.get_value("game", id.to_lower(), VOLUMES[id])
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(id), linear_to_db(volume))
	if DisplayServer.get_name() == "headless":
		return
	var window := get_window()
	var screen: int = config.get_value("game", "display", window.current_screen)
	if screen >= 0 and screen < DisplayServer.get_screen_count() and screen != window.current_screen:
		window.current_screen = screen
	var mode: int = config.get_value("game", "mode", 0)
	window.mode = Window.MODE_FULLSCREEN if mode == 2 else Window.MODE_WINDOWED
	if mode != 2:
		window.borderless = mode == 1
		window.size = config.get_value("game", "resolution", Vector2i(1280, 720))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if config.get_value(
		"game", "vsync", false) else DisplayServer.VSYNC_DISABLED)

func command(key: Key) -> String:
	for id: String in KEYS:
		if key != KEY_NONE and config.get_value("controls", id, KEYS[id]) == key:
			return id
	return ""

func switch(playing: bool) -> void:
	if playing == in_game and music.playing:
		return
	in_game = playing
	_play_next()

func _play_next() -> void:
	var track := "menu"
	if in_game:
		if playlist.is_empty():
			playlist.assign(SONGS)
			playlist.shuffle()
		track = playlist.pop_back()
	music.stream = load("res://assets/audio/%s.ogg" % track)
	music.play()

func sound(id: String) -> void:
	effects.stream = load("res://assets/audio/%s.ogg" % id)
	effects.play()
