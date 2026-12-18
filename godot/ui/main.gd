extends Control

const Session = preload("res://sim/session.gd")
const Menu = preload("menu.gd")
const Editor = preload("editor.gd")
const Office = preload("office_view.gd")
const Hud = preload("hud.gd")
const Preferences = preload("preferences.gd")
const Projects = preload("projects.gd")
const StaffPanel = preload("staff.gd")
const Business = preload("business.gd")
const EventBox = preload("event_box.gd")
const Designer = preload("character_designer.gd")

var preferences := Preferences.new()
var history := preload("save_history.gd").new()
var session: Session
var world: Control
var office: Office
var hud: Hud
var events: EventBox
var modal: Control
var dismiss: Callable
var save_preview: Image
var autosave_elapsed := 0.0
var current_save := ""

func _ready() -> void:
	preload("localization.gd").install()
	theme = preload("theme.gd").create()
	add_child(preferences)
	_main_menu()

func _cover(parent: Control, child: Control) -> void:
	parent.add_child(child)
	child.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _clear_modal() -> void:
	if modal:
		modal.queue_free()
		modal = null
	dismiss = Callable()

func _replace(next: Control) -> void:
	_clear_modal()
	if world:
		world.queue_free()
	world = next
	_cover(self, world)

func _main_menu() -> void:
	session = null
	office = null
	hud = null
	events = null
	preferences.switch(false)
	var menu := Menu.new()
	menu.new_game.connect(func(mode: String, difficulty: String, seed_value: int) -> void:
		var options := menu.options.duplicate(true)
		options["timescale"] = menu.timescale
		_design_character(mode, difficulty, seed_value, options))
	menu.load_game.connect(_load)
	menu.settings_requested.connect(_settings)
	menu.editor_requested.connect(_editor)
	menu.quit_requested.connect(get_tree().quit)
	_replace(menu)

func _editor() -> void:
	var editor := Editor.new()
	editor.closed.connect(_main_menu)
	editor.play_map.connect(func(data: Dictionary) -> void:
		_design_character("freeplay", "normal", 1, {}, data))
	_replace(editor)

func _design_character(mode: String, difficulty: String, seed_value: int, options: Dictionary, map: Dictionary = {}) -> void:
	world.process_mode = Node.PROCESS_MODE_DISABLED
	var cancel := func() -> void:
		world.process_mode = Node.PROCESS_MODE_INHERIT
		_clear_modal()
	_overlay(cancel)
	var designer := Designer.new()
	_cover(modal, designer)
	designer.cancelled.connect(cancel)
	designer.completed.connect(func(config: Dictionary) -> void:
		options.player = config
		_start(mode, difficulty, seed_value, options, map))
	designer.setup(false)

func _start(mode: String, difficulty: String, seed_value: int, options: Dictionary, map: Dictionary = {}) -> void:
	var game := Session.new()
	game.new_game(mode, difficulty, seed_value, options)
	if not map.is_empty():
		game.office.load_map(map)
	_enter(game)

func _load(path: String = "user://studio.save") -> void:
	var game := Session.new()
	var result := game.load_game(path)
	if result != OK:
		_notice(tr("Load game"), error_string(result))
	else:
		_enter(game)
		current_save = path
		history.loaded(path)

func _enter(game: Session) -> void:
	session = game
	current_save = ""
	autosave_elapsed = 0.0
	preferences.switch(true)
	_replace(Control.new())
	world.name = "World"
	office = Office.new()
	office.name = "Office"
	_cover(world, office)
	office.bind(game)
	hud = Hud.new()
	hud.name = "HUD"
	_cover(world, hud)
	hud.bind(game, office)
	hud.action.connect(_action)
	hud.speed_requested.connect(_speed)
	events = EventBox.new()
	world.add_child(events)
	events.bind(game)
	events.action.connect(_action)
	var guidance := preload("tutorial_guidance.gd").new()
	_cover(world, guidance)
	guidance.bind(game.campaign.objectives, self)
	history.enabled = preferences.config.get_value("game", "snapshots", true)
	history.bind(game, self)
	history.snapshot_saved.connect(events.post.bind(tr("SNAPSHOT_SAVED")))
	_show_event()
	var cover := ColorRect.new()
	cover.color = Color8(0, 19, 28)
	cover.mouse_filter = MOUSE_FILTER_IGNORE
	cover.z_index = 100
	_cover(world, cover)
	var reveal := cover.create_tween()
	reveal.tween_property(cover, "color:a", 0.0, 1.0)
	reveal.tween_callback(cover.queue_free)

func _process(delta: float) -> void:
	if session and not modal and not office.library_open():
		_show_event()
		if not modal:
			session.advance(delta)
			_show_event()
			if not modal:
				_autosave(delta)

func _autosave(delta: float) -> void:
	var minutes: int = preferences.config.get_value("game", "autosave", 5)
	if minutes == 0:
		autosave_elapsed = 0.0
		return
	autosave_elapsed += delta
	if autosave_elapsed < 60 * minutes:
		return
	autosave_elapsed -= 60 * minutes
	var base := current_save.get_basename().trim_suffix("_autosave")
	if base.is_empty():
		base = "user://" + session.studio_name.validate_filename()
	var path := base + "_autosave.save"
	var result := session.save_game(path)
	if result != OK:
		_notice(tr("Autosave"), error_string(result))
		return
	history.saved(path)
	events.post(tr("GAME_AUTOSAVED"))

func _speed(value: int) -> void:
	if not session.clock.can_adjust_speed or session.clock.paused or office.panel.visible:
		return
	var previous := session.clock.speed
	session.clock.set_speed(value)
	if previous == session.clock.speed:
		return
	if session.clock.speed > 0:
		preferences.sound("time_set_%d" % session.clock.speed)
	else:
		preferences.sound("time_pause")

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo() or not event is InputEventKey:
		return
	var key := (event as InputEventKey).keycode
	if modal:
		if dismiss.is_valid() and (key == KEY_ESCAPE or (
				modal.has_node("Timeline") and preferences.command(key) == "timeline")):
			dismiss.call()
	elif session and not office.library_open():
		match key:
			KEY_ESCAPE:
				if office.panel.visible:
					office.close_build()
				else:
					_pause()
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5: _speed(key - KEY_0)
			KEY_F5: _save()
			KEY_F9: _load()
			_:
				var command := preferences.command(key)
				if command == "toggle_time":
					_speed(0)
				elif command == "timeline":
					_action("timeline")
				elif not command.is_empty():
					hud.command(command)

func _close_panel() -> void:
	_clear_modal()
	session.dispatch("frameController.EVENTS.CLEARED_FRAMES")

func _action(id: String) -> void:
	if id == "build":
		office.toggle_build()
		return
	office.close_build()
	if id == "menu":
		_pause()
		return
	_overlay(_close_panel)
	match id:
		"timeline":
			var timeline := preload("timeline.gd").new()
			timeline.name = "Timeline"
			_cover(modal, timeline)
			timeline.closed.connect(_close_panel)
			timeline.bind(session)
		"preferences":
			var settings := preload("office_preferences.gd").new()
			_cover(modal, settings)
			settings.closed.connect(_close_panel)
			settings.bind(session)
		"objectives":
			var objectives := preload("objectives.gd").new()
			_cover(modal, objectives)
			objectives.closed.connect(_close_panel)
			objectives.bind(session)
		"staff", "job_seekers":
			var staff := StaffPanel.new()
			_cover(modal, staff)
			staff.closed.connect(_close_panel)
			staff.bind(session)
			if id == "job_seekers":
				staff.tabs.current_tab = StaffPanel.Page.HIRING
		"projects":
			var projects := Projects.new()
			_cover(modal, projects)
			projects.closed.connect(_close_panel)
			projects.platforms_requested.connect(_action.bind("platforms"))
			projects.bind(session)
		"business", "platforms", "conventions", "rivals":
			var business := Business.new()
			_cover(modal, business)
			business.closed.connect(_close_panel)
			business.bind(session)
			if id == "platforms":
				business.open_platforms()
			elif id == "conventions":
				business.open_conventions()
			elif id == "rivals":
				business.open_rivals()

func _overlay(close: Callable) -> void:
	_clear_modal()
	var shade := ColorRect.new()
	shade.color = Color(0.026, 0.045, 0.074, 0.68)
	modal = shade
	modal.name = "Modal"
	dismiss = close
	_cover(self, modal)

func _dialog(title: String, close: Callable = Callable()) -> VBoxContainer:
	_overlay(close)
	var center := CenterContainer.new()
	_cover(modal, center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 390
	column.add_theme_constant_override("separation", 9)
	panel.add_child(column)
	var heading := Label.new()
	heading.text = title
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_color_override("font_color", Color("f6c074"))
	heading.add_theme_font_size_override("font_size", 25)
	column.add_child(heading)
	return column

func _paragraph(column: VBoxContainer, body: String) -> void:
	if body.is_empty():
		return
	var label := Label.new()
	label.text = body
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(label)

func _button(column: VBoxContainer, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.pressed.connect(preferences.sound.bind("button_click"))
	button.pressed.connect(action)
	column.add_child(button)
	return button

func _notice(title: String, text: String) -> void:
	var column := _dialog(title, _clear_modal)
	_paragraph(column, text)
	_button(column, "OK", _clear_modal)

func _show_event() -> void:
	if modal:
		return
	var title := session.popup
	var page: Dictionary = session.campaign.page
	if title.is_empty() and page.is_empty():
		return
	preferences.sound("popup_1")
	if session.founder_retiring:
		var column := _dialog(title)
		_paragraph(column, session.popup_body)
		_button(column, "CREATE_NEW_CHARACTER", _descendant)
	elif title == "Enter Studio Name":
		_name_prompt(tr("My studio"))
	elif title == "Game Over":
		var column := _dialog(title)
		_paragraph(column, session.popup_body)
		_button(column, "Load game", _load)
		_button(column, "Main menu", _main_menu)
	elif not title.is_empty():
		var column := _dialog(title)
		_paragraph(column, session.popup_body)
		_button(column, "OK", func() -> void:
			session.confirm_popup()
			_clear_modal())
	else:
		var column := _dialog(page.title)
		_paragraph(column, page.text)
		if not str(page.get("sound", "")).is_empty():
			var voice := AudioStreamPlayer.new()
			voice.bus = &"Speech"
			voice.stream = load(page.sound)
			column.add_child(voice)
			voice.play()
		for index in range(page.options.size()):
			_button(column, page.options[index], _choose.bind(index))

func _descendant() -> void:
	_overlay(Callable())
	var designer := Designer.new()
	_cover(modal, designer)
	designer.completed.connect(func(config: Dictionary) -> void:
		if session.succeed_founder(config):
			_clear_modal()
		else:
			designer.status.text = tr("Invalid character configuration"))
	designer.setup(true)

func _name_prompt(value: String) -> void:
	_overlay(Callable())
	var frame := Panel.new()
	modal.add_child(frame)
	frame.size = Vector2(380, 105)
	frame.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	var heading := Label.new()
	heading.text = "Enter Studio Name"
	heading.position = Vector2(10, 4)
	heading.add_theme_font_size_override("font_size", 20)
	frame.add_child(heading)
	var edit := LineEdit.new()
	edit.placeholder_text = "Enter Studio Name"
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit.max_length = 25
	edit.text = value
	edit.position = Vector2(5, 35)
	edit.size = Vector2(370, 30)
	frame.add_child(edit)
	var confirm := Button.new()
	confirm.text = "Confirm studio name"
	confirm.position = Vector2(5, 70)
	confirm.size = Vector2(370, 30)
	confirm.add_theme_font_size_override("font_size", 20)
	for state: String in ["normal", "pressed", "hover"]:
		var style: StyleBoxFlat = theme.get_stylebox(state, "Button").duplicate()
		style.set_content_margin_all(2)
		confirm.add_theme_stylebox_override(state, style)
	frame.add_child(confirm)
	confirm.pressed.connect(func() -> void: _confirm_name(edit.text))
	edit.text_submitted.connect(_confirm_name)
	edit.grab_focus()
	edit.select_all()

func _confirm_name(value: String) -> void:
	if value.strip_edges().is_empty():
		return
	var back := _name_prompt.bind(value)
	var column := _dialog("Confirm Studio Name", back)
	column.custom_minimum_size.x = 486
	_paragraph(column, tr("CONFIRM_STUDIO_NAME_DESC"))
	_button(column, "Yes", func() -> void:
		if session.name_studio(value):
			_clear_modal())
	_button(column, "No", back)

func _choose(index: int) -> void:
	session.campaign.choose(index)
	_clear_modal()

func _save(path: String = "user://studio.save") -> void:
	var result := session.save_game(path)
	if result == OK:
		current_save = path
		history.saved(path, save_preview if modal else null)
	_notice(tr("Save game"), tr("Game saved") if result == OK else error_string(result))

func _save_menu(saving: bool) -> void:
	var column := _dialog("Save game" if saving else "Load game", _pause)
	var input := LineEdit.new()
	if saving:
		input.text = session.studio_name.validate_filename()
		column.add_child(input)
		_button(column, "Save game", func() -> void:
			if input.text.strip_edges().is_valid_filename():
				_save_as("user://" + input.text.strip_edges() + ".save"))
		input.grab_focus()
		input.select_all()
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 260
	column.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	var paths: Array[String] = []
	for file: String in DirAccess.get_files_at("user://"):
		var path := "user://" + file.trim_suffix(".bak")
		if path.ends_with(".save") and not paths.has(path):
			paths.append(path)
	for path in paths:
		var action := _save_as.bind(path) if saving else _load.bind(path)
		_button(rows, path.get_file().get_basename(), action)
	_button(column, "Back", _pause)

func _save_as(path: String) -> void:
	if not FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".bak"):
		_save(path)
		return
	var back := _save_menu.bind(true)
	var column := _dialog("Overwrite save?", back)
	_paragraph(column, path.get_file().get_basename())
	_button(column, "Yes", _save.bind(path))
	_button(column, "No", back)

func _pause() -> void:
	if not modal and DisplayServer.get_name() != "headless":
		save_preview = get_viewport().get_texture().get_image()
	var column := _dialog("Game menu", _clear_modal)
	_button(column, "Resume", _clear_modal)
	_button(column, "Save game", _save_menu.bind(true))
	_button(column, "Load game", _save_menu.bind(false))
	_button(column, "Settings", _settings)
	_button(column, "Main menu", _main_menu)
	_button(column, "Quit", get_tree().quit)

func _settings() -> void:
	var back := _pause if session else _clear_modal
	_overlay(back)
	var options := preload("settings.gd").new()
	_cover(modal, options)
	options.closed.connect(func() -> void:
		history.enabled = preferences.config.get_value("game", "snapshots", true)
		back.call())
	options.bind(preferences)
