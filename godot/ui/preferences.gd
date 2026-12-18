extends Node

const SONGS := ["clean_code", "content_content", "debug", "dream_project", "flow",
	"morning_session", "night_owl", "work_of_love"]
const LANGUAGES := ["en", "zh", "de", "fr", "ru"]
const PATH := "user://settings.cfg"
var config := ConfigFile.new()
var music := AudioStreamPlayer.new()
var effects := AudioStreamPlayer.new()
var playlist: Array[String] = []
var in_game := false

func _ready() -> void:
	add_child(music)
	add_child(effects)
	music.finished.connect(_play_next)
	var err := config.load(PATH)
	if err != OK and err != ERR_FILE_NOT_FOUND:
		push_error(error_string(err))
	apply()

func apply() -> void:
	TranslationServer.set_locale(config.get_value("game", "language", "en"))
	AudioServer.set_bus_volume_db(0, linear_to_db(config.get_value("game", "volume", 1.0)))
	music.volume_db = linear_to_db(config.get_value("game", "music", 0.5))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if config.get_value(
		"game", "fullscreen", false) else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if config.get_value(
		"game", "vsync", false) else DisplayServer.VSYNC_DISABLED)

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
