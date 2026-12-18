extends VBoxContainer

const Session = preload("res://sim/session.gd")
const Recruitment = preload("res://sim/staff/recruitment.gd")

var session: Session
var role := OptionButton.new()
var level := SpinBox.new()
var budget := SpinBox.new()
var interests: Array[OptionButton] = []
var team := OptionButton.new()
var publish := Button.new()
var status := Label.new()
var listings := VBoxContainer.new()
var confirmation := ConfirmationDialog.new()
var action: Callable


func bind(game: Session) -> void:
	session = game
	add_child(confirmation)
	confirmation.confirmed.connect(func() -> void: action.call())
	var criteria := HBoxContainer.new()
	add_child(criteria)
	_options(criteria, role, tr("Select role"), Recruitment.ROLES)
	_number(criteria, level, tr("Desired level"), 1, 10)
	_number(criteria, budget, tr("Expenditures: $"), 100, 50000)
	var filters := HBoxContainer.new()
	add_child(filters)
	for slot in 2:
		var selector := OptionButton.new()
		_options(filters, selector, tr("Interest %d") % (slot + 1), Recruitment.INTERESTS)
		interests.append(selector)
	filters.add_child(publish)
	publish.text = tr("List job offer")
	publish.pressed.connect(_check_workplaces.bind(_post))
	status.modulate = Color("ffc06e")
	add_child(status)
	var heading := HBoxContainer.new()
	add_child(heading)
	_text(heading, tr("Job listings"))
	heading.add_child(team)
	for id: int in session.staff.teams:
		team.add_item(tr("Team: %s") % session.staff.teams[id], id)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	listings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(listings)
	_refresh()


func _options(row: HBoxContainer, selector: OptionButton, title: String, choices: Array) -> void:
	row.add_child(selector)
	selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	selector.add_item(title)
	for key: String in choices:
		selector.add_item(tr(key.capitalize()))
		selector.set_item_metadata(selector.item_count - 1, key)
	selector.item_selected.connect(_evaluate.unbind(1))


func _number(row: HBoxContainer, field: SpinBox, title: String, low: int, high: int) -> void:
	field.prefix = title
	field.min_value = low
	field.max_value = high
	field.value = low
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(field)
	field.value_changed.connect(_evaluate.unbind(1))


func _selected_interests() -> Array[String]:
	var result: Array[String] = []
	for box in interests:
		if box.selected > 0:
			result.append(box.get_selected_metadata())
	return result


func _evaluate() -> void:
	var search := session.staff.recruitment
	var filters := _selected_interests()
	publish.disabled = true
	if role.selected == 0:
		status.text = tr("You have not selected a role")
	elif search.listings.has(role.get_selected_metadata()):
		status.text = tr("You already have a job offer listing for this role.")
	elif budget.value > session.finance.funds:
		status.text = tr("You are lacking $%d") % ceili(budget.value - session.finance.funds)
	elif filters.size() == 2 and filters[0] == filters[1]:
		status.text = tr("Choose different interests.")
	else:
		publish.disabled = false
		status.text = tr("Candidate chance: %.1f%%") % search.chance(int(level.value), int(budget.value), filters)


func _confirm(question: String, callback: Callable) -> void:
	action = callback
	confirmation.dialog_text = question
	confirmation.popup_centered()


func _check_workplaces(callback: Callable, count: int = 1) -> void:
	var free: int = session.office.workstations().size()
	for employee in session.staff.employees.values():
		if employee.desk >= 0:
			free -= 1
	if free < count:
		_confirm(tr("You do not have enough free workplaces. Continue?"), callback)
	elif free < count + session.staff.offers.size():
		_confirm(tr("The job offers you sent out could use up all available workplaces. Continue?"), callback)
	else:
		callback.call()


func _post() -> void:
	if not session.start_listing(role.get_selected_metadata(), int(level.value), int(budget.value), _selected_interests()):
		status.text = tr("Could not list this job offer.")
		return
	role.select(0)
	level.value = level.min_value
	budget.value = budget.min_value
	for box in interests:
		box.select(0)
	_refresh()


func _refresh() -> void:
	for child in listings.get_children():
		listings.remove_child(child)
		child.queue_free()
	_evaluate()
	var search := session.staff.recruitment
	if not search.pending.is_empty():
		var row := _line(tr("Final candidates"))
		_button(row, tr("Accept all"), _check_workplaces.bind(_decide.bind(search.pending.keys(), true), search.pending.size()))
		_button(row, tr("Refuse all"), _confirm.bind(tr("Dismiss all remaining candidates?"), _decide.bind(search.pending.keys(), false)))
		_candidates(search.pending)
	if search.listings.is_empty():
		_line(tr("No active listings"))
	for key: String in search.listings:
		var listing: Dictionary = search.listings[key]
		var row := _line(tr("%s  ·  Level %d  ·  $%d  ·  %d days left  ·  %d candidates") % [
			tr(key.capitalize()), listing.level, listing.budget, listing.days_left, listing.candidates.size()])
		_button(row, tr("Remove job listing..."), _confirm.bind(
			tr("Cancelling searches will not reimburse the money you've spent on them. Continue?"), _cancel.bind(key)))
		_candidates(listing.candidates)


func _line(title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	listings.add_child(row)
	_text(row, title)
	return row


func _text(row: HBoxContainer, title: String) -> void:
	var label := Label.new()
	label.text = title
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(label)


func _button(row: HBoxContainer, title: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.pressed.connect(callback)
	row.add_child(button)


func _candidates(pool: Dictionary) -> void:
	for id: int in pool:
		var person: Dictionary = pool[id]
		var row := _line(tr("%s  ·  %s  ·  Level %d  ·  $%d\n%s") % [
			person.full_name, tr(str(person.role).capitalize()), person.level, person.salary, ", ".join(person.interests)])
		_button(row, tr("Accept candidate"), _check_workplaces.bind(_decide.bind([id], true)))
		_button(row, tr("Refuse candidate"), _decide.bind([id], false))


func _cancel(key: String) -> void:
	session.staff.recruitment.cancel_listing(key)
	_refresh()


func _decide(ids: Array, accept: bool) -> void:
	var staff := session.staff
	var failed := false
	for id: int in ids:
		if not accept:
			staff.recruitment.remove_candidate(id)
		elif not staff.accept_listing(id):
			failed = true
		elif team.selected >= 0:
			staff.assign_team(id, team.get_selected_id())
	_refresh()
	if failed:
		status.text = tr("Could not hire all selected candidates.")
