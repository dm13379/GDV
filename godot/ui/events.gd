extends VBoxContainer

signal changed

const Session = preload("res://sim/session.gd")
const Awards = preload("res://sim/business/awards.gd")
const Contracts = preload("res://sim/business/contracts.gd")
const Expo = preload("res://sim/business/expo.gd")
const Press = preload("res://sim/business/press.gd")

var session: Session
var tabs := TabBar.new()
var body := VBoxContainer.new()
var status := Label.new()


func bind(game: Session) -> void:
	session = game
	add_child(tabs)
	for caption: String in ["Contracts", "Game conventions", "Game awards", "Interviews"]:
		tabs.add_tab(tr(caption))
	add_child(status)
	add_child(body)
	tabs.tab_changed.connect(_refresh)
	_refresh(0)


func _refresh(page: int) -> void:
	for node: Node in body.get_children():
		body.remove_child(node)
		node.queue_free()
	status.text = ""
	match page:
		0: _contracts()
		1: _conventions()
		2: _awards()
		3: _interviews()


func _row() -> HBoxContainer:
	var box := HBoxContainer.new()
	body.add_child(box)
	return box


func _label(caption: String) -> void:
	var line := Label.new()
	line.text = caption
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(line)


func _action(parent: Control, caption: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.pressed.connect(func() -> void:
		var result: Variant = callback.call()
		if result is bool and not result:
			status.text = tr("Action unavailable")
			return
		session.business.flush_events()
		_refresh(tabs.current_tab)
		changed.emit()
	)
	parent.add_child(button)
	return button


func _contracts() -> void:
	var domain := session.business
	var contracts := domain.contracts
	var offer: Dictionary = contracts.offer
	if offer.is_empty():
		_label(tr("No contract offers"))
	else:
		_label("%s · %s × %.1f · $%d · %s %.1f" % [offer.name, tr(offer.genre), offer.scale, offer.price, tr("Target rating"), offer.target])
		_label("%s $%d   %s $%d   %s %.1f%%   %s %d" % [tr("Advance"), offer.instant, tr("Monthly"), offer.monthly, tr("Share"), offer.share * 100, tr("Deadline"), offer.deadline])
		if offer.state == "offered":
			var row := _row()
			_action(row, tr("Accept"), domain.respond_contract.bind(true))
			_action(row, tr("Decline"), domain.respond_contract.bind(false))
		elif offer.state == "accepted":
			_label("%s %d" % [tr("Weeks left"), offer.weeks])
		else:
			_label(tr(offer.state))
	var refuse := CheckBox.new()
	refuse.text = tr("Refuse all contract offers")
	refuse.button_pressed = contracts.refuse_all
	refuse.toggled.connect(func(value: bool) -> void: contracts.refuse_all = value)
	body.add_child(refuse)
	body.add_child(HSeparator.new())
	var project: Dictionary = session.development.active
	if project.is_empty():
		_label(tr("No game in development"))
		return
	var key := str(project.id)
	_label("%s · %s" % [tr("Publishing"), project.name])
	if contracts.projects.has(key):
		_action(body, tr("Cancel contract"), contracts.cancel.bind(key))
	elif contracts.publishing.has(key):
		var request: Dictionary = contracts.publishing[key]
		_label("%s · %s" % [Contracts.PUBLISHERS[request.publisher].name, tr(request.state)])
		if request.state == "offered":
			_label("%s %.1f%%   %s %d" % [tr("Share"), request.share * 100, tr("Deadline"), request.deadline])
			var row := _row()
			_action(row, tr("Accept"), domain.respond_publishing.bind(project.id, true))
			_action(row, tr("Decline"), domain.respond_publishing.bind(project.id, false))
	else:
		for publisher: String in Contracts.PUBLISHERS:
			_action(body, Contracts.PUBLISHERS[publisher].name, domain.request_publishing.bind(project.id, publisher))


func _choices(items: Dictionary, selected: Array) -> ItemList:
	var list := ItemList.new()
	list.custom_minimum_size = Vector2(260, 110)
	list.select_mode = ItemList.SELECT_MULTI
	list.allow_reselect = true
	for id: int in items:
		var index := list.add_item(items[id])
		list.set_item_metadata(index, id)
		if id in selected:
			list.select(index, false)
	return list


func _selection(list: ItemList) -> Array[int]:
	var ids: Array[int] = []
	for index: int in list.get_selected_items():
		ids.append(list.get_item_metadata(index))
	return ids


func _conventions() -> void:
	var expo := session.business.expo
	var clock := session.clock
	var available := expo.available(clock.year, clock.month)
	if available.is_empty():
		_label(tr("No conventions available"))
	for id: String in available:
		var show: Dictionary = Expo.EXHIBITIONS[id]
		_label("%s · %s %d" % [show.name, tr("Month"), show.month])
		if expo.results.has(id):
			var result: Dictionary = expo.results[id]
			_label("%s %d   %s %d" % [tr("Visitors"), result.visitors, tr("Attracted"), result.attracted])
		var booking: Dictionary = expo.bookings.get(id, {})
		if not booking.is_empty():
			_action(body, "%s · $%d" % [tr("Cancel booking"), booking.paid], session.business.cancel_expo.bind(id))
		if expo.can_book(id, clock.year, clock.month, clock.time):
			_booking(id, show, booking)
		body.add_child(HSeparator.new())


func _booking(id: String, show: Dictionary, booking: Dictionary) -> void:
	var titles: Dictionary = {}
	var project: Dictionary = session.development.active
	if not project.is_empty():
		titles[project.id] = project.name
	for release: Dictionary in session.development.released.values():
		titles[release.id] = release.name
	if titles.is_empty():
		_label(tr("No games to present"))
		return
	var people: Dictionary = {}
	for person_id: int in session.staff.employees:
		if not session.staff.absent.has(person_id):
			people[person_id] = session.staff.employees[person_id].full_name
	var expo := session.business.expo
	for other: String in expo.bookings:
		if other != id:
			for person_id: int in expo.bookings[other].employees:
				people.erase(person_id)
	_label(tr("Select games and employees") + " · Ctrl")
	var lists := _row()
	var games := _choices(titles, booking.get("games", []))
	var employees := _choices(people, booking.get("employees", []))
	lists.add_child(games)
	lists.add_child(employees)
	var buttons := _row()
	for index: int in show.booths.size():
		var booth: Dictionary = show.booths[index]
		var button := _action(buttons, "", func() -> bool:
			return session.business.book_expo(id, index + 1, _selection(games), _selection(employees))
		)
		var update := func(_item: int, _selected: bool) -> void:
			var own := employees.get_selected_items().size()
			var count := games.get_selected_items().size()
			button.disabled = own > booth.staff or count == 0 or count > booth.games
			button.text = "%s · %d/%d · $%d" % [tr(["Small booth", "Medium booth", "Large booth"][index]), booth.games, booth.staff, expo.fee(id, index + 1, mini(own, booth.staff))]
			button.tooltip_text = "%s / %s" % [tr("Games"), tr("Employees")]
		games.multi_selected.connect(update)
		employees.multi_selected.connect(update)
		update.call(0, false)


func _awards() -> void:
	var awards := session.business.awards
	if awards.can_register():
		var speech: Array[LineEdit] = []
		for index: int in Awards.DEFAULT_SPEECH.size():
			var line := LineEdit.new()
			line.max_length = Awards.LIMITS[index]
			line.text = tr(Awards.DEFAULT_SPEECH[index])
			body.add_child(line)
			speech.append(line)
		for game: Dictionary in session.development.released.values():
			_action(body, "%s · %s" % [tr("Register"), game.name], func() -> bool:
				return session.business.register_awards(game.id, [speech[0].text, speech[1].text, speech[2].text])
			)
	elif not awards.player_game.is_empty():
		_label("%s · %s" % [tr("Nominated"), awards.player_game.name])
	else:
		_label(tr("Registration opens in September") + " · 1998+")
	for result: Dictionary in awards.history:
		_label("%d · %s · %s" % [result.year, tr("Game of the Year"), result.goty.name])
		for genre: String in result.categories:
			_label("%s · %s" % [tr(genre), result.categories[genre].name])


func _interviews() -> void:
	var press := session.business.press
	var question: Dictionary = press.question()
	if not question.is_empty():
		_label(question.text)
		for index: int in question.answers.size():
			_action(body, question.answers[index], press.answer.bind(index, session.rng))
		return
	var project: Dictionary = session.development.active
	for index: int in press.offers.size():
		var offer: Dictionary = press.offers[index]
		var target: Dictionary = project if str(project.get("id")) == str(offer.project_id) else session.development.released.get(int(offer.project_id), {})
		_label(Press.MEDIA[offer.reviewer].name)
		var row := _row()
		if not target.is_empty():
			_action(row, tr("Start interview"), press.begin.bind(index, target, session.rng))
			if press.can_play:
				_action(row, tr("Hands-on"), press.begin.bind(index, target, session.rng, true))
		_action(row, tr("Decline"), press.refuse.bind(index))
	if project.is_empty():
		_label(tr("No game in development"))
		return
	_label(project.name)
	var amount := SpinBox.new()
	amount.max_value = Press.MAX_BRIBE
	amount.min_value = Press.MIN_BRIBE
	amount.prefix = "$"
	body.add_child(amount)
	for reviewer: String in Press.MEDIA:
		var row := _row()
		_action(row, "%s · %s" % [tr("Invite"), Press.MEDIA[reviewer].name], press.invite.bind(str(project.id), reviewer, session.clock.time, session.rng))
		_action(row, tr("Bribe"), func() -> bool:
			return press.bribe(str(project.id), reviewer, int(amount.value), session.rng)
		)
