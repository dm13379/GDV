extends Control

signal closed

const Session = preload("res://sim/session.gd")
const Employee = preload("res://sim/staff/employee.gd")
const Icons = preload("res://assets/staff/icons.gd")
const JobListings = preload("res://ui/job_listings.gd")
const Portrait = preload("res://ui/portrait.gd")
const ACTIVITY_ART := {
	"kartracing": "kart_racing", "rockclimbing": "rock_climbing",
	"gunrange": "shooting_range", "medieval_fighting": "medieval_fight"
}
enum Page { EMPLOYEES, HIRING, TEAMS, ACTIVITIES, LISTINGS }

var session: Session
var page := Page.EMPLOYEES
var tabs := TabBar.new()
var roster := ItemList.new()
var details := VBoxContainer.new()
var message := Label.new()
var scroll := ScrollContainer.new()


func bind(game: Session) -> void:
	session = game
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.04, 0.07, 0.61)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	add_child(panel)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -452
	panel.offset_right = 452
	panel.offset_top = -300
	panel.offset_bottom = 300
	var frame := VBoxContainer.new()
	panel.add_child(frame)
	var header := HBoxContainer.new()
	frame.add_child(header)
	header.add_child(tabs)
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_tab(tr("Employees"), Icons.icon("employees"))
	tabs.add_tab(tr("Hire employees"), Icons.icon("hud_hire_employees"))
	tabs.add_tab(tr("Teams"), Icons.icon("hud_employee_management"))
	tabs.add_tab(tr("Activities"), Icons.icon("activity_bowling"))
	tabs.add_tab(tr("Job listings"))
	tabs.tab_changed.connect(_change_page)
	_button(header, tr("Close"), closed.emit)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(body)
	body.add_child(roster)
	roster.custom_minimum_size.x = 365
	roster.fixed_icon_size = Vector2i(32, 32)
	roster.item_selected.connect(_show_item)
	roster.item_clicked.connect(_employee_menu)
	body.add_child(scroll)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(details)
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(message)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.modulate = Color("ffc06e")
	_refresh()


func _button(parent: Control, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _label(title: String, heading := false) -> void:
	var label := Label.new()
	label.text = title
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if heading:
		label.add_theme_font_size_override("font_size", 22)
		label.modulate = Color("94d9ff")
	details.add_child(label)


func _change_page(index: int) -> void:
	page = index as Page
	if page == Page.HIRING:
		session.dispatch("employeeCirculation.EVENTS.OPENED_MENU")
	message.text = ""
	_refresh()


func _employee_menu(index: int, _at: Vector2, _button_index: int) -> void:
	if page != Page.EMPLOYEES:
		return
	var person: Employee = session.staff.employees[roster.get_item_metadata(index)]
	var menu := PopupMenu.new()
	add_child(menu)
	menu.add_item(tr("More info"), 0)
	if not person.player:
		menu.add_item(tr("Talk"), 1)
	menu.id_pressed.connect(func(choice: int) -> void:
		if choice == 0:
			_show_item(index)
			session.dispatch("developer.EVENTS.INFO_MENU_OPENED")
		else:
			_talk(person))
	menu.popup_hide.connect(menu.queue_free)
	menu.popup(Rect2i(Vector2i(get_viewport().get_mouse_position()), Vector2i.ZERO))
	session.dispatch("developer.EVENTS.COMBOBOX_FILLED")


func _refresh(selected: Variant = null) -> void:
	roster.clear()
	roster.visible = page != Page.LISTINGS
	var staff := session.staff
	match page:
		Page.LISTINGS:
			_clear_details()
			var listings := JobListings.new()
			listings.size_flags_vertical = Control.SIZE_EXPAND_FILL
			details.add_child(listings)
			listings.bind(session)
			return
		Page.EMPLOYEES, Page.HIRING:
			var pool: Dictionary = staff.employees if page == Page.EMPLOYEES else staff.candidates
			for person: Employee in pool.values():
				var key := "role_" + person.role
				var text := person.full_name + "   ·   $" + str(person.salary)
				if page == Page.HIRING and person.id in staff.offers:
					text += "   ✓"
				if page == Page.EMPLOYEES and person.id in staff.dialogue.pending:
					text = "!   " + text
					if selected == null:
						selected = person.id
				_add(text, key if key in Icons.REGIONS else "employee", person.id)
		Page.TEAMS:
			for id: int in staff.teams:
				_add(staff.teams[id], "employees", id)
			_add(tr("Create team"), "employee", null)
		Page.ACTIVITIES:
			for key: String in staff.activities.CATALOG:
				var activity: Dictionary = staff.activities.CATALOG[key]
				var art: String = "activity_" + str(ACTIVITY_ART.get(key, key))
				_add(tr(activity.name), art, key)
	if roster.item_count == 0:
		_clear_details()
		_label(tr("No candidates available."))
		return
	var index := 0
	for i in roster.item_count:
		if selected != null and roster.get_item_metadata(i) == selected:
			index = i
			break
	roster.select(index)
	roster.ensure_current_is_visible()
	_show_item(index)


func _add(title: String, icon: String, id: Variant) -> void:
	var item := roster.add_item(title, Icons.icon(icon) if icon in Icons.REGIONS else null)
	roster.set_item_metadata(item, id)


func _clear_details() -> void:
	for node in details.get_children():
		details.remove_child(node)
		node.queue_free()
	scroll.scroll_vertical = 0


func _show_item(index: int) -> void:
	_clear_details()
	var id: Variant = roster.get_item_metadata(index)
	match page:
		Page.EMPLOYEES:
			_person(session.staff.employees[id])
		Page.HIRING:
			_person(session.staff.candidates[id])
		Page.TEAMS:
			_team(id)
		Page.ACTIVITIES:
			_activity(id)


func _apply(action: Callable, selected: Variant) -> void:
	var success: bool = action.call()
	message.text = "" if success else tr("Action unavailable")
	_refresh(selected)


func _person(person: Employee) -> void:
	var staff := session.staff
	var id := person.id
	var header := HBoxContainer.new()
	details.add_child(header)
	var portrait := Portrait.new()
	portrait.custom_minimum_size = Vector2(80, 108)
	header.add_child(portrait)
	portrait.configure(person.female, person.appearance)
	var summary := Label.new()
	summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.text = person.full_name + "  ·  " + tr(person.role.capitalize()) + "\n"
	summary.text += tr("Level %d    Salary $%d    Drive %d%%") % [person.level, person.salary, person.drive]
	header.add_child(summary)
	if page == Page.HIRING:
		if id in staff.offers:
			_button(details, tr("Revoke job offer"), _apply.bind(staff.withdraw.bind(id), id))
		else:
			_button(details, tr("Send job offer"), _apply.bind(staff.hire.bind(id), id))
	else:
		var row := HBoxContainer.new()
		details.add_child(row)
		var team := OptionButton.new()
		row.add_child(team)
		team.tooltip_text = tr("Team")
		for team_id: int in staff.teams:
			team.add_item(staff.teams[team_id], team_id)
		team.select(team.get_item_index(person.team))
		team.item_selected.connect(func(i: int) -> void:
			_apply(staff.assign_team.bind(id, team.get_item_id(i)), id))
		var desk := OptionButton.new()
		row.add_child(desk)
		desk.add_item(tr("No workplace"))
		for i in session.office.desk_positions().size():
			desk.add_item(tr("Workplace %d") % (i + 1))
		desk.select(person.desk + 1)
		desk.item_selected.connect(func(i: int) -> void:
			_apply(staff.assign_desk.bind(id, i - 1), id))
		if not person.player:
			_button(row, tr("Talk"), _talk.bind(person))
			if id in staff.dialogue.pending:
				_button(details, tr("Respond to request"), _talk.bind(person))
		if id in staff.training:
			var training: Dictionary = staff.training[id]
			_label(tr("Practice %s  ·  %d remaining") % [training.skill, training.remaining])
	_label(tr("Attributes") + "   ·   " + tr("Points: %d") % person.attribute_points, true)
	var attributes := HBoxContainer.new()
	details.add_child(attributes)
	for key: String in person.attributes:
		var title := "%s %d" % [tr(key.capitalize()), person.attributes[key]]
		var stat := _button(attributes, title, _apply.bind(person.increase_attribute.bind(key), id))
		stat.disabled = page == Page.HIRING or person.attribute_points == 0
	_label(tr("Skills"), true)
	for skill: String in person.skills:
		var line := HBoxContainer.new()
		details.add_child(line)
		var name_label := Label.new()
		name_label.text = "%s   %d" % [tr(skill.capitalize()), person.skills[skill]]
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_label)
		if page == Page.EMPLOYEES:
			var practice := _button(line, tr("Practice"), _apply.bind(staff.practice.bind(id, skill), id))
			practice.disabled = id in staff.training
	if not person.interests.is_empty():
		_label(tr("Interests"), true)
		_label(", ".join(person.interests))
	if not person.knowledge.is_empty():
		_label(tr("Knowledge"), true)
		for topic: String in person.knowledge:
			_label("%s   %d" % [tr(topic.capitalize()), person.knowledge[topic]])


func _talk(person: Employee) -> void:
	_clear_details()
	var dialogue := session.staff.dialogue
	var id := person.id
	_label(person.full_name, true)
	match dialogue.pending.get(id, ""):
		"raise":
			_label(tr("I'd like to ask for a raise in pay to $%d up from my $%d.") % [person.new_salary(), person.salary])
			_response_options(id)
		"vacation":
			_label(tr("I'd like to have a 2 week vacation, and I'll go on vacation in 2 weeks."))
			_response_options(id)
		"leave":
			_label(tr("Hey boss, I'm leaving the studio."))
			var reason: String = dialogue.reasons[id]
			match reason:
				"frustration":
					_label(tr("No, this has gone on for too long. I wouldn't be saying this if I hadn't made up my mind already."))
				"unpaid":
					_label(tr("I haven't been paid."))
				"drive":
					_label(tr("I'm just tired of working on games and I want to try some new things, you know?"))
			if reason != "frustration":
				_button(details, tr("Are you sure you want to leave? [CONVINCE TO STAY]"), _apply.bind(dialogue.respond.bind(id, false), id))
			_button(details, tr("It's a shame you're leaving."), _apply.bind(dialogue.respond.bind(id, true), null))
		_:
			_label(tr("What's up, boss?"))
			var info: Dictionary = dialogue.inquire(id)
			_button(details, tr("Is there anything I can do to improve your working conditions?"), _inquire.bind(person, info))
			if person.new_salary() > person.salary:
				_button(details, tr("I'm raising your salary to $%d up from $%d.") % [person.new_salary(), person.salary], _apply.bind(dialogue.offer_raise.bind(id), id))
			if info.vacation:
				_button(details, tr("In 2 weeks, sure. [APPROVE VACATION]"), _apply.bind(dialogue.offer_vacation.bind(id), id))
			_button(details, tr("[FIRE EMPLOYEE]"), _confirm_fire.bind(person))
	_button(details, tr("That's all."), _refresh.bind(id))


func _response_options(id: int) -> void:
	var dialogue := session.staff.dialogue
	_button(details, tr("Approve"), _apply.bind(dialogue.respond.bind(id, true), id))
	_button(details, tr("Always approve"), _apply.bind(dialogue.respond.bind(id, true, true), id))
	_button(details, tr("Decline"), _apply.bind(dialogue.respond.bind(id, false), id))


func _inquire(person: Employee, info: Dictionary) -> void:
	_clear_details()
	_label(person.full_name, true)
	_label(tr("Frustration: %.1f") % info.frustration)
	var staff := session.staff
	if info.suggestions.is_empty():
		_label(tr("Can't think of anything, everything is fine as far as I'm concerned."))
	if "room" in info.suggestions:
		_label(tr("There are too many people in the room where I work, I can't concentrate properly and it affects my work efficiency."))
	if "inter_office" in info.suggestions:
		_label(tr("The team I'm part of has its members scattered across multiple buildings, this makes communication an issue. If we were all in one office, then we'd be more efficient at our jobs."))
	if "activity" in info.suggestions:
		_label(tr("This is a bit irrelevant to your question, but I think if we could go somewhere as a team it would be refreshing and could help with motivation."))
		_button(details, tr("Activities"), func() -> void: tabs.current_tab = Page.ACTIVITIES)
	if "manager" in info.suggestions:
		_label(tr("I'm fairly sure that if someone managed our team, we would work faster."))
		if person.role == "manager":
			_button(details, tr("Alright, you'll be managing the team, then."), _apply.bind(staff.management.assign.bind(staff, person.team, person.id), person.id))
	_button(details, tr("Alright, thanks for your input."), _talk.bind(person))


func _confirm_fire(person: Employee) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.dialog_text = tr("Fire %s?") % person.full_name
	add_child(dialog)
	dialog.confirmed.connect(_apply.bind(session.staff.fire.bind(person.id), null))
	dialog.visibility_changed.connect(func() -> void:
		if not dialog.visible:
			dialog.queue_free())
	dialog.popup_centered()


func _team(id: Variant) -> void:
	var staff := session.staff
	var field := LineEdit.new()
	field.placeholder_text = tr("Enter team name")
	details.add_child(field)
	if id == null:
		_button(details, tr("Create team"), func() -> void:
			var new_id: int = staff.create_team(field.text)
			message.text = "" if new_id in staff.teams else tr("Invalid team name")
			_refresh(new_id))
		return
	field.text = staff.teams[id]
	_button(details, tr("Rename"), func() -> void:
		_apply(staff.rename_team.bind(id, field.text), id))
	_button(details, tr("Dismantle team"), _apply.bind(staff.disband.bind(id), null))
	_label(tr("Manager"), true)
	var management := staff.management
	var managers := OptionButton.new()
	details.add_child(managers)
	managers.add_item(tr("Unassigned"), 0)
	for manager: Employee in staff.employees.values():
		if manager.role == "manager":
			var load_count: int = management.load_count(staff, manager.id)
			var capacity: int = management.capacity(staff, manager.id)
			managers.add_item("%s   ·   %d/%d" % [manager.full_name, load_count, capacity], manager.id)
	managers.select(managers.get_item_index(management.assignments.get(id, 0)))
	managers.item_selected.connect(func(i: int) -> void:
		_apply(management.assign.bind(staff, id, managers.get_item_id(i)), id))
	_label(tr("Team members"), true)
	for person: Employee in staff.employees.values():
		if person.team == id:
			_label(person.full_name + "   ·   " + tr(person.role.capitalize()))
		else:
			_button(details, "+  " + person.full_name, _apply.bind(staff.assign_team.bind(person.id, id), id))


func _activity(key: String) -> void:
	var activities := session.staff.activities
	var info: Dictionary = activities.CATALOG[key]
	_label(tr(info.name), true)
	_label(tr("$%d per person    Rating %d") % [info.price, info.rating])
	if info.minimum > 0:
		_label(tr("Requires at least %d people to be enjoyable.") % info.minimum)
	if activities.scheduled.is_empty():
		_button(details, tr("Schedule"), _apply.bind(session.schedule_activity.bind(key), key))
	else:
		var next: Dictionary = activities.scheduled
		_label(tr("Scheduled") + "   ·   " + tr(activities.CATALOG[next.id].name), true)
		for id: int in next.participants:
			if id in session.staff.employees:
				_label(session.staff.employees[id].full_name)
	if not activities.result.is_empty():
		var result: Dictionary = activities.result
		_label(tr("Last activity") + "   ·   " + tr(activities.CATALOG[result.id].name), true)
		_label(tr("Average drive change: %d") % result.average_drive)
