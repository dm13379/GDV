extends Control

signal closed

const Session = preload("res://sim/session.gd")

var choices := VBoxContainer.new()


func bind(session: Session) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.04, 0.07, 0.61)
	var frame := PanelContainer.new()
	add_child(frame)
	frame.set_anchors_preset(Control.PRESET_CENTER)
	frame.offset_left = -235
	frame.offset_top = -220
	frame.offset_right = 235
	frame.offset_bottom = 220
	var body := VBoxContainer.new()
	frame.add_child(body)
	var bar := HBoxContainer.new()
	body.add_child(bar)
	var title := Label.new()
	title.text = tr("Office Preferences")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(title)
	var close := Button.new()
	close.text = "×"
	close.tooltip_text = tr("Close")
	close.pressed.connect(closed.emit)
	bar.add_child(close)
	var scroller := ScrollContainer.new()
	scroller.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroller)
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choices.add_theme_constant_override("separation", 3)
	scroller.add_child(choices)

	var staff := session.staff
	var prefs := session.preferences
	_choice(tr("Auto-approve raise requests"), tr("Approve pay increases automatically when employees ask for a raise."),
		staff.dialogue.auto_raise, func(on: bool) -> void: staff.dialogue.auto_raise = on)
	_choice(tr("Auto-approve vacation requests"), tr("Approve vacation requests automatically when employees lose Drive."),
		staff.dialogue.auto_vacation, func(on: bool) -> void: staff.dialogue.auto_vacation = on)
	_choice(tr("Auto-spend attribute points"), tr("Invest new attribute points in the most important attributes for each role."),
		staff.auto_spend, func(on: bool) -> void: staff.auto_spend = on)
	_choice(tr("Auto-approve team-building activities"), tr("Approve activities organized by your employees."),
		prefs.get("auto_activity", false), func(on: bool) -> void: prefs.auto_activity = on)
	_choice(tr("Auto-practice every week"), tr("Assign practice tasks to idle employees each week. Practicing drains Drive."),
		staff.auto_practice, func(on: bool) -> void: staff.auto_practice = on)
	_choice(tr("Auto-assign managers to interviews"), tr("Assign a manager to handle an interview whenever possible."),
		prefs.get("auto_manager", false), func(on: bool) -> void: prefs.auto_manager = on)
	_choice(tr("Always hype interviews"), tr("Automatically assigned managers will hype up the game after interviews, raising expectations."),
		prefs.get("always_hype", false), func(on: bool) -> void: prefs.always_hype = on)
	_choice(tr("Quietly notify of new engines"), tr("Suppress popups when a new engine introduces a notable feature."),
		prefs.get("quiet_engines", false), func(on: bool) -> void: prefs.quiet_engines = on)
	_choice(tr("Stop time upon finishing a game"), tr("Pause time when a team finishes working on a game project."),
		prefs.get("stop_time_on_game_finish", false), func(on: bool) -> void: prefs.stop_time_on_game_finish = on)
	_choice(tr("Skip employee retire dialogues"), tr("Use an event notification when an employee retires."),
		prefs.get("skip_retire", false), func(on: bool) -> void: prefs.skip_retire = on)


func _choice(title: String, description: String, enabled: bool, update: Callable) -> void:
	var option := CheckBox.new()
	option.text = title
	option.tooltip_text = description
	option.custom_minimum_size.y = 32
	option.button_pressed = enabled
	option.toggled.connect(update)
	choices.add_child(option)
