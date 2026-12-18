extends VBoxContainer

signal changed

const Session = preload("res://sim/session.gd")
var _session: Session
var _games: Array[Dictionary] = []
var _game: Dictionary
var _selection := OptionButton.new()
var _tools := HBoxContainer.new()
var _message := Label.new()
var _body := VBoxContainer.new()
var _chosen: Array[String] = []
var _released: bool


func bind(session: Session) -> void:
	_session = session
	add_child(_selection)
	add_child(_tools)
	add_child(_message)
	add_child(_body)
	_message.modulate = Color("#ffc373")
	for current: Dictionary in session.development.games.values():
		if not current.get("contractor") and not current.get("publisher"):
			_games.append(current)
			_selection.add_item("%s   •   %s" % [current.name, tr("In development")])
	for id: int in session.market.products:
		var product = session.market.products[id]
		if product.active and not product.game.get("contractor") and not product.game.get("publisher"):
			_games.append(product.game)
			_selection.add_item("%s   •   $%.2f   •   %s %d   •   %s %.1f" % [
				product.game.name, product.game.price, tr("Sales"), product.total_sales,
				tr("Rating"), product.game.rating])
	if _games.is_empty():
		_selection.hide()
		_message.text = tr("No games to advertise.")
		return
	_selection.item_selected.connect(_select)
	_select(0)


func _button(parent: Control, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _select(index: int) -> void:
	_clear(_tools)
	_game = _games[index]
	_released = _session.market.products.has(_game.id)
	_message.text = "%s %.0f" % [tr("Popularity"), _game.popularity]
	_button(_tools, tr("Mass advertisement"), _mass)
	if not _released:
		_button(_tools, tr("Press"), _press)
	var date: int = _session.clock.year * 100 + _session.clock.month
	if date >= 199603:
		_button(_tools, tr("Shill on the web"), _shill)
	if date >= 200607:
		_button(_tools, tr("Playthrough videos"), _videos)
	_mass()


func _reset() -> void:
	_clear(_body)
	_chosen.clear()


func _toggle(on: bool, key: String, refresh: Callable) -> void:
	if on:
		_chosen.append(key)
	else:
		_chosen.erase(key)
	refresh.call()


func _choice(key: String, title: String, refresh: Callable) -> CheckBox:
	var option := CheckBox.new()
	option.text = title
	option.toggled.connect(_toggle.bind(key, refresh))
	_body.add_child(option)
	return option


func _quantity(title: String, low: int, high: int, step: int, initial: int) -> SpinBox:
	var box := SpinBox.new()
	box.prefix = title
	box.min_value = low
	box.max_value = high
	box.step = step
	box.value = initial
	_body.add_child(box)
	return box


func _started(kind: String) -> void:
	_session.dispatch("advertisement.EVENTS.STARTED_ADVERTISEMENT", {
		"project_id": _game.id, "released": _released, "advertisement": kind
	})


func _charge(cost: float, success: String, kind: String) -> void:
	if cost < 0:
		_message.text = tr("Campaign unavailable.")
		return
	if not kind.is_empty():
		_started(kind)
	if cost > 0:
		_session.finance.post(-cost, "marketing")
		_game.money_spent = _game.get("money_spent", 0.0) + cost
		changed.emit()
	_message.text = "%s   •   $%.0f" % [success, cost]


func _quote(button: Button, cost: float) -> void:
	button.text = tr("Confirm") if cost < 0 else "%s   •   $%.0f" % [tr("Confirm"), cost]
	button.disabled = cost < 0 or cost > _session.finance.funds


func _mass() -> void:
	_reset()
	var ads := _session.market.ads
	var clock := _session.clock
	if ads.campaigns.has(_game.id):
		var active: Dictionary = ads.campaigns[_game.id]
		_button(_body, "%s   •   %d %s" % [tr("Cancel campaign"), active.rounds, tr("rounds")], func() -> void:
			ads.cancel(_game.id)
			_mass())
		return
	var budget := _quantity(tr("Campaign budget") + " %", 50, 100, 10, 100)
	var rounds := _quantity(tr("Rounds"), 1, 5, 1, 1)
	var confirm := _button(_body, tr("Confirm"), func() -> void:
		_charge(ads.start(_game.id, _chosen, budget.value / 100, int(rounds.value),
			clock.year, clock.time, int(_session.finance.funds)), tr("Campaign Started"), "mass_advertisement")
		_mass())
	var refresh := func(_value: float = 0.0) -> void:
		_quote(confirm, ads.quote(_chosen, budget.value / 100, int(rounds.value), clock.year))
	for key: String in ads.CHANNELS:
		var data: Dictionary = ads.CHANNELS[key]
		if data.year <= clock.year:
			_choice(key, "%s   •   $%d" % [tr(key.capitalize()), data.cost], refresh)
	budget.value_changed.connect(refresh)
	rounds.value_changed.connect(refresh)
	refresh.call()


func _shill() -> void:
	_reset()
	var shilling := _session.market.ads.shilling
	var clock := _session.clock
	if shilling.active(_game.id):
		_button(_body, tr("Cancel shilling"), func() -> void:
			shilling.cancel(_game.id)
			_shill())
		return
	if not _game.get("announced", false):
		_message.text = tr("Announce your game first.")
		return
	var intensity := _quantity(tr("Intensity"), 1, 3, 1, 1)
	var duration := _quantity(tr("Days"), 20, 60, 20, 20)
	var platforms := _session.market.platforms
	var confirm := _button(_body, tr("Confirm"), func() -> void:
		_charge(shilling.start(_game, _chosen, int(intensity.value), int(duration.value),
			clock.year, clock.month, clock.time, platforms.platform_users,
			platforms.max_game_scale(), _session.finance.funds), tr("Shilling Started"), "shilling")
		_shill())
	var refresh := func(_value: float = 0.0) -> void:
		_quote(confirm, shilling.quote(_chosen, int(intensity.value), int(duration.value),
			clock.year, clock.month, clock.time, platforms.platform_users))
	for key: String in shilling.SITES:
		if shilling.available(key, clock.year, clock.month, clock.time):
			_choice(key, "%s   •   %.1f%%" % [key.capitalize(), shilling.SITES[key].share], refresh)
	intensity.value_changed.connect(refresh)
	duration.value_changed.connect(refresh)
	refresh.call()


func _verdict() -> float:
	if _released:
		return _game.rating
	return _session.development.reviews.evaluate(_game, 0.5).rating


func _videos() -> void:
	_reset()
	var videos := _session.market.ads.lets_play
	var completion: float = 1.0 if _released else float(_game.finished_work) / _game.required_work
	if completion < 0.4:
		_message.text = tr("Game completion must be at least 40%.")
		return
	var prices := {}
	var confirm := _button(_body, tr("Confirm"), func() -> void:
		var kind := "" if videos.active(_game.id) else "lets_plays"
		_charge(videos.start(_game, _chosen, completion, _verdict(),
			_session.market.platforms.max_game_scale(), int(_session.finance.funds)), tr("Playthrough videos"), kind)
		_mass())
	var refresh := func() -> void:
		var total := 0
		for key in _chosen:
			total += int(prices[key])
		_quote(confirm, total if not _chosen.is_empty() else -1)
	for creator in videos.offers(_session.rng):
		prices[creator.id] = creator.price
		var item := _choice(creator.id, "%s   •   $%d   •   %.0f %s   •   %d %s" % [
			creator.name, creator.price, creator.viewers, tr("viewers"), creator.videos, tr("videos")], refresh)
		item.disabled = creator.busy
		item.tooltip_text = creator.description
	refresh.call()


func _press() -> void:
	_reset()
	var ads := _session.market.ads
	var press := ads.press
	_button(_body, tr("Post screenshots"), func() -> void:
		if ads.post_screenshots(_game, _session.clock.time, _verdict()):
			_started("screenshots")
			_message.text = tr("Screenshots posted")
			_press()).disabled = ads.screenshots.has(_game.id)
	var amount := _quantity(tr("Bribe"), 1000, 15000, 100, 1000)
	for key: String in press.REVIEWERS:
		var row := HBoxContainer.new()
		_body.add_child(row)
		var media := Label.new()
		media.text = press.REVIEWERS[key].name
		media.custom_minimum_size.x = 200
		row.add_child(media)
		var question: Dictionary = press.interview.current(_game.id, key)
		if not question.is_empty():
			_interview(key, question)
			continue
		if "interviews" not in _session.campaign.config.restrictions:
			_button(row, tr("Invite for interview"), func() -> void:
				var sent := press.invite(_game, key, _session.clock.time, _session.rng)
				_message.text = tr("Invitation Sent") if sent else tr("Unavailable"))
		_button(row, tr("Offer bribe"), func() -> void:
			var result := press.bribe(_game, key, int(amount.value), int(_session.finance.funds), _session.rng)
			if result.is_empty():
				_message.text = tr("Unavailable")
			else:
				_charge(result.cost, tr("Accepted") if result.accepted else tr("Declined"), "bribe")
				_session.dispatch("studio.EVENTS.OFFERED_BRIBE", result))


func _interview(key: String, question: Dictionary) -> void:
	var description := Label.new()
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.text = question.description
	_body.add_child(description)
	var press := _session.market.ads.press
	if question.can_assign:
		for person in _session.staff.employees.values():
			if person.role == "manager" and _session.staff.available(person.id):
				var manager: Dictionary = person.snapshot()
				_button(_body, "%s   •   %s" % [tr("Assign manager"), person.full_name], func() -> void:
					_interview_result(press.interview.assign_manager(_game, key, manager,
						_session.market.reputation, _session.clock.time, _session.rng,
						press.revealed_count, press.last_bribe, _session.preferences.always_hype)))
	if question.can_play:
		_button(_body, tr("Offer demo"), func() -> void:
			press.interview.offer_demo(_game.id, key)
			_press())
	for index in question.answers.size():
		_button(_body, question.answers[index], func() -> void:
			_interview_result(press.interview.answer(_game, key, index, _session.market.reputation,
				_session.clock.time, _session.rng, press.revealed_count, press.last_bribe,
				_session.staff.employees.size() > 1)))


func _interview_result(result: Dictionary) -> void:
	if result.get("type") == "interview_finished":
		_session.market.reputation += result.reputation_gain
		_session.dispatch("interview.EVENTS.FINISHED", result)
		_message.text = tr("Interview finished")
	_press()
