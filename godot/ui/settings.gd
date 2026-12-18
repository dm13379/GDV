extends Control

signal closed

const Preferences = preload("preferences.gd")
const COMMANDS := {
	"toggle_time": "Toggle time", "timeline": "Timeline menu", "expenses": "Expenditures menu",
	"property": "Studio expansion", "projects": "Projects menu", "job_seekers": "Job seekers menu",
	"employee_manage": "Management menu", "floor_up": "Floor up", "floor_down": "Floor down"
}
var prefs: Preferences
var tabs := TabContainer.new()
var draft := {}
var bindings := {}
var buttons := {}
var waiting := ""
var feedback := Label.new()

func bind(preferences: Preferences) -> void:
	prefs = preferences
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := PanelContainer.new()
	center.add_child(frame)
	var body := VBoxContainer.new()
	frame.add_child(body)
	var title := Label.new()
	title.text = "Options"
	title.add_theme_font_size_override("font_size", 20)
	body.add_child(title)
	tabs.custom_minimum_size = Vector2(460, 335)
	body.add_child(tabs)
	_video(_tab("Video"))
	_general(_tab("General"))
	_controls(_tab("Controls"))
	_audio(_tab("Audio"))
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.visible = false
	body.add_child(feedback)
	var actions := HBoxContainer.new()
	body.add_child(actions)
	var save := Button.new()
	save.text = "Apply"
	save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save.pressed.connect(_apply)
	actions.add_child(save)
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel.pressed.connect(closed.emit)
	actions.add_child(cancel)

func _tab(title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	tabs.add_child(scroll)
	tabs.set_tab_title(scroll.get_index(), tr(title))
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	return box

func _row(box: VBoxContainer, title: String, item: Control) -> void:
	var row := HBoxContainer.new()
	box.add_child(row)
	var label := Label.new()
	label.text = title
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	item.custom_minimum_size.x = 200
	row.add_child(item)

func _select(box: VBoxContainer, title: String, id: String, options: Array, values: Array, fallback: Variant) -> void:
	var choice := OptionButton.new()
	for text: String in options:
		choice.add_item(text)
	var index := values.find(prefs.config.get_value("game", id, fallback))
	if index == -1:
		index = values.find(fallback)
	choice.select(index)
	draft[id] = values[index]
	choice.item_selected.connect(func(i: int) -> void: draft[id] = values[i])
	_row(box, title, choice)

func _toggle(box: VBoxContainer, title: String, id: String, default_value: bool) -> void:
	_select(box, title, id, ["Disabled", "Enabled"], [false, true], default_value)

func _video(box: VBoxContainer) -> void:
	var screens: Array[String] = []
	for i in DisplayServer.get_screen_count():
		screens.append("%d  (%d × %d)" % [i + 1, DisplayServer.screen_get_size(i).x, DisplayServer.screen_get_size(i).y])
	if not screens.is_empty():
		_select(box, "Display", "display", screens, range(screens.size()), maxi(0, get_window().current_screen))
	var resolutions := [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900),
		Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]
	for screen in screens.size():
		var extent := DisplayServer.screen_get_size(screen)
		if extent.x > 0 and extent not in resolutions:
			resolutions.append(extent)
	var names: Array[String] = []
	for resolution: Vector2i in resolutions:
		names.append("%d × %d" % [resolution.x, resolution.y])
	_select(box, "Resolution", "resolution", names, resolutions, Vector2i(1280, 720))
	_select(box, "Screen mode", "mode", ["Windowed", "Borderless", "Fullscreen"], [0, 1, 2], 0)
	_toggle(box, "Vertical sync", "vsync", false)
	_toggle(box, "Cast shadows", "cast_shadows", true)
	_select(box, "Ambient occlusion", "ao_samples", ["Disabled", "Low", "Medium", "High"],
		[0, 7, 10, 14], 7)
	_select(box, "Lightmap size", "lightmap_size", ["Small", "Normal", "Large", "Very large", "Huge"],
		[2, 3, 4, 5, 7], 3)
	_select(box, "Weather intensity", "weather", ["100", "250", "500", "1000", "1500"],
		[100, 250, 500, 1000, 1500], 500)
	_select(box, "Pedestrian count", "pedestrian_count", ["Disabled", "25", "50", "100", "200"],
		[0, 25, 50, 100, 200], 50)

func _general(box: VBoxContainer) -> void:
	var periods := ["Disabled"]
	for minutes in range(1, 11):
		periods.append("%d min" % minutes)
	_select(box, "Autosave", "autosave", periods, range(11), 5)
	_toggle(box, "Savefile snapshot", "snapshots", true)
	_select(box, "Language", "language", ["English", "简体中文", "Deutsch", "Français", "Русский"],
		Preferences.LANGUAGES, "en")

func _controls(box: VBoxContainer) -> void:
	for id: String in COMMANDS:
		var button := Button.new()
		buttons[id] = button
		bindings[id] = prefs.config.get_value("controls", id, Preferences.KEYS[id])
		button.pressed.connect(_listen.bind(id))
		_row(box, COMMANDS[id], button)
	_refresh()

func _refresh() -> void:
	waiting = ""
	feedback.hide()
	for id: String in buttons:
		var button: Button = buttons[id]
		button.text = OS.get_keycode_string(bindings[id]) if bindings[id] else tr("None")

func _listen(id: String) -> void:
	waiting = id
	feedback.text = tr("BASE_KEY_BIND_TEXT").replace("ACTION", tr(COMMANDS[id]))
	feedback.show()

func _input(event: InputEvent) -> void:
	if waiting.is_empty() or not event is InputEventKey or not event.pressed or event.echo:
		return
	get_viewport().set_input_as_handled()
	var key: Key = event.keycode
	if key == KEY_ESCAPE:
		_refresh()
		return
	if key == KEY_BACKSPACE:
		bindings[waiting] = KEY_NONE
		_refresh()
		return
	var allowed := (key >= KEY_A and key <= KEY_Z and key not in [KEY_W, KEY_A, KEY_S, KEY_D]) or (
		key >= KEY_6 and key <= KEY_9) or key in [KEY_0, KEY_QUOTELEFT, KEY_SPACE, KEY_COMMA,
		KEY_PERIOD, KEY_PAGEUP, KEY_PAGEDOWN, KEY_ALT, KEY_CTRL, KEY_SHIFT]
	if not allowed:
		feedback.text = tr("INVALID_KEY_TO_BIND").replace("KEY", OS.get_keycode_string(key))
		return
	for id: String in bindings:
		if bindings[id] == key:
			bindings[id] = KEY_NONE
	bindings[waiting] = key
	_refresh()

func _audio(box: VBoxContainer) -> void:
	for channel: String in Preferences.VOLUMES:
		var slider := HSlider.new()
		slider.max_value = 1.0
		slider.step = 0.01
		var id := channel.to_lower()
		slider.value = prefs.config.get_value("game", id, Preferences.VOLUMES[channel])
		draft[id] = slider.value
		slider.value_changed.connect(func(value: float) -> void: draft[id] = value)
		_row(box, channel, slider)

func _apply() -> void:
	for id: String in draft:
		prefs.config.set_value("game", id, draft[id])
	for id: String in bindings:
		prefs.config.set_value("controls", id, bindings[id])
	prefs.apply()
	var result := prefs.config.save(Preferences.PATH)
	if result != OK:
		feedback.text = error_string(result)
		feedback.show()
		return
	closed.emit()
