extends Control

signal new_game(mode: String, difficulty: String, seed_value: int)
signal load_game(path: String)
signal settings_requested
signal editor_requested
signal quit_requested

const Campaign := preload("res://sim/campaign.gd")
const Sheet := preload("res://assets/menu/main_menu.png")
const FAN := [Rect2(157,305,37,22), Rect2(195,308,34,23), Rect2(348,181,33,23), Rect2(348,205,33,23)]
const STEAM := [Rect2(356,229,7,14), Rect2(247,287,8,14), Rect2(247,271,9,15), Rect2(348,229,7,16), Rect2(407,181,6,16), Rect2(321,260,7,15)]
const LEVELS := ["ultra_easy", "very_easy", "easy", "normal"]
const MAPS := ["story_mode", "back_in_the_game", "pay_denbts", "ravioli_and_pepperoni", "console_domination"]
const YEARS := [1988, 1995, 2000, 2005, 2010]
const FUNDS := [0.25, 0.5, 0.75, 1.0, 1.1, 1.2]

var options: Dictionary = {}
var timescale := 0.75
var _room := Control.new()
var _light: TextureRect
var _fan: TextureRect
var _steam: TextureRect
var _elapsed := 0.0
var _pulse := 0.0
var _glows: Array[TextureRect] = []
var _modal: ColorRect
var _start: Button
var _mode := ""
var _audio := AudioStreamPlayer.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_audio)
	add_child(_room)
	_room.size = Vector2(1680,720)
	_room.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_room.position = size - _room.size
	_sprite(Rect2(0,0,420,180), Vector2.ZERO)
	_fan = _sprite(FAN[0], Vector2(1200,0))
	_item(Vector2(572,116), Rect2(209,181,49,89), Rect2(157,181,51,91), "EXIT_GAME", _exit, preload("res://assets/menu/exitGameDoor.wav"))
	_item(Vector2(908,144), Rect2(298,260,22,40), Rect2(382,181,24,42), "LOAD_GAME", _load_menu, preload("res://assets/menu/loadGameCalendar.wav"))
	_item(Vector2(1192,176), Rect2(259,248,38,76), Rect2(307,181,40,78), "OPEN_SETTINGS_MENU", settings_requested.emit, preload("res://assets/menu/openSettingsFileCab.wav"))
	_item(Vector2(972,360), Rect2(206,273,40,34), Rect2(259,211,42,36), "START_NEW_GAME", _new_menu, preload("res://assets/menu/newGameTyping.wav"))
	_item(Vector2(904,440), Rect2(245,308,12,14), Rect2(230,308,14,16), "CREDITS", _credits, preload("res://assets/menu/creditsPicFrame.wav"))
	_light = _sprite(Rect2(0,181,156,152), Vector2(1056,112), true)
	_steam = _sprite(STEAM[0], Vector2(1180,428))
	_sprite(Rect2(157,328,8,8), Vector2(1164,480))
	_item(Vector2(1252,576), Rect2(259,181,47,29), Rect2(157,273,48,31), "MAP_EDITOR", editor_requested.emit)


func _sprite(region: Rect2, at: Vector2, additive := false) -> TextureRect:
	var rect := TextureRect.new()
	var atlas := AtlasTexture.new()
	atlas.atlas = Sheet
	atlas.region = region
	rect.texture = atlas
	rect.scale = Vector2(4,4)
	rect.size = region.size
	rect.position = at
	rect.mouse_filter = MOUSE_FILTER_IGNORE
	if additive:
		var blend := CanvasItemMaterial.new()
		blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		rect.material = blend
	_room.add_child(rect)
	return rect


func _item(at: Vector2, normal: Rect2, outlined: Rect2, title: String, action: Callable, sound: AudioStream = null) -> void:
	var base := _sprite(normal, at)
	var hover := _sprite(outlined, at - Vector2(4,4))
	hover.hide()
	_glows.append(_sprite(outlined, at - Vector2(4,4), true))
	var hit := TextureButton.new()
	hit.position = at
	hit.size = normal.size * 4
	if title == "LOAD_GAME":
		hit.size.y = 168
	hit.tooltip_text = title
	hit.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	hit.mouse_entered.connect(hover.show)
	hit.mouse_entered.connect(base.hide)
	hit.mouse_exited.connect(hover.hide)
	hit.mouse_exited.connect(base.show)
	hit.pressed.connect(func() -> void:
		if sound:
			_audio.stream = sound
			_audio.play()
		action.call()
	)
	_room.add_child(hit)


func _process(delta: float) -> void:
	_elapsed += delta
	var fan := maxi(0, ceili(fmod(_elapsed, 1.0) * 4) - 1)
	(_fan.texture as AtlasTexture).region = FAN[fan]
	_fan.size = FAN[fan].size
	_fan.position.x = 1200 + mini(8, fan * 4)
	var steam := maxi(0, ceili(fmod(_elapsed / 1.5, 1.0) * 6) - 1)
	(_steam.texture as AtlasTexture).region = STEAM[steam]
	_steam.size = STEAM[steam].size
	_steam.position.y = 428 - [0,0,4,8,8,4][steam]
	_steam.modulate.a = minf(1, ceilf(maxf(0, 1 - _elapsed * 0.01) * 25.5) / 25.5)
	_light.modulate.a = (70 + ceilf(6 * maxf(0, sin(_elapsed))) * 10) / 255.0
	if _modal or get_viewport().gui_get_hovered_control() is BaseButton:
		_pulse = -PI / 4
	else:
		_pulse = wrapf(_pulse + delta * 2, -PI, PI)
	for glow in _glows:
		glow.modulate = Color8(204,182,157, roundi(sin(maxf(0, _pulse)) * 200))


func _exit() -> void:
	_modal = ColorRect.new()
	add_child(_modal)
	_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal.color = Color8(0,19,28,0)
	var fade := create_tween()
	fade.tween_property(_modal, "color:a", 1.0, 1.0)
	fade.tween_callback(quit_requested.emit)


func _unhandled_input(event: InputEvent) -> void:
	if _modal and _modal.has_meta("closable") and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	_modal.queue_free()
	_modal = null


func _label(parent: Control, title: String) -> Label:
	var label := Label.new()
	label.text = title
	parent.add_child(label)
	return label


func _button(parent: Control, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _dialog(title: String, extent: Vector2) -> VBoxContainer:
	_modal = ColorRect.new()
	_modal.color = Color(0,0,0,0.42)
	_modal.set_meta("closable", true)
	add_child(_modal)
	_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	_modal.add_child(panel)
	panel.custom_minimum_size = extent
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	var body := VBoxContainer.new()
	panel.add_child(body)
	var header := HBoxContainer.new()
	body.add_child(header)
	var caption := _label(header, title)
	caption.size_flags_horizontal = SIZE_EXPAND_FILL
	caption.add_theme_font_size_override("font_size", 24)
	_button(header, "×", _close)
	return body

func _choices(parent: Control, items: Array, selected: int) -> OptionButton:
	var choices := OptionButton.new()
	for item: Variant in items:
		choices.add_item(str(item))
	choices.select(selected)
	parent.add_child(choices)
	return choices


func _new_menu() -> void:
	var body := _dialog("NEW_GAME_TITLE", Vector2(700,500))
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_child(columns)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = 200
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columns.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(list)
	var detail := VBoxContainer.new()
	detail.size_flags_horizontal = SIZE_EXPAND_FILL
	columns.add_child(detail)
	var controls := HBoxContainer.new()
	body.add_child(controls)
	var difficulty := _choices(controls, ["DIFFICULTY_ULTRA_EASY", "DIFFICULTY_VERY_EASY", "DIFFICULTY_EASY", "DIFFICULTY_NORMAL"], 0)
	difficulty.custom_minimum_size.x = 200
	_start = _button(controls, "START_GAME", func() -> void:
		_close()
		new_game.emit(_mode, LEVELS[difficulty.selected], randi())
	)
	controls.move_child(_start, 0)
	_start.custom_minimum_size.x = 200
	_start.disabled = true
	timescale = 0.75
	var caption := _label(controls, tr("TIMESCALE_ADJUSTMENT").replace("SLIDER_VALUE", str(timescale)))
	var slider := HSlider.new()
	slider.size_flags_horizontal = SIZE_EXPAND_FILL
	slider.min_value = 0.4
	slider.max_value = 1.0
	slider.step = 0.01
	slider.value = timescale
	slider.tooltip_text = "TIMESCALE_ADJUSTMENT_DESCRIPTION_1"
	slider.value_changed.connect(func(value: float) -> void:
		timescale = value
		caption.text = tr("TIMESCALE_ADJUSTMENT").replace("SLIDER_VALUE", "%.2f" % timescale)
	)
	controls.add_child(slider)
	var group := ButtonGroup.new()
	for mode: Dictionary in Campaign.modes():
		var entry := _button(list, mode.title, _select_mode.bind(mode, detail))
		entry.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		entry.toggle_mode = true
		entry.button_group = group


func _select_mode(mode: Dictionary, detail: VBoxContainer) -> void:
	for child in detail.get_children():
		detail.remove_child(child)
		child.queue_free()
	options = {}
	_mode = mode.id
	_start.disabled = _mode == "freeplay"
	_label(detail, mode.title).add_theme_font_size_override("font_size", 22)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail.add_child(scroll)
	var description := _label(scroll, mode.description)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.size_flags_horizontal = SIZE_EXPAND_FILL
	if _mode != "freeplay":
		return
	options = {"fund_multiplier": 1.0, "starting_employees": true, "retire": true}
	var maps := _choices(detail, ["STORY_MODE_MAP", "BACK_IN_THE_GAME_MAP", "PAY_DENBTS_MAP", "RAVIOLI_AND_PEPPERONI_MAP", "CONSOLE_DOMINATION_MAP"], -1)
	maps.text = "SELECT_MAP"
	maps.item_selected.connect(func(index: int) -> void:
		options.map = MAPS[index]
		_start.disabled = not options.has("year")
	)
	var years := _choices(detail, YEARS, -1)
	years.text = "Select starting year"
	years.item_selected.connect(func(index: int) -> void:
		options.year = YEARS[index]
		_start.disabled = not options.has("map")
	)
	var funding := _choices(detail, ["25%", "50%", "75%", "100%", "110%", "120%"], 3)
	funding.tooltip_text = "Starting funds"
	funding.item_selected.connect(func(index: int) -> void: options.fund_multiplier = FUNDS[index])
	for field: String in ["starting_employees", "retire"]:
		var check := CheckBox.new()
		check.text = "START_WITH_EMPLOYEES" if field == "starting_employees" else "EMPLOYEES_RETIRE"
		check.button_pressed = true
		check.toggled.connect(func(enabled: bool) -> void: options[field] = enabled)
		detail.add_child(check)


func _load_menu() -> void:
	var body := _dialog("LOAD_GAME", Vector2(560,420))
	var saves: Array[String] = []
	for file in DirAccess.get_files_at("user://"):
		var path := "user://".path_join(file.trim_suffix(".bak"))
		if path.ends_with(".save") and not saves.has(path):
			saves.append(path)
	if saves.is_empty():
		_label(body, "NO_SAVEGAMES_AVAILABLE_TITLE")
		return
	saves.sort_custom(func(a: String, b: String) -> bool:
		return FileAccess.get_modified_time(a) > FileAccess.get_modified_time(b)
	)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(list)
	for path in saves:
		var row := HBoxContainer.new()
		list.add_child(row)
		var saved := path if FileAccess.file_exists(path) else path + ".bak"
		var date := Time.get_datetime_string_from_unix_time(FileAccess.get_modified_time(saved), true)
		var button := _button(row, "%s    %s UTC" % [path.get_file(), date], func() -> void:
			_close()
			load_game.emit(path)
		)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		_button(row, "DELETE_SAVEFILE", _delete_prompt.bind(path))


func _delete_prompt(path: String) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "DELETE_SAVEFILE_TITLE"
	dialog.dialog_text = tr("DELETE_SAVEFILE_DESC") + "\n" + path.get_file()
	_modal.add_child(dialog)
	dialog.canceled.connect(dialog.queue_free)
	dialog.confirmed.connect(func() -> void:
		for file: String in [path + ".bak", path]:
			if FileAccess.file_exists(file):
				var result := DirAccess.remove_absolute(file)
				if result != OK:
					var error := AcceptDialog.new()
					error.dialog_text = error_string(result)
					_modal.add_child(error)
					error.popup_centered()
					return
		_close()
		_load_menu()
	)
	dialog.popup_centered()


func _credits() -> void:
	var body := _dialog("CREDITS", Vector2(460,560))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(list)
	var credits := {
		"CREDITS_DESIGN_AND_PROGRAMMING": 'Roman "spy" Glebenkov',
		"CREDITS_ART_ASSETS": "@cpmilans\nHarveyDentMustDie\nSasa Jovanovic\nZielach\ngrisknuckle",
		"CREDITS_SOUND_ASSETS": "Xtrullor\nNavaro\nbeatscribe\nwww.freesfx.co.uk\nfreesound.org",
		"CREDITS_SOUNDTRACK": "Xtrullor",
		"CREDITS_TRANSLATION_GERMAN": "Westman",
		"CREDITS_TRANSLATION_FRENCH": "Kimitatsu",
		"CREDITS_TRANSLATION_CHINESE": "Mochongli",
		"CREDITS_SPECIAL_THANKS": 'imitatsiya\nYoyo\nKonstantin "fst3a" Shablya\nHa_ru\nTrifors\nonlIMoD\nThereIsNoSpoon',
		"CREDITS_COOL_GUY": 'Nikolay "CGNick" Valkov',
	}
	for category: String in credits:
		var row := HBoxContainer.new()
		list.add_child(row)
		_label(row, category).size_flags_horizontal = SIZE_EXPAND_FILL
		var names := _label(row, credits[category])
		names.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		names.modulate = Color("#ffdf92")
	_button(body, "CLOSE", _close)
