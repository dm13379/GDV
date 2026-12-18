extends Control

const Session = preload("res://sim/session.gd")
const Menu = preload("menu.gd")
const Editor = preload("editor.gd")
const Office = preload("office_view.gd")
const Hud = preload("hud.gd")
const Preferences = preload("preferences.gd")
const PANELS := {
	"projects": preload("projects.gd"),
	"staff": preload("staff.gd"),
	"business": preload("business.gd"),
}

var preferences := Preferences.new()
var session: Session
var world: Control
var office: Office
var modal: Control
var dismiss: Callable
var last_speed := 1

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
	preferences.switch(false)
	var menu := Menu.new()
	menu.new_game.connect(func(mode: String, difficulty: String, seed_value: int) -> void:
		var options := menu.options.duplicate(true)
		options["timescale"] = menu.timescale
		_start(mode, difficulty, seed_value, options))
	menu.load_game.connect(_load)
	menu.settings_requested.connect(_settings)
	menu.editor_requested.connect(_editor)
	menu.quit_requested.connect(get_tree().quit)
	_replace(menu)

func _editor() -> void:
	var editor := Editor.new()
	editor.closed.connect(_main_menu)
	editor.play_map.connect(func(data: Dictionary) -> void:
		_start("freeplay", "normal", 1, {}, data))
	_replace(editor)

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

func _enter(game: Session) -> void:
	session = game
	last_speed = maxi(1, game.clock.speed)
	preferences.switch(true)
	_replace(Control.new())
	office = Office.new()
	_cover(world, office)
	office.bind(game)
	var hud := Hud.new()
	_cover(world, hud)
	hud.bind(game)
	hud.action.connect(_action)
	hud.speed_requested.connect(_speed)
	_show_event()

func _process(delta: float) -> void:
	if session and not modal:
		_show_event()
		if not modal:
			session.advance(delta)
			_show_event()

func _speed(value: int) -> void:
	if not session.clock.can_adjust_speed or session.clock.paused:
		return
	session.clock.set_speed(value)
	if session.clock.speed > 0:
		last_speed = session.clock.speed
		preferences.sound("time_set_%d" % last_speed)
	else:
		preferences.sound("time_pause")

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo() or not event is InputEventKey:
		return
	var key := (event as InputEventKey).keycode
	if modal:
		if key == KEY_ESCAPE and dismiss.is_valid():
			dismiss.call()
	elif session:
		match key:
			KEY_ESCAPE:
				if office.panel.visible:
					office.close_build()
				else:
					_pause()
			KEY_SPACE: _speed(0 if session.clock.speed else last_speed)
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5: _speed(key - KEY_0)
			KEY_F5: _save()
			KEY_F9: _load()

func _action(id: String) -> void:
	if id == "build":
		office.toggle_build()
		return
	office.close_build()
	if id == "menu":
		_pause()
		return
	_overlay(_clear_modal)
	var panel: Control = PANELS[id].new()
	_cover(modal, panel)
	panel.connect("closed", _clear_modal)
	panel.call("bind", session)

func _overlay(close: Callable) -> void:
	_clear_modal()
	var shade := ColorRect.new()
	shade.color = Color(0.026, 0.045, 0.074, 0.68)
	modal = shade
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
	if not title.is_empty():
		var column := _dialog(title)
		_paragraph(column, session.popup_body)
		if title == "Enter Studio Name":
			var edit := LineEdit.new()
			column.add_child(edit)
			var submit := func() -> void:
				if session.name_studio(edit.text):
					_clear_modal()
				else:
					edit.grab_focus()
			edit.text_submitted.connect(func(_value: String) -> void: submit.call())
			_button(column, "OK", submit)
			edit.grab_focus()
		else:
			_button(column, "OK", func() -> void:
				session.confirm_popup()
				_clear_modal())
	else:
		var column := _dialog(page.title)
		_paragraph(column, page.text)
		for index in range(page.options.size()):
			_button(column, page.options[index], _choose.bind(index))

func _choose(index: int) -> void:
	session.campaign.choose(index)
	_clear_modal()

func _save() -> void:
	var result := session.save_game()
	_notice(tr("Save game"), tr("Game saved") if result == OK else error_string(result))

func _pause() -> void:
	var column := _dialog("Game menu", _clear_modal)
	_button(column, "Resume", _clear_modal)
	_button(column, "Save game", _save)
	_button(column, "Load game", _load)
	_button(column, "Settings", _settings)
	_button(column, "Main menu", _main_menu)
	_button(column, "Quit", get_tree().quit)

func _settings() -> void:
	var back := _pause if session else _clear_modal
	var column := _dialog("Settings", back)
	var config := preferences.config
	var language := OptionButton.new()
	for name_value: String in ["English", "简体中文", "Deutsch", "Français", "Русский"]:
		language.add_item(name_value)
	language.select(Preferences.LANGUAGES.find(config.get_value("game", "language", "en")))
	column.add_child(language)
	var controls := {}
	for key: String in ["volume", "music"]:
		_paragraph(column, "Master volume" if key == "volume" else "Music volume")
		var slider := HSlider.new()
		slider.max_value = 1
		slider.step = 0.01
		slider.value = config.get_value("game", key, 1.0 if key == "volume" else 0.5)
		column.add_child(slider)
		controls[key] = slider
	for key: String in ["fullscreen", "vsync"]:
		var button := CheckButton.new()
		button.text = "Fullscreen" if key == "fullscreen" else "VSync"
		button.button_pressed = config.get_value("game", key, false)
		column.add_child(button)
		controls[key] = button
	_button(column, "Apply", func() -> void:
		config.set_value("game", "language", Preferences.LANGUAGES[language.selected])
		for key: String in controls:
			var item: Control = controls[key]
			config.set_value("game", key, item.value if item is HSlider else (item as CheckButton).button_pressed)
		preferences.apply()
		var result := config.save(Preferences.PATH)
		if result == OK:
			back.call()
		else:
			_notice(tr("Settings"), error_string(result)))
	_button(column, "Cancel", back)
