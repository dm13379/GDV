extends Control

signal closed

const Session := preload("res://sim/session.gd")
const SaveHistory := preload("save_history.gd")
const Calendar := preload("res://sim/calendar.gd")
const Events := preload("events.gd")
const Contracts := preload("res://sim/business/contracts.gd")

var _game: Session
var _columns := HBoxContainer.new()


func bind(session: Session, _history: SaveHistory) -> void:
	_game = session
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.add_child(_columns)
	_columns.add_theme_constant_override("separation", 5)
	var panel := _panel("TIMELINE_TITLE", 300)
	var goals := session.annual_goals
	if goals.active:
		_heading(panel, "YEARLY_GOAL")
		var detail := Label.new()
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail.text = goals.text()
		panel.add_child(detail)
		var track := CheckBox.new()
		track.text = "TRACK"
		track.button_pressed = goals.tracking
		track.toggled.connect(func(value: bool) -> void: goals.tracking = value)
		panel.add_child(track)
	_heading(panel, "CONTRACT_WORK")
	var list := _scroll(panel)
	var contracts := session.business.contracts
	var current := contracts.projects.keys()
	var first: String = contracts.offer.get("project_id", "")
	if current.has(first):
		current.erase(first)
		current.push_front(first)
	if not current.is_empty():
		_heading(list, "CURRENT_CONTRACTS")
	for id: String in current:
		_contract(list, id, contracts.projects[id])
	_heading(list, "PAST_CONTRACTS")
	var previous := contracts.history.keys()
	previous.reverse()
	for id: String in previous:
		_contract(list, id, contracts.history[id])
	if session.clock.year >= 1998:
		var awards := Events.new()
		_scroll(_panel("GAME_AWARDS", 400)).add_child(awards)
		awards.bind(session, true)


func _panel(title: String, width: int) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(width, 500)
	_columns.add_child(panel)
	var content := VBoxContainer.new()
	panel.add_child(content)
	var header := HBoxContainer.new()
	content.add_child(header)
	_heading(header, title)
	var close := Button.new()
	close.text = "×"
	close.pressed.connect(closed.emit)
	header.add_child(close)
	return content


func _heading(parent: Control, title: String) -> void:
	var label := Label.new()
	label.text = title
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 22)
	label.modulate = Color("#ffcd75")
	parent.add_child(label)


func _scroll(parent: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(list)
	return list


func _contract(parent: Control, id: String, job: Dictionary) -> void:
	var current := not _game.development.released.has(int(id))
	var game: Dictionary = _game.development.active if current else _game.development.released[int(id)]
	var deadline := Calendar.new()
	deadline.set_time(job.deadline)
	var show_milestone: bool = current and not job.done
	var text := tr("CONTRACT_WORK_CONTRACTOR_INFO" if show_milestone else "CONTRACT_WORK_CONTRACTOR_INFO_COMPLETED")
	text = text.replace("CONTRACTOR", Contracts.PUBLISHERS[job.publisher].name)
	text = text.replace("YEAR", str(deadline.year)).replace("MONTH", str(deadline.month))
	if show_milestone:
		var target := Calendar.new()
		target.set_time(job.due)
		text = text.replace("COMPLETION", str(roundi(job.milestone * 100)))
		text = text.replace("MILESTONEY", str(target.year)).replace("MILESTONEM", str(target.month))
	var entry := Button.new()
	entry.text = tr("CONTRACT_WORK_PROJECT_NAME").replace("PROJECT", game.name) + "\n" + text
	entry.alignment = HORIZONTAL_ALIGNMENT_LEFT
	entry.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	entry.add_theme_font_size_override("font_size", 16)
	var lines: PackedStringArray = [tr("CONTRACT_FINANCES_AND_PAYMENTS_INFO")]
	lines.append(tr("CONTRACT_TOTAL_PAYMENTS").replace("PAYMENTS", "$%d" % job.paid))
	lines.append(tr("CONTRACT_ADVANCE_PAYMENT").replace("PAYMENT", "$%d" % job.instant))
	lines.append(tr("CONTRACT_COPY_PRICE").replace("PRICE", "%.2f" % game.price))
	lines.append(tr("CONTRACT_SALES").replace("SALES", "$%d" % job.sales))
	lines.append(tr("CONTRACT_YOUR_SHARE").replace("SHARE", "$%d" % job.payout))
	if job.has("target"):
		lines.append(tr("CONTRACT_DESIRED_RATING").replace("MINIMUM", str(job.target)).replace("MAXIMUM", "10"))
	if not current:
		lines.append(tr("CONTRACT_AVERAGE_RATING").replace("CURRENT", str(job.rating)).replace("MAXIMUM", "10"))
	entry.tooltip_text = "\n".join(lines)
	entry.pressed.connect(func() -> void:
		var info := AcceptDialog.new()
		info.title = tr("CONTRACT_INFO")
		info.dialog_text = entry.text + "\n\n" + entry.tooltip_text
		add_child(info)
		info.confirmed.connect(info.queue_free)
		info.canceled.connect(info.queue_free)
		info.popup_centered()
	)
	parent.add_child(entry)
	var progress := ProgressBar.new()
	progress.value = 100.0 * game.finished_work / game.required_work if current else 100.0
	parent.add_child(progress)
