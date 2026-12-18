extends RefCounted

signal snapshot_saved

const Session := preload("res://sim/session.gd")
const HISTORY := "user://campaigns.cfg"

var enabled := true
var _session: WeakRef
var _host: Control
var _has_save := false
var _pending := false


func bind(game: Session, host: Control) -> void:
	_session = weakref(game)
	_host = host
	_has_save = false
	_pending = false
	if game.playthrough_id.is_empty():
		game.playthrough_id = Crypto.new().generate_random_bytes(16).hex_encode()
	game.clock.new_year.connect(_new_year)
	game.clock.post_update.connect(_after_update)
	game.campaign.campaign_finished.connect(_finished)


func _new_year() -> void:
	_pending = enabled and _has_save


func _after_update(_delta: float, _simulated: float) -> void:
	if not _pending:
		return
	_pending = false
	var game: Session = _session.get_ref()
	var folder := snapshot_folder(game.playthrough_id)
	var result := DirAccess.make_dir_recursive_absolute(folder)
	var year: int = game.clock.year - game.campaign.config.year + 1
	var path := folder.path_join("%d.save" % year)
	if result == OK:
		result = game.save_game(path)
	if result == OK:
		saved(path)
		snapshot_saved.emit()
	else:
		push_error("%s — %s" % [path, error_string(result)])


static func snapshot_folder(id: String) -> String:
	return "user://snapshots".path_join(id)


func loaded(_path: String) -> void:
	_has_save = true


func saved(path: String, preview: Image = null) -> void:
	_has_save = true
	var game: Session = _session.get_ref()
	var info := ConfigFile.new()
	info.set_value("save", "playthrough_id", game.playthrough_id)
	info.set_value("save", "studio", game.studio_name)
	info.set_value("save", "funds", game.finance.funds)
	info.set_value("save", "year", game.clock.year)
	var result := info.save(path + ".cfg")
	if result != OK:
		push_error("%s.cfg — %s" % [path, error_string(result)])
	if DisplayServer.get_name() == "headless":
		return
	var image: Image = preview.duplicate() if preview else _host.get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		push_error("Cannot capture save preview for %s" % path)
		return
	image.resize(320, 180, Image.INTERPOLATE_LANCZOS)
	result = image.save_png(path + ".png")
	if result != OK:
		push_error("%s.png — %s" % [path, error_string(result)])


static func _progress() -> ConfigFile:
	var config := ConfigFile.new()
	if FileAccess.file_exists(HISTORY):
		var result := config.load(HISTORY)
		if result != OK:
			push_error("%s — %s" % [HISTORY, error_string(result)])
	return config


static func default_difficulty() -> String:
	return "easy" if _progress().get_value("finished", "story_mode", false) else "ultra_easy"


func _finished(mode: String) -> void:
	var config := _progress()
	config.set_value("finished", mode, true)
	var result := config.save(HISTORY)
	if result != OK:
		push_error("%s — %s" % [HISTORY, error_string(result)])
